// AgriNex device simulator. Two things in one small program, only for development:
//  1. a local stand-in for the Firebase Realtime Database (same web addresses and JSON)
//  2. a simulated field device that runs the real firmware rules (firmware/agrinex-device/rules.h)
//
//   node tool/device_sim/server.mjs [--port 8200] [--speed 1]
//
// Control page: http://localhost:8200/   --speed 60 makes one second count as one minute.
import http from 'node:http';
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { loadRules, modes } from '../../firmware/test/rules.mjs';

const HOUR = 3600000, DAY = 24 * HOUR, SRI_LANKA = 5.5 * HOUR;

// ---------- The part of the Realtime Database that the app and device use ----------
export class Database {
  root = {};
  static parts = (path) => path.split('/').filter(Boolean).map(decodeURIComponent);
  static clean(v) {
    if (v === null || typeof v !== 'object') return v;
    if (v['.sv'] === 'timestamp') return Date.now();
    if (Array.isArray(v)) return v.map(Database.clean);
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, Database.clean(x)]).filter(([, x]) => x !== null));
  }
  get(path) { return Database.parts(path).reduce((o, k) => (o && typeof o === 'object' && Object.hasOwn(o, k) ? o[k] : null), this.root); }
  set(path, value) {
    const parts = Database.parts(path), last = parts.pop();
    if (parts.concat(last).some((k) => ['__proto__', 'constructor', 'prototype'].includes(k))) throw new Error('bad path');
    if (last === undefined) { this.root = value ?? {}; return; }
    let o = this.root;
    for (const k of parts) o = Object.hasOwn(o, k) && typeof o[k] === 'object' && o[k] ? o[k] : (o[k] = {});
    if (value === null) delete o[last]; else o[last] = value;
  }
}

// ---------- The simulated field ----------
export class FieldDevice {
  online = true; probe = true; dht = true; soilPct = 42; pipe = true;
  wifi = 'Mogith_Home';
  constructor(rules, db, { id = 'AGX-2041', speed = 1 } = {}) {
    Object.assign(this, { rules, db, id, speed });
    this.start = Date.now(); this.last = 0; this.lastSend = -1e9; this.queue = []; this.hour = null;
    rules.reset(); rules.calibrate(3200, 1300);
    this.sampleHistory();
  }
  now() { return Math.round((Date.now() - this.start) * this.speed) >>> 0; }
  // Three days of made-up history, so the charts have something to show. It is marked `sample`.
  sampleHistory() {
    const from = Math.floor(Date.now() / HOUR) * HOUR - 72 * HOUR, out = {};
    let m = 55;
    for (let t = from; t < from + 72 * HOUR; t += HOUR) {
      const h = new Date(t + SRI_LANKA).getUTCHours(), runs = [];
      const past = Math.floor((t + SRI_LANKA) / DAY) < Math.floor((Date.now() + SRI_LANKA) / DAY); // today's runs are counted by the device itself
      if (h === 6 && past) { runs.push({ start: t, seconds: 600, litres: 35, manual: false }); m = 58; } else m = Math.max(42, m - .7);
      out[t] = { moisture: +m.toFixed(1), ph: 6.4, soilTemp: 21, airTemp: +(21 + 4 * Math.sin((h - 9) / 24 * 2 * Math.PI)).toFixed(1), humidity: 78, litres: runs.length ? 35 : 0, ...(runs.length ? { runs } : {}), sample: true };
    }
    this.db.set(`devices/${this.id}/history`, out);
  }
  step() {
    const now = this.now(), r = this.rules, minutes = (now - this.last) / 60000;
    this.last = now;
    // Watering lifts the moisture about 2 % a minute; the field dries slowly.
    this.soilPct = Math.max(2, Math.min(95, this.soilPct + minutes * (r.pump() ? (this.pipe ? 2 : 0) : -.02)));
    r.sample(this.probe ? Math.round(3200 - 19 * this.soilPct) : 0, this.probe ? 8 : 0);
    const day = Math.floor((Date.now() + SRI_LANKA) / DAY);
    if (this.day && day !== this.day) r.newDay();
    this.day = day;
    let changed = false;
    if (this.online) {
      const c = this.db.get(`devices/${this.id}/commands`);
      if (c) changed = ['done', 'old'].includes(r.command(c, Date.now(), now));
    }
    r.clock(Date.now());
    if (r.tick(now)) { changed = true; this.switched(now); }
    if (r.fault() !== this.wasFault) { this.wasFault = r.fault(); changed = true; }
    this.record();
    if (this.online && (changed || Date.now() - this.lastSend >= 5000)) this.send(now);
  }
  switched(now) {
    if (this.rules.pump()) { this.run = { start: Date.now(), from: now, manual: modes[this.rules.mode()] === 'manual_on' }; return; }
    const { start, from, manual } = this.run;
    this.record();
    this.hour.litres += this.rules.runLitres();
    this.hour.runs.push({ start, seconds: Math.round((now - from) / 1000), litres: +this.rules.runLitres().toFixed(1), manual });
  }
  record() {
    const start = Math.floor(Date.now() / HOUR) * HOUR;
    if (this.hour && this.hour.start !== start) { this.queue.push(this.hour); this.hour = null; }
    this.hour ??= { start, sum: 0, n: 0, litres: 0, runs: [] };
    if (this.rules.hasMoisture()) { this.hour.sum += this.rules.moisture(); this.hour.n++; }
  }
  send(now) {
    const r = this.rules, one = (v) => +v.toFixed(1);
    this.lastSend = Date.now();
    this.db.set(`devices/${this.id}/live`, {
      ...(r.hasMoisture() ? { moisture: one(r.moisture()) } : {}), ph: 6.4, soilTemp: 21, ...(this.dht ? { airTemp: 24, humidity: 78 } : {}),
      litresToday: one(r.litres()), runLitres: one(r.runLitres()), runFrom: one(r.startMoisture()), leftSec: Math.round(r.left(now) / 1000), pumpRuns: r.runs(), rssi: -58,
      pump: !!r.pump(), resting: !!r.resting(), fault: !!r.fault(), mode: modes[r.mode()], target: [r.low(), r.high()], firmware: '2.1.0', simulated: true, ...(r.lessUntil() ? { lessUntil: r.lessUntil() } : {}), cmd: r.lastCommand(), ts: Date.now(),
    });
    for (const h of this.queue.splice(0)) this.db.set(`devices/${this.id}/history/${h.start}`, { ...(h.n ? { moisture: one(h.sum / h.n) } : {}), ph: 6.4, soilTemp: 21, airTemp: 24, humidity: 78, litres: one(h.litres), ...(h.runs.length ? { runs: h.runs } : {}) });
  }
}

