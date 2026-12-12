create_clock -name clk_27m -period 37.037 [get_ports {clk_27m}]
# Source inputs are asynchronous to clk_27m. Their external setup/hold and
# synchronizer placement must be evaluated on hardware; do not claim closure
# merely from this clock declaration.
