// Reconstruct a provisional dual-scan image from the four LeCroy acquisitions.
const fs = require('fs');
const path = require('path');
function trace(name) {
  const b = fs.readFileSync(path.join('Trace', name));
  const p = b.indexOf('WAVEDESC');
  if (p < 0 || b.readInt16LE(p + 32) !== 1 || b.readInt16LE(p + 34) !== 1) throw Error(`Unsupported trace: ${name}`);
  const start = p + b.readInt32LE(p + 36) + b.readInt32LE(p + 40) + b.readInt32LE(p + 48) + b.readInt32LE(p + 52);
  const n = b.readInt32LE(p + 116), gain = b.readFloatLE(p + 156), offset = b.readFloatLE(p + 160);
  const v = new Float32Array(n);
  for (let i = 0; i < n; i++) v[i] = b.readInt16LE(start + i * 2) * gain - offset;
  return v;
}
function edges(v) {
  const out = []; let state = v[0] > 2.5;
  for (let i = 1; i < v.length; i++) {
    const next = v[i] > 3.5 ? true : v[i] < 1.5 ? false : state;
    if (next && !state) out.push(i);
    state = next;
  }
  return out;
}
const groups = [
  ['d7d600001.trc', 7, 6], ['d5d400001.trc', 5, 4],
  ['d3d200000.trc', 3, 2], ['d1d000000.trc', 1, 0],
];
const bits = Array.from({length:8}, () => []);
for (const [suffix, high, low] of groups) {
  const flm = edges(trace('C1' + suffix)), clock = edges(trace('C3' + suffix));
  const data1 = trace('C2' + suffix), data2 = trace('C4' + suffix);
  const start = flm[0], end = flm[1];
  const pulses = clock.filter(i => i > start && i < end);
  const bursts = [];
  for (const i of pulses) {
    if (!bursts.length || i - bursts.at(-1).at(-1) > 100) bursts.push([]);
    bursts.at(-1).push(i);
  }
  console.log(suffix, 'lines', bursts.length, 'clock counts', [...new Set(bursts.map(x => x.length))]);
  for (const [j, line] of bursts.entries()) {
    bits[high][j] = line.map(i => data1[i + 2] > 2.5 ? 1 : 0);
    bits[low][j] = line.map(i => data2[i + 2] > 2.5 ? 1 : 0);
  }
}
function bmp(name, reverse, swap) {
  const w = 640, h = 326, stride = w * 3, b = Buffer.alloc(54 + stride * h);
  b.write('BM'); b.writeUInt32LE(b.length, 2); b.writeUInt32LE(54, 10); b.writeUInt32LE(40, 14);
  b.writeInt32LE(w, 18); b.writeInt32LE(h, 22); b.writeUInt16LE(1, 26); b.writeUInt16LE(24, 28); b.writeUInt32LE(stride * h, 34);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let half = Math.floor(y / 163), line = y % 163, col = Math.floor(x / 4), pos = x % 4;
    let bit = (half ^ swap) * 4 + (reverse ? 3 - pos : pos);
    let val = bits[bit][line]?.[col] ? 255 : 0;
    const i = 54 + (h - 1 - y) * stride + x * 3;
    b[i] = b[i + 1] = b[i + 2] = val;
  }
  fs.writeFileSync(name, b);
}
for (let rev = 0; rev < 2; rev++) for (let swap = 0; swap < 2; swap++) bmp(`reconstruction_r${rev}_s${swap}.bmp`, rev, swap);
