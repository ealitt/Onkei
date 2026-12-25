import { CATALOG, RECORDED, soundUrl, type RecordedSound } from '../shared/catalog.ts';
import { noiseLoop } from './noise.ts';
import { readFile } from './files.ts';

const CACHE = 'onkei-audio-v1';
const NOISE_SECONDS = 30;
const CUSTOM_MAX_SECONDS = 300;

export interface LoopBuffer {
  buffer: AudioBuffer;
  loopStart: number;
  loopEnd: number;
}

const byId = new Map(CATALOG.map((sound) => [sound.id, sound]));

export async function isCached(sound: RecordedSound): Promise<boolean> {
  return !!(await (await caches.open(CACHE)).match(soundUrl(sound)));
}

/** Saves a sound for offline use and returns its bytes. */
export async function download(sound: RecordedSound): Promise<ArrayBuffer> {
  const cache = await caches.open(CACHE);
  const hit = await cache.match(soundUrl(sound));
  if (hit) return hit.arrayBuffer();
  const response = await fetch(soundUrl(sound));
  if (!response.ok) throw new Error(`Download failed (${response.status})`);
  const bytes = await response.arrayBuffer();
  // A Wi-Fi sign-in page also answers 200, so check the size before keeping it.
  if (bytes.byteLength !== sound.bytes) throw new Error('Download was incomplete');
  await cache.put(soundUrl(sound), new Response(bytes.slice(0), { headers: { 'Content-Type': 'audio/mp4' } }));
  return bytes;
}

export async function removeDownload(sound: RecordedSound): Promise<void> {
  await (await caches.open(CACHE)).delete(soundUrl(sound));
}

/** Drops cached files that a newer version of the app replaced. */
export async function pruneCache(): Promise<void> {
  const cache = await caches.open(CACHE);
  const wanted = new Set(RECORDED.map((sound) => new URL(soundUrl(sound), location.href).href));
  for (const request of await cache.keys()) if (!wanted.has(request.url)) await cache.delete(request);
}

export async function loadLoop(id: string, context: BaseAudioContext): Promise<LoopBuffer> {
  const sound = byId.get(id);
  if (sound?.kind === 'noise') {
    const rate = 44100;
    const buffer = context.createBuffer(2, NOISE_SECONDS * rate, rate);
    for (const channel of [0, 1]) buffer.copyToChannel(noiseLoop(sound.noise, NOISE_SECONDS, rate), channel);
    return { buffer, loopStart: 0, loopEnd: NOISE_SECONDS };
  }
  if (sound) {
    const buffer = await context.decodeAudioData(await download(sound));
    return { buffer, loopStart: sound.loopStart, loopEnd: sound.loopEnd };
  }
  const file = await readFile(id);
  if (!file) throw new Error('Sound not found');
  return decodeCustom(await file.arrayBuffer(), context);
}

/** Throws a message fit for the owner when a file cannot be used. */
export async function decodeCustom(bytes: ArrayBuffer, context: BaseAudioContext): Promise<LoopBuffer> {
  const buffer = await context.decodeAudioData(bytes);
  if (buffer.duration > CUSTOM_MAX_SECONDS) throw new Error('Pick a file of 5 minutes or less');
  return { buffer, loopStart: 0, loopEnd: buffer.duration };
}
