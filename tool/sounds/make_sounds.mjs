// Makes the recap's sounds from scratch (no samples, no licences).
//   node tool/sounds/make_sounds.mjs
// lib/sound/soundtrack.dart puts them together, scene by scene.
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const RATE = 32000, TAU = Math.PI * 2;
const out = join(dirname(fileURLToPath(import.meta.url)), '../../assets/sounds');
mkdirSync(out, { recursive: true });

class Sound {
  constructor(seconds, seed) { this.data = new Float32Array(Math.ceil(seconds * RATE)); this.seed = seed; }
  random() { this.seed = (this.seed * 16807) % 2147483647; return this.seed / 2147483647; }
  // Up to `gain` in `a` seconds, then dying away in `d`.
  static level(t, gain, a, d) { return t < a ? gain * t / a : gain * (1e-4 / gain) ** ((t - a) / d); }
  each(at, seconds, f) {
    const from = Math.round(at * RATE), n = Math.min(this.data.length - from, Math.ceil(seconds * RATE));
    for (let i = 0; i < n; i++) this.data[from + i] += f(i / RATE);
    return this;
  }
  // A tone, sliding from f to `to`.
  tone(at, { f, to = f, gain = .3, a = .002, d = .2, shape = 'sine' }) {
    let phase = 0;
    const wave = { sine: Math.sin, triangle: (p) => 2 / Math.PI * Math.asin(Math.sin(p)), saw: (p) => 2 * ((p / TAU) % 1) - 1 }[shape];
    return this.each(at, a + d, (t) => { phase += TAU * f * (to / f) ** Math.min(1, t / d) / RATE; return wave(phase) * Sound.level(t, gain, a, d); });
  }
  // Noise through a filter, sliding from f to `to`.
  hiss(at, { f, to = f, q = .8, gain = .3, a = .002, d = .08, low = false }) {
    let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
    return this.each(at, a + d, (t) => {
      const w = TAU * f * (to / f) ** Math.min(1, t / (a + d)) / RATE, c = Math.cos(w), s = Math.sin(w) / (2 * q);
      const b0 = low ? (1 - c) / 2 : s, b1 = low ? 1 - c : 0, b2 = low ? b0 : -s, a0 = 1 + s;
      const x = this.random() * 2 - 1, y = (b0 * x + b1 * x1 + b2 * x2 + 2 * c * y1 - (1 - s) * y2) / a0;
      x2 = x1; x1 = x; y2 = y1; y1 = y;
      return y * Sound.level(t, gain, a, d);
    });
  }
  save(name) {
    const n = this.data.length, b = Buffer.alloc(44 + n * 2);
    b.write('RIFF', 0); b.writeUInt32LE(36 + n * 2, 4); b.write('WAVEfmt ', 8);
    b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(RATE, 24);
    b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 2, 40);
    let peak = 0;
    for (let i = 0; i < n; i++) { const v = this.data[i]; peak = Math.max(peak, Math.abs(v)); b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2); }
    writeFileSync(join(out, `${name}.wav`), b);
    console.log(name.padEnd(6), `${(n / RATE).toFixed(2)} s`, `peak ${peak.toFixed(2)}`);
  }
}

// A rubber stamp on card, and the ink letting go.
new Sound(.16, 1).tone(0, { f: 170, to: 62, gain: .5, d: .11 }).hiss(0, { f: 900, q: .5, gain: .5, d: .05 })
  .hiss(.05, { f: 2600, q: 1.4, gain: .07, d: .05 }).save('stamp');
// A book put down on another.
new Sound(.12, 2).tone(0, { f: 210, to: 95, gain: .42, d: .1 }).hiss(0, { f: 1500, q: .7, gain: .34, d: .045 })
  .hiss(.01, { f: 4200, q: .6, gain: .08, d: .09 }).save('book');
// A thumb piano, on E (MIDI 64).
const E = 440 * 2 ** ((64 - 69) / 12);
new Sound(1.15, 3).tone(0, { f: E, gain: .26, d: 1.1 }).tone(0, { f: E * 3.01, gain: .05, d: .28 })
  .hiss(0, { f: E * 4, q: 3, gain: .05, d: .02 }).save('note');
// Something large moving fast.
new Sound(.66, 4).hiss(0, { f: 380, to: 2400, q: .9, gain: .22, a: .42, d: .24 }).save('air');
// The thickest book of the year hitting a table, and what stands on it.
const boom = new Sound(1.05, 5).tone(0, { f: 92, to: 30, gain: .56, d: 1 }).hiss(0, { f: 420, q: .4, gain: .42, d: .26, low: true })
  .hiss(0, { f: 2000, q: .4, gain: .16, d: .07 });
for (let i = 0; i < 7; i++) boom.tone(.1 + i * .085, { f: 2300 + i % 3 * 340, gain: .075 * (1 - i / 8), d: .05, shape: 'triangle' });
boom.save('boom');
// A panel of the manga page landing. The blow comes .13 s in.
new Sound(.35, 6).hiss(0, { f: 900, to: 5200, q: .8, gain: .2, a: .11, d: .05 }).tone(.13, { f: 130, to: 48, gain: .36, d: .2 })
  .hiss(.13, { f: 3100, q: .4, gain: .19, d: .07 }).save('slam');
// An index card.
const card = new Sound(.1, 7).tone(.03, { f: 260, to: 190, gain: .1, d: .05 });
[.2, .26, .14].forEach((gain, i) => card.hiss([0, .016, .036][i], { f: 3400 - i * 600, q: 1.1, gain, d: .028 }));
card.save('card');
// A wooden drawer.
new Sound(.75, 8).hiss(0, { f: 240, to: 420, q: .9, gain: .4, a: .27, d: .18 }).tone(.45, { f: 150, to: 70, gain: .5, d: .14 })
  .tone(.47, { f: 1900, gain: .05, d: .25, shape: 'triangle' }).save('slide');
// A paw.
new Sound(.08, 9).tone(0, { f: 240, to: 120, gain: .18, d: .06 }).hiss(0, { f: 700, gain: .12, d: .03 }).save('pat');
const purr = new Sound(2.25, 10);
for (let t = 0; t < 2.2; t += .043) {
  purr.hiss(t, { f: 210, q: .9, gain: .5 * Math.sin(Math.PI * t / 2.2) * (.7 + .3 * Math.sin(t * 5)) + .001, a: .006, d: .026, low: true });
}
purr.save('purr');
// Chains and wood.
new Sound(.4, 11).tone(0, { f: 620, to: 700, gain: .03, a: .05, d: .12, shape: 'saw' }).tone(.2, { f: 700, to: 590, gain: .025, a: .05, d: .12, shape: 'saw' }).save('creak');
