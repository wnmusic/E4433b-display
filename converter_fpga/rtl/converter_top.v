// E4433B dual-scan to RGB prototype. All logic uses the 27 MHz board clock.
module converter_top #(
    parameter integer GROUPS = 160, ROWS = 163,
    parameter integer H_ACTIVE = 800, H_FRONT = 40, H_SYNC = 48, H_BACK = 88,
    parameter integer V_ACTIVE = 480, V_FRONT = 13, V_SYNC = 3, V_BACK = 29,
    parameter integer X_OFFSET = 80, Y_OFFSET = 77
)(
    input wire clk_27m, reset_n,
    input wire [7:0] src_data,
    input wire src_lp, src_clk, src_flm,
    output wire lcd_clk, lcd_de, lcd_hsync, lcd_vsync, lcd_bl,
    output wire [4:0] lcd_r, lcd_b,
    output wire [5:0] lcd_g
);
    localparam integer DEPTH = GROUPS * ROWS;
    localparam integer ADDR_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1;
    localparam integer H_TOTAL = H_ACTIVE + H_FRONT + H_SYNC + H_BACK;
    localparam integer V_TOTAL = V_ACTIVE + V_FRONT + V_SYNC + V_BACK;

    // These synchronizers are for a slow, externally generated burst clock.
    // The data and clock must remain stable long enough for 27 MHz sampling.
    (* async_reg = "true" *) reg [1:0] clk_sync, lp_sync, flm_sync;
    (* async_reg = "true" *) reg [7:0] data_meta, data_sync;
    reg clk_old, lp_old, flm_old;
    always @(posedge clk_27m or negedge reset_n) begin
        if (!reset_n) begin
            clk_sync <= 0; lp_sync <= 0; flm_sync <= 0;
            data_meta <= 0; data_sync <= 0;
            clk_old <= 0; lp_old <= 0; flm_old <= 0;
        end else begin
            clk_sync <= {clk_sync[0], src_clk};
            lp_sync <= {lp_sync[0], src_lp};
            flm_sync <= {flm_sync[0], src_flm};
            data_meta <= src_data; data_sync <= data_meta;
            clk_old <= clk_sync[1]; lp_old <= lp_sync[1]; flm_old <= flm_sync[1];
        end
    end
    wire clock_rise = clk_sync[1] && !clk_old;
    wire line_rise = lp_sync[1] && !lp_old;
    wire frame_rise = flm_sync[1] && !flm_old;

    // A complete captured frame is handed over only at a TFT frame boundary.
    // When a handover is pending, source frames are dropped rather than
    // overwriting a buffer that may be displayed.
    reg [7:0] bank0 [0:DEPTH-1];
    reg [7:0] bank1 [0:DEPTH-1];
    reg write_bank, display_bank, display_valid, pending, capturing;
    integer row, col, write_addr;
    reg [15:0] h, v;
    wire display_boundary = (h == H_TOTAL-1 && v == V_TOTAL-1);
    wire capture_group = reset_n && capturing && clock_rise &&
                         !frame_rise && !line_rise && col < GROUPS && write_addr < DEPTH;

    always @(posedge clk_27m or negedge reset_n) begin
        if (!reset_n) begin
            write_bank <= 0; display_bank <= 0; display_valid <= 0;
            pending <= 0; capturing <= 0; row <= 0; col <= 0; write_addr <= 0;
        end else begin
            if (display_boundary && pending) begin
                display_bank <= write_bank;
                display_valid <= 1;
                write_bank <= ~write_bank;
                pending <= 0;
            end
            if (frame_rise) begin
                if (!pending) begin
                    capturing <= 1; row <= 0; col <= 0; write_addr <= 0;
                end else capturing <= 0;
            end else if (capturing && line_rise) begin
                if (col == GROUPS && row < ROWS-1) begin
                    row <= row + 1; col <= 0;
                end else capturing <= 0; // malformed or incomplete line
            end else if (capturing && clock_rise) begin
                if (capture_group) begin
                    write_addr <= write_addr + 1;
                    col <= col + 1;
                    if (row == ROWS-1 && col == GROUPS-1) begin
                        capturing <= 0; pending <= 1;
                    end
                end else capturing <= 0;
            end
        end
    end

    // Provisional 27 MHz 800x480 timing. Validate against the actual panel.
    always @(posedge clk_27m or negedge reset_n) begin
        if (!reset_n) begin h <= 0; v <= 0; end
        else if (h == H_TOTAL-1) begin
            h <= 0;
            if (v == V_TOTAL-1) v <= 0; else v <= v + 1;
        end else h <= h + 1;
    end
    wire active_now = h < H_ACTIVE && v < V_ACTIVE;
    wire image_now = active_now && h >= X_OFFSET && h < X_OFFSET+GROUPS*4 &&
                     v >= Y_OFFSET && v < Y_OFFSET+ROWS*2;
    wire [15:0] image_x = h - X_OFFSET;
    wire [15:0] image_y = v - Y_OFFSET;
    wire lower_now = image_y >= ROWS;
    wire [15:0] source_y = lower_now ? image_y - ROWS : image_y;
    wire [ADDR_WIDTH-1:0] read_addr = source_y * GROUPS + (image_x >> 2);

    // Each bank has one address port and can either read or write on an edge.
    // Fetch a byte from the display bank once per four pixels, then hold it.
    wire fetch_group = reset_n && display_valid && image_now && image_x[1:0] == 2'b00;
    wire read_bank0 = fetch_group && !display_bank;
    wire read_bank1 = fetch_group && display_bank;
    wire write_bank0 = capture_group && !write_bank;
    wire write_bank1 = capture_group && write_bank;
    wire [ADDR_WIDTH-1:0] bank0_addr = write_bank0 ? write_addr[ADDR_WIDTH-1:0] : read_addr;
    wire [ADDR_WIDTH-1:0] bank1_addr = write_bank1 ? write_addr[ADDR_WIDTH-1:0] : read_addr;
    reg [7:0] q0, q1;
    always @(posedge clk_27m) begin
        if (write_bank0) bank0[bank0_addr] <= data_sync;
        else if (read_bank0) q0 <= bank0[bank0_addr];
    end
    always @(posedge clk_27m) begin
        if (write_bank1) bank1[bank1_addr] <= data_sync;
        else if (read_bank1) q1 <= bank1[bank1_addr];
    end

    reg de_d, hs_d, vs_d, image_d, lower_d, valid_d, bank_d;
    reg [1:0] bit_d;
    always @(posedge clk_27m) begin
        de_d <= active_now;
        hs_d <= !(h >= H_ACTIVE+H_FRONT && h < H_ACTIVE+H_FRONT+H_SYNC);
        vs_d <= !(v >= V_ACTIVE+V_FRONT && v < V_ACTIVE+V_FRONT+V_SYNC);
        image_d <= image_now; lower_d <= lower_now; bit_d <= image_x[1:0];
        valid_d <= display_valid; bank_d <= display_bank;
    end
    wire [7:0] pixels = bank_d ? q1 : q0;
    wire pixel = de_d && image_d && valid_d && pixels[bit_d + (lower_d ? 4 : 0)];
    assign lcd_clk = ~clk_27m; // outputs settle on rising edge, panel samples on falling edge
    assign lcd_de = reset_n && de_d;
    assign lcd_bl = reset_n && display_valid;
    assign lcd_hsync = hs_d;
    assign lcd_vsync = vs_d;
    assign lcd_r = {5{pixel}};
    assign lcd_g = {6{pixel}};
    assign lcd_b = {5{pixel}};
endmodule
