// 快學 8051 第 8 章（步進馬達）8-3-1、8-3-2 的課本實驗與思考題。
// 馬達要跑 100 步，一個檔要跑很久，所以拆成 ch8a / ch8b 兩個檔讓 npm test 平行跑。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { asmOf, simOf, runMs, touch, tap, press, watchCoils, vals, gaps, cycle, PH1, PH2, PH12 } from './ch8.lib.js';

test('接線：P0.0~P0.3 照名字接到 JP7 的 A1 B1 A2 B2（S3 S1 S2 S0）', () => {
  const s = simOf('CH8-3-1 查表法驅動步進馬達.asm');
  assert.deepEqual(s.wiring.cfg.stepper, ['P0.3', 'P0.1', 'P0.2', 'P0.0']);
});

test('code size 跟課本對得上（確認程式沒打漏）', () => {
  // 差的都是 JMP / CALL：Keil 編成 2 位元組，這個組譯器一律 3 位元組
  assert.equal(asmOf('CH8-3-1 查表法驅動步進馬達.asm').codeBytes, 94 + 9);
  assert.equal(asmOf('CH8-3-2 移位法驅動步進馬達.asm').codeBytes, 124 + 10 - 1);   // 修正拿掉一行 RL A
  assert.equal(asmOf('CH8-3-3 步進馬達正反轉.asm').codeBytes, 184 + 22);
  assert.equal(asmOf('CH8-3-4 計時器控制步進馬達.asm').codeBytes, 186 + 10);
});

// ---------- 8-3-1 ----------
test('8-3-1 碰 P2.0：1 相 1,2,4,8 每秒一步，走 100 步（180 度）停下來斷電', () => {
  const s = simOf('CH8-3-1 查表法驅動步進馬達.asm');
  runMs(s, 10);
  assert.equal(s.bus.latch[0] & 15, 0, '開機四相都不通電');
  const seq = watchCoils(s, 101000, () => press(s, 2));
  assert.deepEqual(vals(seq), [...cycle(PH1, 100), 0], '100 個 1 相信號後斷電');
  // DELAY 迴圈每 0.1 秒多 0.6ms 的指令時間，10 圈是 1.006 秒
  for (const g of gaps(seq)) assert.ok(Math.abs(g - 1006) < 2, `每步約 1 秒，實際 ${g.toFixed(1)}ms`);
  assert.equal(s.stepper.halfSteps, 198, '100 個全步信號：第一個吸住，之後 99 步 = 198 個半步');
  assert.equal(s.stepper.missed, 0);
});

test('8-3-1 碰 P2.1：2 相 3,6,12,9；碰 P2.2：1-2 相 200 個半步，轉一樣多、時間兩倍', () => {
  let s = simOf('CH8-3-1 查表法驅動步進馬達.asm');
  assert.deepEqual(vals(watchCoils(s, 8500, () => press(s, 3))), cycle(PH2, 9));
  s = simOf('CH8-3-1 查表法驅動步進馬達.asm');
  const seq = watchCoils(s, 202000, () => tap(s, 'P2.2'));
  assert.deepEqual(vals(seq), [...cycle(PH12, 200), 0]);
  assert.equal(s.stepper.halfSteps, 199, '200 個半步信號：第一個吸住，之後 199 個半步，跟 1 相 100 步差不多一樣是 180 度');
  assert.ok(seq[seq.length - 1].t > 199000, '要 200 秒，是 1 相的兩倍');
});

test('8-3-1 思考：走完 100 步嗶兩聲', () => {
  const s = simOf('CH8-3-1T 走完嗶兩聲.asm');
  press(s, 2);
  runMs(s, 100000);                                  // 第 100 個信號在 99.6 秒輸出，再等 1 秒才走完
  s.buzzer.events.length = 0;
  assert.equal(s.bus.latch[0] & 15, 8, '最後一步（第 100 個信號 8）還停著');
  runMs(s, 1200);
  const ev = s.buzzer.events.map(e => e[0]);
  assert.ok(ev.length > 380 && ev.length < 420, `兩聲各 100 個週期，應有約 400 次翻轉，實際 ${ev.length}`);
  let bursts = 1; for (let i = 1; i < ev.length; i++) if (ev[i] - ev[i - 1] > 50000) bursts++;
  assert.equal(bursts, 2, '嗶兩聲');
  assert.equal(s.bus.latch[0] & 15, 0, '嗶完斷電');
  assert.equal(s.stepper.halfSteps, 198);
});

// ---------- 8-3-2 ----------
test('8-3-2 移位法：1 相、2 相（課本 #1 改 #3）各 0.5 秒一步', () => {
  let s = simOf('CH8-3-2 移位法驅動步進馬達.asm');
  let seq = watchCoils(s, 4300, () => press(s, 2));
  assert.deepEqual(vals(seq), cycle(PH1, 9));
  for (const g of gaps(seq)) assert.ok(Math.abs(g - 503) < 2, `每步約 0.5 秒，實際 ${g.toFixed(1)}ms`);
  s = simOf('CH8-3-2 移位法驅動步進馬達.asm');
  seq = watchCoils(s, 50500, () => press(s, 3));
  assert.deepEqual(vals(seq), [...cycle(PH2, 100), 0], '2 相 3,6,12,9，100 步後斷電');
  assert.equal(s.stepper.halfSteps, 198);
});

test('8-3-2 1-2 相：跟 8-3-1 一樣 200 個半步（課本會走 400 個）', () => {
  const s = simOf('CH8-3-2 移位法驅動步進馬達.asm');
  const seq = watchCoils(s, 101000, () => tap(s, 'P2.2'));
  assert.deepEqual(vals(seq), [...cycle(PH12, 200), 0]);
  assert.equal(s.stepper.halfSteps, 199);
  assert.equal(s.stepper.missed, 0);
});

test('8-3-2 思考：1 相、2 相改成共用副程式，輸出跟範例一模一樣（走完 100 步也一樣）', () => {
  const t = simOf('CH8-3-2T 1相2相共用副程式.asm');
  const full = watchCoils(t, 50500, () => press(t, 3));
  assert.deepEqual(vals(full), [...cycle(PH2, 100), 0], '2 相走完 100 步斷電');
  for (const [btn, pin] of [[2, null], [3, null], [null, 'P2.2']]) {
    const a = simOf('CH8-3-2 移位法驅動步進馬達.asm'), b = simOf('CH8-3-2T 1相2相共用副程式.asm');
    const act = (s) => () => (btn !== null ? press(s, btn) : tap(s, pin));
    const sa = watchCoils(a, 15000, act(a)), sb = watchCoils(b, 15000, act(b));   // 前 15 秒（30 個信號）
    assert.deepEqual(vals(sb), vals(sa), `按鈕 ${btn ?? pin} 的激磁信號要一樣`);
    assert.equal(b.stepper.halfSteps, a.stepper.halfSteps);
  }
});

