import recorded from './recorded.json' with { type: 'json' };

export type NoiseKind = 'white' | 'pink' | 'brown' | 'fan';

interface SoundBase {
  id: string;
  name: string;
  group: string;
  description: string;
  tags: string[];
  /** Tile colour, as an HSL hue. */
  hue: number;
}

export interface RecordedSound extends SoundBase {
  kind: 'recorded';
  title: string;
  author: string;
  license: string;
  page: string;
  bytes: number;
  rev: string;
  loopStart: number;
  loopEnd: number;
}

export interface NoiseSound extends SoundBase {
  kind: 'noise';
  noise: NoiseKind;
}

/** A sound the owner added from their own files. It exists on one device only. */
export interface CustomSound extends SoundBase {
  kind: 'custom';
}

export type Sound = RecordedSound | NoiseSound | CustomSound;

const noise = (id: NoiseKind, name: string, description: string, tags: string[], hue: number): NoiseSound =>
  ({ id, noise: id, kind: 'noise', group: 'Noise', name, description, tags, hue });

export const CATALOG: readonly (RecordedSound | NoiseSound)[] = [
  noise('white', 'White Noise', 'Bright, even hiss', ['noise', 'focus', 'masking'], 220),
  noise('pink', 'Pink Noise', 'Softer than white, like steady rain', ['noise', 'focus', 'sleep'], 335),
  noise('brown', 'Brown Noise', 'Deep, low rumble', ['noise', 'deep', 'focus', 'sleep'], 28),
  noise('fan', 'Box Fan', 'Synthesized fan with a low hum', ['noise', 'fan', 'sleep', 'masking'], 180),
  ...recorded.map((sound): RecordedSound => ({ ...sound, kind: 'recorded' })),
];

export const RECORDED = CATALOG.filter((sound): sound is RecordedSound => sound.kind === 'recorded');

/** Relative to the page, so the app also works in a subfolder such as on GitHub Pages. */
export const soundUrl = (sound: RecordedSound) => `sounds/${sound.id}.m4a?v=${sound.rev}`;