export async function startServer({ port = 8200, speed = 1, tick = 500 } = {}) {
  const db = new Database();
  const device = new FieldDevice(await loadRules(), db, { speed });
  device.step();
  const timer = setInterval(() => device.step(), tick);
  const page = readFileSync(new URL('./page.html', import.meta.url));

  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://localhost');
    const send = (code, body) => {
      res.writeHead(code, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': 'GET,PUT,PATCH,POST,DELETE', 'Access-Control-Allow-Headers': 'Content-Type' });
      res.end(JSON.stringify(body));
    };
    try {
      if (req.method === 'OPTIONS') return send(204, null);
      let text = '';
      for await (const part of req) { text += part; if (text.length > 100000) return send(413, { error: 'too big' }); }
      if (url.pathname === '/') { res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }); return res.end(page); }

      // Control page
      if (url.pathname === '/sim' && req.method === 'POST') {
        const s = JSON.parse(text);
        for (const k of ['online', 'probe', 'dht', 'pipe']) if (typeof s[k] === 'boolean') device[k] = s[k];
        if (Number.isFinite(s.soilPct)) device.soilPct = Math.max(0, Math.min(100, s.soilPct));
        device.step();
        return send(200, device.info());
      }
      if (url.pathname === '/sim') return send(200, device.info());

      // Wi-Fi setup pages, the same as on the device
      if (url.pathname === '/networks') return send(200, [{ ssid: 'Mogith_Home', rssi: -48 }, { ssid: 'Dialog 4G', rssi: -63 }, { ssid: 'Farm_Office', rssi: -79 }]);
      if (url.pathname === '/status') return send(200, { id: device.id, firmware: '2.1.0', connected: !!device.wifi });
      if (url.pathname === '/wifi' && req.method === 'POST') {
        const f = new URLSearchParams(text), ssid = f.get('ssid') ?? '', pass = f.get('pass') ?? '';
        if (!ssid || (pass && pass.length < 8)) return send(400, { ok: false });
        // The password "wrong-password" plays the wrong password case.
        device.wifi = pass === 'wrong-password' ? '' : ssid;
        return send(202, { ok: true });
      }

      // Database
      if (!url.pathname.endsWith('.json')) return send(404, { error: 'not found' });
      const path = url.pathname.slice(1, -5);
      if (req.method === 'GET') {
        let v = db.get(path);
        const from = url.searchParams.get('startAt');
        if (v && from && url.searchParams.get('orderBy') === '"$key"') v = Object.fromEntries(Object.entries(v).filter(([k]) => Number(k) >= Number(JSON.parse(from))));
        return send(200, v);
      }
      const body = text ? Database.clean(JSON.parse(text)) : null;
      if (req.method === 'PUT') { db.set(path, body); return send(200, body); }
      if (req.method === 'PATCH') { for (const [k, v] of Object.entries(body)) db.set(`${path}/${k}`, v); return send(200, body); }
      if (req.method === 'DELETE') { db.set(path, null); return send(200, null); }
      send(405, { error: 'method' });
    } catch (e) { send(400, { error: String(e.message ?? e) }); }
  });
  device.info = () => ({ online: device.online, probe: device.probe, dht: device.dht, pipe: device.pipe, soilPct: device.soilPct, wifi: device.wifi, speed, why: device.rules.why(), live: db.get(`devices/${device.id}/live`) });
  await new Promise((ok, no) => server.once('error', no).listen(port, '127.0.0.1', ok));
  return { db, device, port: server.address().port, close() { clearInterval(timer); server.closeAllConnections(); server.close(); } };
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const arg = (name, d) => { const i = process.argv.indexOf('--' + name); return i < 0 ? d : Number(process.argv[i + 1]); };
  const s = await startServer({ port: arg('port', 8200), speed: arg('speed', 1) });
  console.log(`AgriNex device simulator: http://localhost:${s.port}/`);
}
