import { useEffect, useState } from 'preact/hooks';
import { Bookmark, Moon, Pause, Play, Settings } from 'lucide-preact';
import {
  activePreset, layers, master, needsTap, notice, pause, play, playing, setMaster, sleep, sounds, theme,
} from '../state/player.ts';
import { PresetsSheet } from './PresetsSheet.tsx';
import { SettingsSheet } from './SettingsSheet.tsx';
import { clock, SleepSheet } from './SleepSheet.tsx';
import { strings } from './strings.ts';
import { Tile } from './Tile.tsx';

type Panel = 'presets' | 'sleep' | 'settings' | null;

function Notice() {
  useEffect(() => {
    if (!notice.value) return;
    const timer = setTimeout(() => (notice.value = ''), 4000);
    return () => clearTimeout(timer);
  }, [notice.value]);
  return <p class="notice" role="status" data-shown={!!notice.value}>{notice.value}</p>;
}

function Groups() {
  const groups = [...new Set(sounds.value.map((sound) => sound.group))];
  return groups.map((group) => (
    <section key={group}>
      <h2>{group}</h2>
      <div class="grid">{sounds.value.filter((sound) => sound.group === group).map((sound) => <Tile key={sound.id} sound={sound} />)}</div>
    </section>
  ));
}

export function App() {
  const [panel, setPanel] = useState<Panel>(null);
  useEffect(() => void (document.documentElement.dataset.theme = theme.value), [theme.value]);
  const close = () => setPanel(null);
  const count = Object.keys(layers.value).length;
  const status = needsTap.value ? strings.tapToStart
    : count === 0 ? strings.nothingPicked
    : activePreset.value?.name ?? strings.soundCount(count);
  const toggle = () => (playing.value && !needsTap.value ? pause() : void play());
  const PlayIcon = playing.value && !needsTap.value ? Pause : Play;
  return (
    <>
      <header class="top">
        <h1>{strings.appName} <span lang="ja">{strings.appNameJa}</span></h1>
        <button type="button" class="icon" aria-label={strings.settings} onClick={() => setPanel('settings')}><Settings aria-hidden="true" /></button>
      </header>
      <main><Groups /></main>
      <Notice />
      <footer class="bar">
        <label class="master">
          <span>{status}</span>
          <input type="range" min="0" max="1" step="0.01" aria-label={strings.masterVolume} value={master.value}
            onInput={(event) => setMaster(event.currentTarget.valueAsNumber)} />
        </label>
        <div class="bar-buttons">
          <button type="button" class="icon label" onClick={() => setPanel('presets')}><Bookmark aria-hidden="true" /><span>{strings.presets}</span></button>
          <button type="button" class="play" disabled={count === 0} aria-label={PlayIcon === Pause ? strings.pause : strings.play} onClick={toggle}>
            <PlayIcon size={30} fill="currentColor" aria-hidden="true" />
          </button>
          <button type="button" class="icon label" disabled={!playing.value} data-active={!!sleep.value} onClick={() => setPanel('sleep')}>
            <Moon aria-hidden="true" /><span>{sleep.value ? clock(sleep.value.endsAt) : strings.sleepTimer}</span>
          </button>
        </div>
      </footer>
      {panel === 'presets' && <PresetsSheet onClose={close} />}
      {panel === 'sleep' && <SleepSheet onClose={close} />}
      {panel === 'settings' && <SettingsSheet onClose={close} />}
    </>
  );
}
