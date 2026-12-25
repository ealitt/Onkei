import type { Layers, Preset } from '../shared/protocol.ts';
import { LIMITS } from '../shared/protocol.ts';
import type { CustomSound } from '../shared/catalog.ts';
import type { OutputMode } from '../audio/output.ts';

export const THEMES = ['auto', 'earth', 'moss', 'stone', 'clay', 'mist', 'night'] as const;
export type Theme = (typeof THEMES)[number];

/** Everything kept between visits, apart from audio. */
export interface Saved {
  layers: Layers;
  /** Last volume of every sound, also of those not in the mix. */
  volumes: Layers;
  master: number;
  presets: Preset[];
  custom: CustomSound[];
  theme: Theme;
  output: OutputMode;
  sleepMinutes: number;
  fadeMinutes: number;
}

const KEY = 'onkei';

const DEFAULTS: Saved = {
  layers: {}, volumes: {}, master: 1, presets: [], custom: [],
  theme: 'auto', output: 'direct', sleepMinutes: 30, fadeMinutes: 5,
};

export const clampVolume = (value: number) => (Number.isFinite(value) ? Math.min(1, Math.max(0, value)) : 0);

export function cleanLayers(value: unknown): Layers {
  if (typeof value !== 'object' || value === null) return {};
  const entries = Object.entries(value).filter((entry): entry is [string, number] => typeof entry[1] === 'number');
  return Object.fromEntries(entries.slice(0, LIMITS.layers).map(([id, volume]) => [id, clampVolume(volume)]));
}

export function parseSaved(text: string | null): Saved {
  try {
    const value = JSON.parse(text ?? '{}') as Partial<Saved>;
    return {
      ...DEFAULTS, ...value,
      layers: cleanLayers(value.layers),
      theme: THEMES.includes(value.theme!) ? value.theme! : 'auto',
      output: value.output === 'stream' ? 'stream' : 'direct',
    };
  } catch {
    return { ...DEFAULTS };
  }
}

export const load = () => parseSaved(localStorage.getItem(KEY));
export const save = (saved: Saved) => localStorage.setItem(KEY, JSON.stringify(saved));
