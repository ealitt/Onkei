import { signal } from '@preact/signals';
import { decodeCustom, download, isCached, pruneCache, removeDownload } from '../audio/library.ts';
import { deleteFile, saveFile } from '../audio/files.ts';
import { RECORDED } from '../shared/catalog.ts';
import { strings } from '../ui/strings.ts';
import { custom, deletePreset, loading, notify, presets, removeSounds } from './player.ts';

export const cached = signal<ReadonlySet<string>>(new Set());
export const downloading = signal(false);

export async function refreshCached(): Promise<void> {
  const checks = await Promise.all(RECORDED.map(async (sound) => ((await isCached(sound)) ? sound.id : null)));
  cached.value = new Set(checks.filter((id) => id !== null));
}

export async function startLibrary(): Promise<void> {
  await pruneCache();
  await refreshCached();
  // A sound that finished loading may have just been saved.
  loading.subscribe(() => void refreshCached());
  // Asks the browser not to clear the audio when the phone runs low on space.
  await navigator.storage?.persist?.();
}

export async function downloadAll(): Promise<void> {
  downloading.value = true;
  const results = await Promise.allSettled(RECORDED.map((sound) => download(sound).then(refreshCached)));
  downloading.value = false;
  if (results.some((result) => result.status === 'rejected')) notify(strings.downloadFailed);
}

export async function removeAll(): Promise<void> {
  await Promise.all(RECORDED.map(removeDownload));
  await refreshCached();
}

export async function addCustom(file: File): Promise<void> {
  const name = file.name.replace(/\.[^.]+$/, '').slice(0, 40) || 'My sound';
  try {
    await decodeCustom(await file.arrayBuffer(), new OfflineAudioContext(2, 1, 44100));
    const id = `custom-${crypto.randomUUID().slice(0, 8)}`;
    await saveFile(id, file);
    custom.value = [...custom.value, { id, name, kind: 'custom', group: 'Yours', description: 'Your own file', tags: ['custom'], hue: 265 }];
  } catch (error) {
    // Browsers throw a DOMException without a useful message for bad audio.
    notify(strings.loadFailed(name, error instanceof DOMException ? 'This file could not be read as audio' : (error as Error).message));
  }
}

/** Removes the file, and takes the sound out of the mix and every preset. */
export async function removeCustom(id: string): Promise<void> {
  removeSounds([id]);
  presets.value = presets.value.map((preset) => {
    const { [id]: _gone, ...layers } = preset.layers;
    return { ...preset, layers };
  });
  for (const preset of presets.value) if (Object.keys(preset.layers).length === 0) deletePreset(preset.id);
  custom.value = custom.value.filter((sound) => sound.id !== id);
  await deleteFile(id);
}
