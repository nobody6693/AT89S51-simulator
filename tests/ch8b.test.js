// 快學 8051 第 8 章（步進馬達）8-3-3、8-3-4 的課本實驗與思考題。工具在 ch8.lib.js。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { asmOf, simOf, runMs, touch, tap, press, watchCoils, vals, gaps, cycle, PH1, PH2, PH12 } from './ch8.lib.js';

// ---------- 8-3-3 ----------
test('8-3-3 P2.0~P2.5：1/2/1-2 相正轉、反轉，順序對、方向對', () => {
  const want = [
    ['P2.0', PH1, 1], ['P2.1', PH2, 1], ['P2.2', PH12, 1],
    ['P2.3', [8, 4, 2, 1], -1], ['P2.4', [12, 6, 3, 9], -1], ['P2.5', [8, 12, 4, 6, 2, 3, 1, 9], -1],
  ];
  for (const [pin, pat, dir] of want) {
    const s = simOf('CH8-3-3 步進馬達正反轉.asm');
    const n = pat.length * 2 + 1;
    const seq = watchCoils(s, n * 500 - 250, () => tap(s, pin));
    assert.deepEqual(vals(seq), cycle(pat, n), `${pin} 的激磁順序（1-2 相課本 LOOP 標錯一行，會變成 1,3,6,6,12…）`);
    assert.equal(Math.sign(s.stepper.halfSteps), dir, `${pin} 的轉向`);
    assert.equal(s.stepper.missed, 0);
  }
});

test('8-3-3 1-2 相反轉走完 100 步（200 個半步）回到停止', () => {
  const s = simOf('CH8-3-3 步進馬達正反轉.asm');
  const seq = watchCoils(s, 101000, () => tap(s, 'P2.5'));
  assert.equal(seq.length, 201);
  assert.equal(seq[200].v, 0, '走完斷電');
  assert.equal(s.stepper.halfSteps, -199);
});

test('8-3-3 思考：P1 的 DS1~DS4 亮的就是通電的那幾相', () => {
  const s = simOf('CH8-3-3T LED顯示激磁信號.asm');
  runMs(s, 10);
  assert.equal(s.bus.latch[1], 0xFF, '開機 LED 全滅');
  tap(s, 'P2.2');
  for (let i = 0; i < 16; i++) {
    runMs(s, i === 0 ? 100 : 500);
    const coil = s.bus.latch[0] & 15;
    assert.equal(s.bus.latch[1], (~coil & 15) | 0xF0, `第 ${i + 1} 個信號 ${coil}：LED 要顯示同樣的相`);
  }
  assert.equal(s.stepper.halfSteps > 0, true);
});

// ---------- 8-3-4 ----------
test('8-3-4 Timer 0 每 0.5 秒走一步：正轉 100 步再反轉 100 步；主程式霹靂燈、跑完一趟嗶兩聲', () => {
  const s = simOf('CH8-3-4 計時器控制步進馬達.asm');
  const seq = watchCoils(s, 100300);
  // 200 步裡，換方向那一步（正轉最後是 8、反轉第一個也是 8）P0 沒變，所以只看到 199 次變化
  assert.equal(seq.length, 199, `100 秒內應走 200 步，實際 ${seq.length + 1}（課本 CJNE A,X 會 12.8 秒才一步）`);
  const g = gaps(seq);
  assert.ok(g.every((x, i) => Math.abs(x - (i === 99 ? 1000 : 500)) < 3), '每步 0.5 秒（換方向那步原地停 1 秒）');
  assert.deepEqual(vals(seq.slice(0, 8)), cycle(PH1, 8));
  assert.deepEqual(vals(seq.slice(100, 108)), cycle([4, 2, 1, 8], 8), '100 步後換反轉（第一步還是 8，P0 沒變）');
  assert.equal(s.stepper.halfSteps, 0, '正轉 99 步、反轉 99 步，回到原位');
});

