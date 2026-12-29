// node --test tool/device_sim/server.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { startServer } from './server.mjs';
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
async function start(t, o) {
  const s = await startServer({ port: 0, tick: 20, ...o }); t.after(() => s.close());
  const at = `http://127.0.0.1:${s.port}/`;
  const call = async (method, path, body) => (await fetch(at + path, { method, body: body && (typeof body === 'string' ? body : JSON.stringify(body)) })).json();
  return { s, call, live: () => call('GET', 'devices/AGX-2041/live.json'), put: (c) => call('PUT', 'devices/AGX-2041/commands.json', { ...c, ts: { '.sv': 'timestamp' } }) };
}
test('Water now, then Stop pump', async (t) => {
  const { live, put } = await start(t);
  assert.equal((await live()).pump, false);
  const sent = await put({ mode: 'manual_on', waterMinutes: 10 }); await wait(80);
  let l = await live(); assert.equal(l.cmd, sent.ts); assert.equal(l.pump, true); assert.equal(l.mode, 'manual_on'); assert.ok(l.leftSec > 590 && l.leftSec <= 600);
  await put({ mode: 'manual_off' }); await wait(80);
  l = await live(); assert.equal(l.pump, false); assert.equal(l.mode, 'manual_off');
});
test('a full automatic run, 600 times faster', async (t) => {
  const { call, live } = await start(t, { speed: 600 });
  await call('POST', 'sim', { soilPct: 35 }); await wait(60);
  assert.equal((await live()).pump, true);
  await wait(2000);
  const l = await live(); assert.equal(l.pump, false); assert.ok(l.moisture >= 58, String(l.moisture)); assert.equal(l.pumpRuns, 1);
});
test('probe unplugged = fault and no moisture value; offline = no new messages', async (t) => {
  const { call, live, put } = await start(t);
  await call('POST', 'sim', { probe: false }); await wait(60);
  let l = await live(); assert.equal(l.fault, true); assert.ok(!('moisture' in l));
  await call('POST', 'sim', { probe: true, online: false }); await wait(60);
  const ts = (await live()).ts;
  await put({ mode: 'manual_on' }); await wait(100);
  l = await live(); assert.equal(l.ts, ts); assert.equal(l.pump, false);
});
test('history by date, Wi-Fi setup and wrong requests', async (t) => {
  const { s, call } = await start(t);
  const all = await call('GET', 'devices/AGX-2041/history.json'); assert.equal(Object.keys(all).length, 72);
  const from = Date.now() - 24 * 3600000;
  const day = await call('GET', `devices/AGX-2041/history.json?orderBy="$key"&startAt="${from}"`);
  assert.ok(Object.keys(day).length >= 23 && Object.keys(day).every((k) => k >= from));
  assert.equal((await call('POST', 'wifi', 'ssid=&pass=')).ok, false);
  assert.equal((await call('POST', 'wifi', 'ssid=Farm&pass=12345678')).ok, true); assert.equal(s.device.wifi, 'Farm');
  assert.ok((await call('PUT', 'devices/__proto__/x.json', { a: 1 })).error);
  assert.ok((await call('PUT', 'a.json', '{bad')).error);
  assert.equal(await call('GET', 'nothing/here.json'), null);
});
