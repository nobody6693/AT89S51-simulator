// 第 8 章測試共用的小工具（ch8a.test.js、ch8b.test.js 都用）。檔名不是 .test.js，npm test 不會單獨跑它。
// 馬達接在 P0.0~P0.3（A1 B1 A2 B2），看的是 P0 低 4 位元依序輸出的激磁信號，
// 以及模擬器步進馬達的淨半步數（halfSteps：1 相走 1 步 = 2 個半步，正轉為正）。
// 模擬器從斷電狀態第一次通電只是「吸住」，不算一步，所以 N 個全步信號 = (N-1)×2 個半步。
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { assemble } from '../web/src/asm/assembler.js';
import { Sim } from '../web/src/sim.js';
import { wiringForExample } from '../web/src/board/wiring.js';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
globalThis.performance = globalThis.performance || { now: () => Date.now() };

export const asmOf = (name) => {
  const r = assemble(readFileSync(path.join(ROOT, 'examples', 'asm', name), 'utf-8'), { codeSize: 4096 });
  assert.ok(r.ok, name + ' 組譯失敗：' + JSON.stringify(r.diagnostics));
  return r;
};
export function simOf(name) {
  const r = asmOf(name);
  const s = new Sim();
  const w = wiringForExample(name);
  assert.ok(w, name + ' 沒有登記接線');
  s.wiring.set(w);
  s.load({ hex: r.hex, lines: r.lines, symbols: r.symbols, name });
  s.cpu.run(1000);                                   // 先跑過 START（P0 從開機的 0FFH 變成 0）
  return s;
}
export const runMs = (s, ms) => s.cpu.run(Math.round(ms * 1000));
export const touch = (s, pins) => s.wiring.set({ ...s.wiring.cfg, ties: Object.fromEntries(pins.map(p => [p, 'gnd'])) });
export const tap = (s, pin) => { touch(s, [pin]); runMs(s, 30); touch(s, []); };
export const press = (s, i) => { s.buttons.press(i, 1); runMs(s, 30); s.buttons.press(i, 0); };   // 2 = PB3 = P2.0、3 = PB4 = P2.1

// 記下 P0 低 4 位元（激磁信號）每次變化的值與時間（ms）
export function watchCoils(s, ms, act) {
  const seq = [];
  let last = s.bus.latch[0] & 15;
  const fn = (p) => {
    if (p !== 0) return;
    const v = s.bus.latch[0] & 15;
    if (v !== last) { last = v; seq.push({ v, t: s.cpu.cycles / 1000 }); }
  };
  s.bus.onPinChange(fn);
  s.bus.writeListeners.push(fn);
  if (act) act();                                    // 先掛好再按，第一個信號才不會漏掉
  runMs(s, ms);
  s.bus.pinListeners = s.bus.pinListeners.filter(f => f !== fn);
  s.bus.writeListeners = s.bus.writeListeners.filter(f => f !== fn);
  return seq;
}
export const vals = (seq) => seq.map(x => x.v);
export const gaps = (seq) => seq.slice(1).map((x, i) => x.t - seq[i].t);
export const cycle = (pat, n) => Array.from({ length: n }, (_, i) => pat[i % pat.length]);
export const PH1 = [1, 2, 4, 8], PH2 = [3, 6, 12, 9], PH12 = [1, 3, 2, 6, 4, 12, 8, 9];

