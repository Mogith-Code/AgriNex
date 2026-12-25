// Loads the compiled firmware rules.
import { readFileSync } from 'node:fs';
export async function loadRules() {
  const { instance } = await WebAssembly.instantiate(readFileSync(new URL('./rules.wasm', import.meta.url)));
  const x = instance.exports;
  return {
    ...x,
    command(json, epochMs, now) {
      const b = new TextEncoder().encode((typeof json === 'string' ? json : JSON.stringify(json)).slice(0, 1000) + '\0');
      new Uint8Array(x.memory.buffer).set(b, x.buffer());
      return ['none', 'same', 'wait', 'old', 'done'][x.command(epochMs, now) + 1];
    },
    why() {
      const m = new Uint8Array(x.memory.buffer); let i = x.why(), s = '';
      while (m[i]) s += String.fromCharCode(m[i++]);
      return s;
    },
  };
}
export const modes = ['auto', 'manual_on', 'manual_off'];
