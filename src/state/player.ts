import { computed, effect, signal } from '@preact/signals';
import { Engine } from '../audio/engine.ts';
import type { OutputMode } from '../audio/output.ts';
import { CATALOG, type CustomSound, type Sound } from '../shared/catalog.ts';
import { LIMITS, type Layers, type Preset, type SleepTimer } from '../shared/protocol.ts';
import { strings } from '../ui/strings.ts';
import { clampVolume, cleanLayers, load, save, type Theme } from './storage.ts';

const saved = load();
const DEFAULT_VOLUME = 0.7;

export const layers = signal<Layers>(saved.layers);
export const volumes = signal<Layers>(saved.volumes);
export const master = signal(saved.master);
export const presets = signal<Preset[]>(saved.presets);
export const custom = signal<CustomSound[]>(saved.custom);
export const theme = signal<Theme>(saved.theme);
export const outputMode = signal<OutputMode>(saved.output);
export const sleepMinutes = signal(saved.sleepMinutes);
export const fadeMinutes = signal(saved.fadeMinutes);

export const playing = signal(false);
export const needsTap = signal(false);
export const sleep = signal<SleepTimer | null>(null);
export const loading = signal<ReadonlySet<string>>(new Set());
export const notice = signal('');

export const sounds = computed<Sound[]>(() => [...CATALOG, ...custom.value]);
export const findSound = (id: string) => sounds.value.find((sound) => sound.id === id);
export const activePreset = computed(() => presets.value.find((preset) => sameMix(preset.layers, layers.value)));

effect(() => save({
  layers: layers.value, volumes: volumes.value, master: master.value, presets: presets.value, custom: custom.value,
  theme: theme.value, output: outputMode.value, sleepMinutes: sleepMinutes.value, fadeMinutes: fadeMinutes.value,
}));

export function sameMix(a: Layers, b: Layers): boolean {
  const ids = Object.keys(a);
  return ids.length === Object.keys(b).length && ids.every((id) => id in b && Math.abs(a[id]! - b[id]!) < 0.005);
}

export function notify(message: string): void {
  notice.value = message;
}

function setLoading(id: string, on: boolean): void {
  const next = new Set(loading.value);
  if (on) next.add(id);
  else next.delete(id);
  loading.value = next;
}

const engine = new Engine(outputMode.value, {
  needsTap: (needed) => (needsTap.value = needed),
  external: (on) => (on ? void play() : pause({ keepTimer: true })),
  sleepEnded: () => pause(),
  layerReady: (id) => setLoading(id, false),
  layerFailed: (id, message) => {
    setLoading(id, false);
    const { [id]: _failed, ...rest } = layers.value;
    setLayers(rest);
    notify(strings.loadFailed(findSound(id)?.name ?? id, message));
  },
});
engine.setMaster(master.value);

function setLayers(next: Layers): void {
  for (const id of Object.keys(next)) if (!(id in layers.value)) setLoading(id, true);
  for (const id of loading.value) if (!(id in next)) setLoading(id, false);
  layers.value = next;
  volumes.value = { ...volumes.value, ...next };
  // Paused mixes load on play, which keeps the first screen quick.
  if (playing.value) engine.setLayers(next);
  if (Object.keys(next).length === 0) pause();
}

/** Resolves to false when iOS wants a tap in the app first. */
export async function play(): Promise<boolean> {
  if (Object.keys(layers.value).length === 0) return false;
  if (sleep.value && sleep.value.endsAt <= Date.now()) setSleep(null);
  playing.value = true;
  const running = engine.play();
  engine.setLayers(layers.value);
  return running;
}

export function pause({ keepTimer = false } = {}): void {
  playing.value = false;
  needsTap.value = false;
  engine.pause();
  if (!keepTimer) setSleep(null);
}

export function toggleSound(id: string): void {
  if (id in layers.value && playing.value) {
    const { [id]: _removed, ...rest } = layers.value;
    setLayers(rest);
    return;
  }
  if (!(id in layers.value)) {
    if (Object.keys(layers.value).length >= LIMITS.layers) return notify(strings.tooManyLayers(LIMITS.layers));
    setLayers({ ...layers.value, [id]: volumes.value[id] ?? DEFAULT_VOLUME });
  }
  if (!playing.value) void play();
}

export function playMix(mix: Layers, replace = true): Promise<boolean> {
  const next = replace ? cleanLayers(mix) : { ...layers.value, ...cleanLayers(mix) };
  if (Object.keys(next).length > LIMITS.layers) throw new Error(strings.tooManyLayers(LIMITS.layers));
  setLayers(next);
  return play();
}

export function removeSounds(ids: string[]): void {
  setLayers(Object.fromEntries(Object.entries(layers.value).filter(([id]) => !ids.includes(id))));
}

export function setVolume(id: string, volume: number): void {
  if (id in layers.value) setLayers({ ...layers.value, [id]: clampVolume(volume) });
}

export function setMaster(volume: number): void {
  master.value = clampVolume(volume);
  engine.setMaster(master.value);
}

export function setSleep(timer: SleepTimer | null): void {
  if (!timer && !sleep.value) return;
  sleep.value = timer;
  engine.setSleep(timer);
}

export function startSleep(minutes: number, fade: number): void {
  const total = Math.min(minutes, LIMITS.sleepMinutes) * 60_000;
  setSleep({ endsAt: Date.now() + total, fadeMs: Math.min(fade * 60_000, total) });
}

export function setOutputMode(mode: OutputMode): void {
  outputMode.value = mode;
  engine.setMode(mode);
}

export function savePreset(name: string, mix: Layers = layers.value): Preset {
  const clean = name.trim().slice(0, LIMITS.presetName);
  if (!clean) throw new Error('A preset needs a name');
  if (Object.keys(mix).length === 0) throw new Error('There are no sounds to save');
  const same = presets.value.find((preset) => preset.name.toLowerCase() === clean.toLowerCase());
  const preset: Preset = { id: same?.id ?? crypto.randomUUID(), name: clean, layers: cleanLayers(mix) };
  presets.value = same ? presets.value.map((item) => (item.id === same.id ? preset : item)) : [...presets.value, preset];
  return preset;
}

export function renamePreset(id: string, name: string): void {
  const clean = name.trim().slice(0, LIMITS.presetName);
  if (clean) presets.value = presets.value.map((preset) => (preset.id === id ? { ...preset, name: clean } : preset));
}

export function deletePreset(id: string): void {
  presets.value = presets.value.filter((preset) => preset.id !== id);
}

export function findPreset(key: string): Preset | undefined {
  return presets.value.find((preset) => preset.id === key || preset.name.toLowerCase() === key.trim().toLowerCase());
}
