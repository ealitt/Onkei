import type { Sound } from '../shared/catalog.ts';
import { layers, loading, playing, setVolume, toggleSound, volumes } from '../state/player.ts';
import { iconFor } from './icons.ts';
import { strings } from './strings.ts';

export function Tile({ sound }: { sound: Sound }) {
  const volume = layers.value[sound.id];
  const picked = volume !== undefined;
  const busy = playing.value && loading.value.has(sound.id);
  const Icon = iconFor(sound.id);
  return (
    <div class="tile" data-picked={picked} data-live={picked && playing.value} style={`--hue: ${sound.hue}`}>
      <button type="button" class="tile-main" aria-pressed={picked} onClick={() => toggleSound(sound.id)}>
        <Icon size={26} aria-hidden="true" />
        <span class="tile-name">{sound.name}</span>
        <span class="tile-note">{busy ? strings.loading : sound.description}</span>
      </button>
      <input
        type="range" min="0" max="1" step="0.01" disabled={!picked} aria-label={strings.volumeOf(sound.name)}
        value={volume ?? volumes.value[sound.id] ?? 0.7}
        onInput={(event) => setVolume(sound.id, event.currentTarget.valueAsNumber)}
      />
    </div>
  );
}
