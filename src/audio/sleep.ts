import type { SleepTimer } from '../shared/protocol.ts';

export interface FadePlan {
  /** Level right now, 0 to 1. */
  level: number;
  /** Seconds until the level starts to move. */
  startIn: number;
  /** Seconds the remaining fade takes. */
  duration: number;
  /** Levels spread evenly over `duration`. */
  curve: Float32Array<ArrayBuffer>;
}

const STEPS = 128;

/** Loudness drops evenly to the ear: a squared curve rather than a line. */
const levelAt = (left: number, fade: number) => (left >= fade ? 1 : (Math.max(0, left) / fade) ** 2);

/** The rest of a sleep fade as seen from `now`, also when it has already begun. */
export function planFade(timer: SleepTimer, now: number): FadePlan {
  const left = Math.max(0, timer.endsAt - now) / 1000;
  const fade = Math.max(0.05, timer.fadeMs / 1000);
  const duration = Math.max(0.05, Math.min(left, fade));
  const curve = new Float32Array(STEPS);
  for (let i = 0; i < STEPS; i++) curve[i] = levelAt(duration * (1 - i / (STEPS - 1)), fade);
  if (left <= 0) curve.fill(0);
  return { level: levelAt(left, fade), startIn: Math.max(0, left - fade), duration, curve };
}
