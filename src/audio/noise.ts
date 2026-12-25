import type { NoiseKind } from '../shared/catalog.ts';

const FADE_SECONDS = 1;
const LEVEL: Record<NoiseKind, number> = { white: 0.05, pink: 0.07, brown: 0.12, fan: 0.09 };

type Random = () => number;
type Filter = (white: number, index: number) => number;

/** Paul Kellet's refined pink noise filter, as in the original app. */
function pinkFilter(): (white: number) => number {
  let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
  return (white: number) => {
    b0 = 0.99886 * b0 + white * 0.0555179;
    b1 = 0.99332 * b1 + white * 0.0750759;
    b2 = 0.969 * b2 + white * 0.153852;
    b3 = 0.8665 * b3 + white * 0.3104856;
    b4 = 0.55 * b4 + white * 0.5329522;
    b5 = -0.7616 * b5 - white * 0.016898;
    const pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362;
    b6 = white * 0.115926;
    return pink;
  };
}

function brownFilter(): Filter {
  let last = 0;
  return (white) => (last = (last + 0.02 * white) / 1.02);
}

function fanFilter(sampleRate: number): Filter {
  const pink = pinkFilter();
  let low = 0;
  const smooth = 1 - Math.exp((-2 * Math.PI * 900) / sampleRate);
  return (white, index) => {
    low += (pink(white) - low) * smooth;
    // Whole-number frequencies stay in phase across a loop of whole seconds.
    const t = (2 * Math.PI * index) / sampleRate;
    return low + 0.1 * Math.sin(t * 118) + 0.04 * Math.sin(t * 236);
  };
}

function createFilter(kind: NoiseKind, sampleRate: number): Filter {
  if (kind === 'pink') return pinkFilter();
  if (kind === 'brown') return brownFilter();
  if (kind === 'fan') return fanFilter(sampleRate);
  return (white) => white;
}

/** One channel of noise whose end runs smoothly into its start. */
export function noiseLoop(kind: NoiseKind, seconds: number, sampleRate: number, random: Random = Math.random): Float32Array<ArrayBuffer> {
  const length = seconds * sampleRate;
  const fade = FADE_SECONDS * sampleRate;
  const filter = createFilter(kind, sampleRate);
  for (let i = -sampleRate; i < 0; i++) filter(random() * 2 - 1, i); // let the filter settle
  const raw = new Float32Array(length + fade);
  for (let i = 0; i < raw.length; i++) raw[i] = filter(random() * 2 - 1, i);

  const out = raw.slice(0, length);
  for (let i = 0; i < fade; i++) {
    const angle = (i / fade) * (Math.PI / 2);
    out[i] = raw[i]! * Math.sin(angle) + raw[length + i]! * Math.cos(angle);
  }
  let sum = 0;
  for (const value of out) sum += value * value;
  const gain = LEVEL[kind] / Math.sqrt(sum / length);
  for (let i = 0; i < length; i++) out[i] = Math.max(-1, Math.min(1, out[i]! * gain));
  return out;
}