test('8-3-4 主程式：霹靂燈 DS1 → DS8 → DS1，每格 0.1 秒，跑完嗶兩聲', () => {
  const s = simOf('CH8-3-4 計時器控制步進馬達.asm');
  const seq = []; let last = -1;
  s.buzzer.events.length = 0;
  for (let t = 0; t < 2000; t += 5) {
    runMs(s, 5);
    if (s.bus.latch[1] !== last) { last = s.bus.latch[1]; seq.push(last); }
  }
  assert.deepEqual(seq.slice(0, 15), [0xFE, 0xFD, 0xFB, 0xF7, 0xEF, 0xDF, 0xBF, 0x7F, 0xBF, 0xDF, 0xEF, 0xF7, 0xFB, 0xFD, 0xFE]);
  assert.ok(s.buzzer.events.length > 300, '跑完一趟要嗶');
});

// ---------- 8-3-4 思考題 ----------
const GLYPH = { 0x3F: '0', 0x06: '1', 0x5B: '2', 0x4F: '3', 0x66: '4', 0x6D: '5', 0x7D: '6', 0x07: '7', 0x7F: '8', 0x6F: '9', 0x40: '-', 0x00: ' ' };
function readDisplay(s, ms = 60) {
  s.display.frame(); runMs(s, ms);
  const f = s.display.frame().seg;
  let out = '';
  for (let d = 0; d < 4; d++) {
    let m = 0;
    for (let g = 0; g < 7; g++) if (f[d * 8 + g] > 0.03) m |= 1 << g;
    out += GLYPH[m] ?? '?';
  }
  return out;
}
const key = (s, n) => { s.keypad.press(n, 1); runMs(s, 60); s.keypad.press(n, 0); runMs(s, 60); };

test('8-3-4 思考：鍵盤輸入步數、B 反轉、F 開始，七節倒數，走完嗶兩聲', () => {
  const s = simOf('CH8-3-4T 鍵盤輸入步數與轉向.asm');
  runMs(s, 50);
  assert.equal(readDisplay(s), ' 000', '開機顯示 000、正轉');
  key(s, 1); key(s, 2);
  assert.equal(readDisplay(s), ' 012');
  key(s, 11);
  assert.equal(readDisplay(s), '-012', 'B：反轉，最左位顯示 -');
  key(s, 7); key(s, 4);
  assert.equal(readDisplay(s), '-274', '數字從右邊推進來，最多三位');
  key(s, 12);
  assert.equal(readDisplay(s), '-000', 'C 清成 000');
  key(s, 1); key(s, 2);
  const h0 = s.stepper.halfSteps;
  key(s, 15);                                         // F：開始
  runMs(s, 3000);
  const mid = readDisplay(s);
  assert.ok(/^-00[5-7]$/.test(mid), `走了約 6 步，剩約 6 步，實際顯示 ${mid}`);
  key(s, 3);
  assert.ok(/^-00[4-7]$/.test(readDisplay(s)), '轉動中數字鍵不理，只會繼續倒數');
  s.buzzer.events.length = 0;
  runMs(s, 4000);
  assert.equal(readDisplay(s), '-000', '走完剩 0');
  assert.equal(s.bus.latch[0] & 15, 0, '走完斷電');
  assert.equal(s.stepper.halfSteps - h0, -22, '反轉 12 步：第一步只是吸住，之後 11 步 = -22 個半步');
  assert.ok(s.buzzer.events.length > 380, '走完嗶兩聲');
  assert.equal(s.stepper.missed, 0);
  key(s, 10); key(s, 5); key(s, 15);                  // A 正轉 5 步
  assert.equal(readDisplay(s), ' 005');
  runMs(s, 3200);
  assert.equal(readDisplay(s), ' 000');
  assert.equal(s.stepper.halfSteps - h0, -22 + 10, '換方向接著走 5 步 = +10，不會原地多停一步');
  assert.equal(s.stepper.missed, 0);
});

test('8-3-4 思考：轉到一半按 C 馬上停、斷電；步數 000 按 F 不轉', () => {
  const s = simOf('CH8-3-4T 鍵盤輸入步數與轉向.asm');
  runMs(s, 50);
  key(s, 15);
  runMs(s, 1500);
  assert.equal(s.stepper.halfSteps, 0, '000 按 F 不轉');
  key(s, 9); key(s, 15);
  runMs(s, 1600);
  const h = s.stepper.halfSteps;
  assert.ok(h >= 4, '有在轉');
  key(s, 12);
  assert.equal(readDisplay(s), ' 000');
  assert.equal(s.bus.latch[0] & 15, 0, '按 C 斷電');
  runMs(s, 2000);
  assert.equal(s.stepper.halfSteps, h, '停了就不再走');
});
