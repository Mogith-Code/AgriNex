// Writes app/test/firmware_trace.dart: what the real firmware rules decide in a long, mixed run.
// The app test replays it. Run after a change in rules.h:  node firmware/test/make_trace.mjs
import { writeFileSync } from 'node:fs';
import { loadRules, modes } from './rules.mjs';
let seed = 7;
const rnd = (n) => (seed = (seed * 48271) % 2147483647) % n;
const d = await loadRules(); d.reset(); d.calibrate(3200, 1300);
let now = 0, pct = 45, ts = 1790000000000; const rows = [];
for (let i = 0; i < 800; i++) {
  now += 5000 + rnd(110) * 1000;
  pct = Math.max(5, Math.min(90, pct + (d.pump() ? 1 + rnd(4) : -rnd(3))));
  const broken = rnd(40) === 0, what = rnd(25);
  let op = '';
  if (what === 0) { const m = 1 + rnd(20); op = `on ${m}`; d.command({ mode: 'manual_on', waterMinutes: m, ts: ++ts }, ts, now); }
  if (what === 1) { op = 'off'; d.command({ mode: 'manual_off', ts: ++ts }, ts, now); }
  if (what >= 2 && what <= 4) { op = 'auto'; d.command({ mode: 'auto', ts: ++ts }, ts, now); }
  if (what === 5) { const a = 25 + rnd(30), b = a + 8 + rnd(20); op = `target ${a} ${b}`; d.command({ target: [a, b], ts: ++ts }, ts, now); }
  d.sample(broken ? 0 : Math.round(3200 - 19 * pct), 5); d.tick(now);
  if (d.fault() && !broken) throw new Error('unexpected fault');
  rows.push(`  (${now}, ${broken ? 'null' : d.moisture().toFixed(4)}, '${op}', ${!!d.pump()}, '${modes[d.mode()]}', ${d.left(now)}),`);
}
writeFileSync(new URL('../../app/test/firmware_trace.dart', import.meta.url), `// Made by firmware/test/make_trace.mjs. Do not edit.\n/// (time ms, moisture or null, command, pump, mode, time left ms)\nconst firmwareTrace = <(int, double?, String, bool, String, int)>[\n${rows.join('\n')}\n];\n`);
console.log(rows.length, 'steps, pump on in', rows.filter((r) => r.includes(', true,')).length);
