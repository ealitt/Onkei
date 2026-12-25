import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { EngineEvents } from '../src/audio/engine.ts';

const engine = vi.hoisted(() => ({
  events: null as unknown as EngineEvents,
  play: vi.fn(async () => true), pause: vi.fn(), setLayers: vi.fn(), setMaster: vi.fn(), setSleep: vi.fn(), setMode: vi.fn(),
}));
vi.mock('../src/audio/engine.ts', () => ({
  Engine: class { constructor(_mode: string, events: EngineEvents) { engine.events = events; return engine as never; } },
}));

const store = new Map<string, string>();
vi.stubGlobal('localStorage', { getItem: (key: string) => store.get(key) ?? null, setItem: (key: string, value: string) => store.set(key, value) });

type Player = typeof import('../src/state/player.ts');
let player: Player;

beforeEach(async () => {
  store.clear();
  vi.clearAllMocks();
  vi.resetModules();
  player = await import('../src/state/player.ts');
});

describe('mixing', () => {
  it('layers sounds, and stops when the last one is tapped off', () => {
    player.toggleSound('rain');
    player.toggleSound('campfire');
    expect(Object.keys(player.layers.value)).toEqual(['rain', 'campfire']);
    expect(player.playing.value).toBe(true);
    player.toggleSound('rain');
    player.toggleSound('campfire');
    expect(player.playing.value).toBe(false);
  });

  it('remembers the volume of a sound that was taken out', () => {
    player.toggleSound('rain');
    player.setVolume('rain', 0.3);
    player.toggleSound('rain');
    player.toggleSound('rain');
    expect(player.layers.value.rain).toBe(0.3);
  });

  it('refuses a ninth layer', () => {
    for (const { id } of player.sounds.value.slice(0, 9)) player.toggleSound(id);
    expect(Object.keys(player.layers.value)).toHaveLength(8);
    expect(player.notice.value).not.toBe('');
  });

  it('keeps the mix after a restart, but paused', async () => {
    void player.playMix({ rain: 0.4, wind: 0.2 });
    vi.resetModules();
    const again = await import('../src/state/player.ts');
    expect(again.layers.value).toEqual({ rain: 0.4, wind: 0.2 });
    expect(again.playing.value).toBe(false);
  });

  it('drops a sound that could not load and says so', () => {
    void player.playMix({ rain: 0.4, wind: 0.2 });
    engine.events.layerFailed('wind', 'Download failed (404)');
    expect(player.layers.value).toEqual({ rain: 0.4 });
    expect(player.notice.value).toContain('Wind in Trees');
  });
});

describe('presets', () => {
  it('saves, overwrites by name, renames and deletes', () => {
    const first = player.savePreset(' Sleep ', { rain: 0.5 });
    const second = player.savePreset('sleep', { brown: 0.6 });
    expect(second.id).toBe(first.id);
    expect(player.presets.value).toHaveLength(1);
    player.renamePreset(first.id, 'Night');
    expect(player.findPreset('NIGHT')?.layers).toEqual({ brown: 0.6 });
    player.deletePreset(first.id);
    expect(player.presets.value).toEqual([]);
  });

  it('knows which preset is playing', () => {
    const preset = player.savePreset('Fire', { campfire: 0.5 });
    void player.playMix(preset.layers);
    expect(player.activePreset.value?.name).toBe('Fire');
    player.setVolume('campfire', 0.9);
    expect(player.activePreset.value).toBeUndefined();
  });
});

describe('sleep timer', () => {
  it('stops the sound and clears itself when it ends', () => {
    void player.playMix({ rain: 0.4 });
    player.startSleep(30, 60);
    expect(player.sleep.value?.fadeMs).toBe(30 * 60_000);
    engine.events.sleepEnded();
    expect(player.playing.value).toBe(false);
    expect(player.sleep.value).toBeNull();
  });

  it('survives a pause by iOS, but not one by the owner', () => {
    void player.playMix({ rain: 0.4 });
    player.startSleep(30, 5);
    engine.events.external(false);
    expect(player.sleep.value).not.toBeNull();
    player.pause();
    expect(player.sleep.value).toBeNull();
  });
});

it('starts clean when the saved data is damaged', async () => {
  const { parseSaved } = await import('../src/state/storage.ts');
  expect(parseSaved('{oops').layers).toEqual({});
  expect(parseSaved('{"layers":{"rain":7,"x":"y"},"theme":"neon"}')).toMatchObject({ layers: { rain: 1 }, theme: 'auto' });
});
