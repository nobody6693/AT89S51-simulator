// KDM+ JP4 位選線的左右：照絲印接要跟真板子一樣（D7 最左位、D0 最右位）。
// 以前 headers.js 把絲印 D0 接到畫面最左位，範例預設接線又剛好反過來接，兩個錯抵銷，
// 跑範例看不出來；學生照絲印自己接（例如碼錶 P3.0→D0、P3.1→D1）個位就跑到最左邊。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { assemble } from '../web/src/asm/assembler.js';
import { Sim } from '../web/src/sim.js';
import { wiringForExample } from '../web/src/board/wiring.js';
import { HEADERS } from '../web/src/ui/headers.js';

globalThis.performance = globalThis.performance || { now: () => Date.now() };
const DIR = new URL('../examples/asm/', import.meta.url);
const file = (pre) => readdirSync(DIR).find(f => f.startsWith(pre + ' '));
const src = (f) => readFileSync(new URL(f, DIR), 'utf-8');
const runMs = (s, ms) => s.cpu.run(Math.round(ms * 1000));
const GLYPH = { 0x3F: '0', 0x06: '1', 0x5B: '2', 0x4F: '3', 0x66: '4', 0x6D: '5', 0x7D: '6', 0x07: '7', 0x7F: '8', 0x6F: '9', 0x00: ' ' };
function read(s) {
  s.display.frame(); runMs(s, 60);
  const f = s.display.frame().seg; let out = '';
  for (let d = 0; d < 8; d++) { let m = 0; for (let g = 0; g < 7; g++) if (f[d * 8 + g] > 0.03) m |= 1 << g; out += GLYPH[m] ?? '?'; }
  return out;
}
function sim(source, name, wiring) {
  const r = assemble(source, { codeSize: 4096 });
  assert.ok(r.ok, name + ' 組譯失敗');
  const s = new Sim(); s.wiring.set(wiring);
  s.load({ hex: r.hex, lines: r.lines, symbols: r.symbols, name });
  return s;
}
// 照絲印接：從 KJP4 查「絲印 Dn」是哪一條訊號
const JP4 = HEADERS.find(h => h.id === 'KJP4');
const devOf = (label) => +JP4.pins.find(p => p[0] === label)[1].split('.')[1];
function bySilk(base, pairs) {
  const w = JSON.parse(JSON.stringify(base));
  w.digit = Array(8).fill(null);
  for (const [port, label] of pairs) w.digit[devOf(label)] = port;
  return w;
}
// 4-7-2：DIG0（55H）= 個位、DIG1（56H）= 十位；開機清零之後再撥成 37 秒
function show37(s) { runMs(s, 5); s.cpu.iram[0x55] = 7; s.cpu.iram[0x56] = 3; runMs(s, 30); return read(s); }

test('JP4 絲印 D7 推最左位、D0 推最右位', () => {
  assert.deepEqual(JP4.pins.map(p => p[0]), ['D7', 'D6', 'D5', 'D4', 'D3', 'D2', 'D1', 'D0']);
  for (let n = 0; n < 8; n++) assert.equal(devOf('D' + n), 7 - n, `D${n} 應該推第 ${7 - n} 位（0 = 最左）`);
});

test('碼錶改用 P3 掃描、照絲印接 P3.0→D0、P3.1→D1：個位在最右、十位在它左邊', () => {
  const f = file('CH4-7-2');
  const p3 = src(f).replace(/^SCANP\tEQU\tP2/m, 'SCANP\tEQU\tP3');
  assert.notEqual(p3, src(f));
  const s = sim(p3, 'P3 碼錶', bySilk(wiringForExample(f), [['P3.0', 'D0'], ['P3.1', 'D1']]));
  assert.equal(show37(s), '      37');
});

test('照絲印接 P2.7~P2.0 → D7~D0，畫面跟範例自動接線一樣', () => {
  const all = []; for (let b = 7; b >= 0; b--) all.push([`P2.${b}`, `D${b}`]);
  for (const [pre, pairs, want] of [['CH3-7-2', all.slice(0, 4), '8052    '], ['CH3-7-2T', all, '12345678'], ['CH4-7-2', all, '      37']]) {
    const f = file(pre), auto = wiringForExample(f);
    const a = sim(src(f), f, auto), m = sim(src(f), f, bySilk(auto, pairs));
    const da = pre === 'CH4-7-2' ? show37(a) : (runMs(a, 50), read(a));
    const dm = pre === 'CH4-7-2' ? show37(m) : (runMs(m, 50), read(m));
    assert.equal(da, want, `${pre} 自動接線`);
    assert.equal(dm, want, `${pre} 照絲印手動接`);
  }
});
