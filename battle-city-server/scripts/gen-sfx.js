// Generates simple procedural WAV sound effects for the game client.
// Run once with: node scripts/gen-sfx.js
import { writeFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const OUT_DIR = join(__dirname, '..', '..', 'battle-city-client', 'assets', 'sfx');
const RATE = 22050;

function toWav(samples) {
  const numSamples = samples.length;
  const buffer = Buffer.alloc(44 + numSamples * 2);
  buffer.write('RIFF', 0);
  buffer.writeUInt32LE(36 + numSamples * 2, 4);
  buffer.write('WAVE', 8);
  buffer.write('fmt ', 12);
  buffer.writeUInt32LE(16, 16);
  buffer.writeUInt16LE(1, 20); // PCM
  buffer.writeUInt16LE(1, 22); // mono
  buffer.writeUInt32LE(RATE, 24);
  buffer.writeUInt32LE(RATE * 2, 28);
  buffer.writeUInt16LE(2, 32);
  buffer.writeUInt16LE(16, 34);
  buffer.write('data', 36);
  buffer.writeUInt32LE(numSamples * 2, 40);
  for (let i = 0; i < numSamples; i++) {
    let s = Math.max(-1, Math.min(1, samples[i]));
    buffer.writeInt16LE((s * 32767) | 0, 44 + i * 2);
  }
  return buffer;
}

function build(duration, fn) {
  const n = Math.floor(RATE * duration);
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) out[i] = fn(i / RATE, i / n);
  return out;
}

const square = (t, f) => (Math.sin(2 * Math.PI * f * t) >= 0 ? 1 : -1);
const sine = (t, f) => Math.sin(2 * Math.PI * f * t);
const noise = () => Math.random() * 2 - 1;

// Looping chiptune background track (Am - F - C - G).
function buildMusic() {
  const stepDur = 0.14; // seconds per arpeggio step
  const stepsPerBar = 8;
  const chords = [
    { bass: 110.0, notes: [440.0, 523.25, 659.25, 523.25] }, // Am
    { bass: 87.31, notes: [349.23, 440.0, 523.25, 440.0] }, // F
    { bass: 130.81, notes: [523.25, 659.25, 783.99, 659.25] }, // C
    { bass: 98.0, notes: [392.0, 493.88, 587.33, 493.88] }, // G
  ];
  const totalSteps = chords.length * stepsPerBar;
  const n = Math.floor(RATE * stepDur * totalSteps);
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const step = Math.floor(t / stepDur);
    const bar = Math.floor(step / stepsPerBar) % chords.length;
    const chord = chords[bar];
    const stepInBar = step % stepsPerBar;
    const noteFreq = chord.notes[stepInBar % chord.notes.length];
    const stepT = (t % stepDur) / stepDur;
    const env = Math.exp(-stepT * 2.5) * 0.9 + 0.1;
    const lead = square(t, noteFreq) * env * 0.14;
    const bass = (sine(t, chord.bass) * 0.6 + sine(t, chord.bass * 2) * 0.2) * 0.16;
    // gentle fade at very start/end to reduce loop seam click
    let edge = 1;
    if (i < 400) edge = i / 400;
    else if (i > n - 400) edge = (n - i) / 400;
    out[i] = (lead + bass) * edge;
  }
  return out;
}

const sfx = {
  shoot: build(0.13, (t, p) => {
    const env = Math.exp(-p * 6);
    const freq = 420 - 200 * p;
    return (square(t, freq) * 0.5 + noise() * 0.2) * env * 0.6;
  }),
  hit: build(0.09, (t, p) => {
    return noise() * Math.exp(-p * 10) * 0.7;
  }),
  explosion: build(0.45, (t, p) => {
    const env = Math.exp(-p * 4);
    return (noise() * 0.8 + sine(t, 70) * 0.4) * env * 0.85;
  }),
  pickup: build(0.28, (t, p) => {
    const env = Math.sin(Math.PI * p);
    const freq = p < 0.5 ? 660 : 990;
    return sine(t, freq) * env * 0.5;
  }),
  click: build(0.05, (t, p) => sine(t, 800) * Math.exp(-p * 12) * 0.4),
  music: buildMusic(),
};

mkdirSync(OUT_DIR, { recursive: true });
for (const [name, samples] of Object.entries(sfx)) {
  const path = join(OUT_DIR, `${name}.wav`);
  writeFileSync(path, toWav(samples));
  console.log('wrote', path);
}
console.log('SFX generation complete.');
