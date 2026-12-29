// node --test firmware/test/rules.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { loadRules, modes } from './rules.mjs';

const min = (m) => Math.round(m * 60000);
const T = 1790000000000;
const rawFor = (pct) => Math.round(3200 - (3200 - 1300) * pct / 100);
async function device() {
  const d = await loadRules();
  d.reset(); d.calibrate(3200, 1300);
  return Object.assign(d, { at(pct, now) { d.sample(rawFor(pct), 10); d.tick(now); return !!d.pump(); } });
}

test('pump starts below the minimum and stops at the maximum', async () => {
  const d = await device();
  assert.equal(d.at(41, 0), false);
  assert.equal(d.at(39, min(1)), true);
  assert.equal(d.at(50, min(2)), true);
  assert.equal(d.at(60.1, min(3)), false);
  assert.equal(d.at(50, min(4)), false);
  assert.equal(d.runs(), 1);
});
test('20 minute limit, then 10 minutes rest', async () => {
  const d = await device();
  d.at(20, 0);
  assert.equal(d.at(25, min(19.99)), true);
  assert.equal(d.at(25, min(20)), false);
  assert.equal(d.at(25, min(29.9)), false);
  assert.equal(d.at(25, min(30)), true);
});
test('the limit works without any new reading', async () => {
  const d = await device();
  d.at(20, 0); d.tick(min(20));
  assert.equal(d.pump(), 0);
});
test('Water now stops after its minutes and goes back to auto', async () => {
  const d = await device();
  d.at(50, 0);
  assert.equal(d.command({ mode: 'manual_on', waterMinutes: 5, ts: T }, T, 0), 'done');
  assert.equal(d.at(50, 0), true);
  assert.equal(d.left(min(1)), min(4));
  assert.equal(d.at(50, min(4.9)), true);
  assert.equal(d.at(50, min(5)), false);
  assert.equal(modes[d.mode()], 'auto');
});
test('reading the same command again does not restart the pump', async () => {
  const d = await device(); const c = { mode: 'manual_on', waterMinutes: 5, ts: T };
  d.at(50, 0); d.command(c, T, 0); d.at(50, 0); d.at(50, min(5));
  assert.equal(d.command(c, T + min(5), min(5)), 'same');
  assert.equal(d.at(50, min(5.1)), false);
});
test('Water now cannot skip the rest or pass 20 minutes', async () => {
  const d = await device();
  d.at(20, 0); d.at(25, min(20));
  d.command({ mode: 'manual_on', ts: T }, T, min(21));
  assert.equal(d.at(25, min(21)), false);
  const e = await device();
  e.at(30, 0);
  e.command({ mode: 'manual_on', waterMinutes: 20, ts: T }, T, min(15));
  assert.equal(e.at(35, min(15)), true);
  assert.equal(e.at(35, min(20)), false);
});
test('Water now during an automatic run gets its full time', async () => {
  const d = await device();
  d.at(30, 0);
  d.command({ mode: 'manual_on', waterMinutes: 5, ts: T }, T, min(8));
  assert.equal(d.at(50, min(8)), true);
  assert.equal(d.at(50, min(12.9)), true);
  assert.equal(d.at(50, min(13)), false);
});
test('Stop pump keeps it off, auto starts it again', async () => {
  const d = await device();
  d.at(20, 0);
  d.command({ mode: 'manual_off', ts: T }, 0, min(1));
  assert.equal(d.at(10, min(1)), false);
  assert.equal(d.at(10, min(60)), false);
  d.command({ mode: 'auto', ts: T + 1 }, 0, min(61));
  assert.equal(d.at(10, min(61)), true);
});
test('an old Water now is skipped, and it waits when the clock is unknown', async () => {
  const d = await device(); d.at(50, 0);
  const c = { mode: 'manual_on', ts: T };
  assert.equal(d.command(c, 0, 0), 'wait');
  assert.equal(d.command(c, T + min(3), 0), 'old');
  assert.equal(d.at(50, 1), false);
});
test('a broken probe never starts the pump, and stops a running one', async () => {
  for (const [name, raw, spread] of [['cable cut, reads 0', 0, 0], ['reads full scale (looks very dry)', 4095, 0], ['far above dry', 3700, 10], ['far below wet', 900, 10], ['jumping', 3000, 900]]) {
    const d = await device();
    d.sample(raw, spread); d.tick(0);
    assert.equal(d.pump(), 0, name); assert.equal(d.fault(), 1, name);
    d.at(20, 1); assert.equal(d.pump(), 1, name + ': works again');
    d.sample(raw, spread); d.tick(2);
    assert.equal(d.pump(), 0, name);
    d.command({ mode: 'manual_on', ts: T }, T, 3); d.tick(3);
    assert.equal(d.pump(), 0, name + ': Water now');
  }
});
test('no pump before the first reading', async () => {
  const d = await device(); d.tick(0);
  assert.equal(d.pump(), 0);
});
test('a full run with no change pauses watering until something changes', async () => {
  const d = await device();
  d.at(20, 0); d.at(20, min(20));
  assert.equal(d.fault(), 1);
  assert.equal(d.at(20, min(40)), false);
  assert.equal(d.at(23, min(41)), true, 'the reading moved');
  const e = await device();
  e.at(20, 0); e.at(20, min(20));
  e.command({ mode: 'auto', ts: T }, 0, min(35));
  assert.equal(e.at(20, min(35)), true, 'the farmer checked it');
});
test('wrong commands are ignored', async () => {
  const d = await device(); d.at(50, 0);
  for (const c of ['null', '', '{}', '{"mode":"manual_on"}', '{"ts":"x","mode":"manual_on"}', '{"ts":', '{"ts":99999999999999999999,"mode":"manual_on"}']) assert.equal(d.command(c, T, 0), 'none', c);
  d.command({ target: [80, 20], ts: T }, T, 0);
  d.command({ target: [0, 101], ts: T + 1 }, T, 0);
  assert.deepEqual([d.low(), d.high()], [40, 60]);
  d.command({ mode: 'manual_on', waterMinutes: 500, ts: T + 2 }, T, 0); d.tick(0);
  assert.equal(d.left(0), min(10));
});
test('a new target works and keeps the mode', async () => {
  const d = await device(); d.at(45, 0);
  d.command('{ "target" : [ 55 , 70 ], "ts" : 5 }', T, 0);
  assert.deepEqual([d.low(), d.high()], [55, 70]);
  assert.equal(d.at(45, 1), true);
  assert.equal(modes[d.mode()], 'auto');
});
test('water counter and new day', async () => {
  const d = await device();
  d.at(20, 0);
  for (let s = 1; s <= 600; s++) d.tick(s * 1000);
  assert.ok(Math.abs(d.litres() - 35) < .05, String(d.litres()));
  d.newDay();
  assert.equal(d.litres(), 0); assert.equal(d.runs(), 1);
});
test('still correct when the 49 day clock starts again from zero', async () => {
  const d = await device(); const t = 2 ** 32 - min(5);
  assert.equal(d.at(20, t), true);
  assert.equal(d.at(25, min(14.9)), true);
  assert.equal(d.at(25, min(15)), false);
  assert.equal(d.at(25, min(24.9)), false);
  assert.equal(d.at(25, min(25)), true);
});
test('pH from two buffer readings', async () => {
  const d = await loadRules();
  assert.equal(d.ph(2000, 2000, 2600), 7);
  assert.equal(Math.round(d.ph(2600, 2000, 2600) * 10), 40);
  assert.equal(d.ph(0, 2000, 2600), -1);
  assert.equal(d.ph(2000, 2000, 2000), -1);
});
test('less water for 2 days lowers the target, then ends by itself', async () => {
  const d = await device(); const H = 3600e3;
  assert.equal(d.at(45, 0), false);
  assert.equal(d.command({ lessHours: 48, ts: T }, T, 0), 'done');
  assert.deepEqual([d.lowNow(), d.highNow(), d.low(), d.high()], [30, 50, 40, 60]);
  assert.equal(d.at(35, min(1)), false);
  assert.equal(d.at(29, min(2)), true);
  assert.equal(d.at(50.1, min(3)), false);
  d.clock(T + 48 * H - 1); assert.equal(d.lowNow(), 30);
  d.clock(T + 48 * H); assert.equal(d.lowNow(), 40);
  assert.equal(d.at(35, min(4)), true);
});
test('less water: off, unknown time and wrong values', async () => {
  const d = await device();
  d.command({ lessHours: 48, ts: T }, T, 0);
  d.clock(0); assert.equal(d.lowNow(), 40); // no clock: water normally
  d.clock(T); assert.equal(d.lowNow(), 30);
  d.command({ lessHours: 0, ts: T + 1 }, T, 0); assert.equal(d.lowNow(), 40);
  d.command({ lessHours: 500, ts: T + 2 }, T, 0); assert.equal(d.lowNow(), 40);
  d.command({ target: [8, 30], lessHours: 1, ts: T + 3 }, T, 0);
  assert.deepEqual([d.lowNow(), d.highNow()], [5, 27]);
  assert.equal(modes[d.mode()], 'auto');
});
