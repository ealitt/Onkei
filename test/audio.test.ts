import { describe, expect, it } from 'vitest';
import { noiseLoop } from '../src/audio/noise.ts';
import { planFade } from '../src/audio/sleep.ts';
// @ts-expect-error a plain script without types
import { makeLoop } from '../tools/build-sounds.mjs';

function seeded(seed: number) {
  return () => ((seed = (seed * 16807) % 2147483647) - 1) / 2147483646;
}

const RATE = 8000;
const energyAbove = (data: Float32Array) => {
  let steps = 0, total = 0;
  for (let i = 1; i < data.length; i++) { steps += (data[i]! - data[i - 1]!) ** 2; total += data[i]! ** 2; }
  return steps / total;
};

describe('noiseLoop', () => {
  it.each(['white', 'pink', 'brown', 'fan'] as const)('makes %s noise of the right length that never clips', (kind) => {
    const data = noiseLoop(kind, 4, RATE, seeded(7));
    expect(data).toHaveLength(4 * RATE);
    expect(data.every((value) => Math.abs(value) < 1)).toBe(true);
  });

  it('orders the colours from bright to dark', () => {
    const [white, pink, brown] = (['white', 'pink', 'brown'] as const).map((kind) => energyAbove(noiseLoop(kind, 4, RATE, seeded(7))));
    expect(white!).toBeGreaterThan(pink!);
    expect(pink!).toBeGreaterThan(brown!);
  });

  it('joins its end to its start without a jump', () => {
    const data = noiseLoop('brown', 4, RATE, seeded(7));
    let largest = 0;
    for (let i = 1; i < data.length; i++) largest = Math.max(largest, Math.abs(data[i]! - data[i - 1]!));
    expect(Math.abs(data[0]! - data.at(-1)!)).toBeLessThanOrEqual(largest * 1.5);
  });
});

describe('makeLoop', () => {
  it('repeats the audio from across the loop point in the pads', () => {
    const rate = 100, loop = 10, fade = 2, pad = 0.5;
    const pcm = Float32Array.from({ length: (loop + fade) * rate * 2 }, (_, i) => Math.sin(i / 9));
    const out: Float32Array = makeLoop(pcm, rate, loop, fade, pad);
    expect(out).toHaveLength((loop + pad * 2) * rate * 2);
    for (let i = 0; i < pad * 2 * rate * 2; i++) expect(out[i]).toBe(out[i + loop * rate * 2]);
  });
});

describe('planFade', () => {
  const now = 1_000_000;
  it('waits, then fades to silence at the end', () => {
    const plan = planFade({ endsAt: now + 600_000, fadeMs: 120_000 }, now);
    expect(plan).toMatchObject({ level: 1, startIn: 480, duration: 120 });
    expect(plan.curve[0]).toBe(1);
    expect(plan.curve.at(-1)).toBe(0);
  });

  it('only ever goes down', () => {
    const { curve } = planFade({ endsAt: now + 60_000, fadeMs: 60_000 }, now);
    for (let i = 1; i < curve.length; i++) expect(curve[i]!).toBeLessThan(curve[i - 1]!);
  });

  it('picks up in the middle of a fade', () => {
    const plan = planFade({ endsAt: now + 30_000, fadeMs: 60_000 }, now);
    expect(plan).toMatchObject({ level: 0.25, startIn: 0, duration: 30 });
    expect(plan.curve[0]).toBeCloseTo(0.25);
  });

  it('is silent once the time has passed', () => {
    const plan = planFade({ endsAt: now - 1, fadeMs: 60_000 }, now);
    expect(plan.level).toBe(0);
    expect(plan.curve.every((value) => value === 0)).toBe(true);
  });
});
