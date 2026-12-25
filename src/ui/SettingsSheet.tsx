import { Trash2 } from 'lucide-preact';
import { RECORDED } from '../shared/catalog.ts';
import { addCustom, cached, downloadAll, downloading, removeAll, removeCustom } from '../state/library.ts';
import { custom, outputMode, setOutputMode, theme } from '../state/player.ts';
import { connected } from '../state/remote.ts';
import { THEMES } from '../state/storage.ts';
import { Sheet } from './Sheet.tsx';
import { strings } from './strings.ts';

function Offline() {
  const saved = RECORDED.filter((sound) => cached.value.has(sound.id));
  const megabytes = (saved.reduce((sum, sound) => sum + sound.bytes, 0) / 1e6).toFixed(1);
  return (
    <section>
      <h3>{strings.offline}</h3>
      <p>{strings.offlineCount(saved.length, RECORDED.length, megabytes)}</p>
      <p class="hint">{strings.offlineHint}</p>
      <div class="actions">
        <button type="button" disabled={downloading.value || saved.length === RECORDED.length} onClick={() => void downloadAll()}>
          {downloading.value ? strings.loading : strings.downloadAll}
        </button>
        <button type="button" disabled={saved.length === 0} onClick={() => void removeAll()}>{strings.removeAll}</button>
      </div>
    </section>
  );
}

function OwnSounds() {
  const pick = (event: Event) => {
    const input = event.currentTarget as HTMLInputElement;
    const file = input.files?.[0];
    input.value = '';
    if (file) void addCustom(file);
  };
  return (
    <section>
      <h3>{strings.ownSounds}</h3>
      <p class="hint">{strings.ownHint}</p>
      <ul class="list">
        {custom.value.map((sound) => (
          <li key={sound.id} class="row">
            <span class="row-main">{sound.name}</span>
            <button type="button" class="icon" aria-label={`${strings.delete} ${sound.name}`}
              onClick={() => confirm(strings.deleteSound(sound.name)) && void removeCustom(sound.id)}><Trash2 size={18} aria-hidden="true" /></button>
          </li>
        ))}
      </ul>
      <label class="button">{strings.addSound}<input type="file" accept="audio/*" class="visually-hidden" onChange={pick} /></label>
    </section>
  );
}

export function SettingsSheet({ onClose }: { onClose: () => void }) {
  return (
    <Sheet title={strings.settings} onClose={onClose}>
      <section>
        <h3>{strings.theme}</h3>
        <div class="chips">
          {THEMES.map((name) => (
            <label key={name} class="chip">
              <input type="radio" name="theme" checked={theme.value === name} onChange={() => (theme.value = name)} />
              <span>{name[0]!.toUpperCase() + name.slice(1)}</span>
            </label>
          ))}
        </div>
      </section>
      <Offline />
      <OwnSounds />
      <section>
        <h3>{strings.output}</h3>
        <p class="hint">{strings.outputHint}</p>
        <div class="chips">
          {(['direct', 'stream'] as const).map((mode) => (
            <label key={mode} class="chip">
              <input type="radio" name="output" checked={outputMode.value === mode} onChange={() => setOutputMode(mode)} />
              <span>{mode === 'direct' ? strings.outputDirect : strings.outputStream}</span>
            </label>
          ))}
        </div>
        <p><a href="/lock-test.html">{strings.lockTest}</a></p>
      </section>
      <section>
        <h3>{strings.remote}</h3>
        <p class="hint">{connected.value ? strings.remoteOn : strings.remoteOff}</p>
      </section>
      <section>
        <h3>{strings.credits}</h3>
        <ul class="credits">
          {RECORDED.map((sound) => (
            <li key={sound.id}>{sound.name}: <a href={sound.page} target="_blank" rel="noreferrer">{sound.title}</a> by {sound.author} ({sound.license})</li>
          ))}
        </ul>
      </section>
    </Sheet>
  );
}
