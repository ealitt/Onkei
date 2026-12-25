import { effect } from '@preact/signals';
import { strings } from '../ui/strings.ts';
import { activePreset, findSound, layers, pause, play, playing } from './player.ts';

/** Title and buttons on the lock screen, Control Center and headphones. */
export function startMediaSession(): void {
  const session = navigator.mediaSession;
  if (!session) return;
  session.setActionHandler('play', () => void play());
  session.setActionHandler('pause', () => pause({ keepTimer: true }));
  session.setActionHandler('stop', () => pause());
  effect(() => {
    const names = Object.keys(layers.value).map((id) => findSound(id)?.name ?? id);
    session.metadata = new MediaMetadata({
      title: activePreset.value?.name ?? (names.join(' + ') || strings.appName),
      artist: activePreset.value ? names.join(' + ') : strings.appName,
      artwork: [{ src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' }],
    });
    session.playbackState = playing.value ? 'playing' : 'paused';
  });
}
