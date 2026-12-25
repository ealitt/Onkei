// Lets agents control this player through the local server (see server/).
// The app works the same without it: presets and audio live on this device.
import { effect, signal } from '@preact/signals';
import type { Command, CommandEnvelope, CommandResult, PlayerState } from '../shared/protocol.ts';
import { cached } from './library.ts';
import * as player from './player.ts';

export const connected = signal(false);

const deviceId = (() => {
  const known = localStorage.getItem('onkei-device');
  if (known) return known;
  const id = crypto.randomUUID();
  localStorage.setItem('onkei-device', id);
  return id;
})();

const label = /iPhone|iPad/.exec(navigator.userAgent)?.[0] ?? (/Mac/.test(navigator.userAgent) ? 'Mac browser' : 'Browser');

function snapshot(): PlayerState {
  return {
    playing: player.playing.value,
    needsTap: player.needsTap.value,
    master: player.master.value,
    layers: player.layers.value,
    sleep: player.sleep.value,
    presets: player.presets.value,
    customSounds: player.custom.value.map(({ id, name }) => ({ id, name })),
    offlineSounds: [...cached.value],
  };
}

function requirePreset(key: string) {
  const preset = player.findPreset(key);
  if (!preset) throw new Error(`No preset called "${key}"`);
  return preset;
}

function requireSounds(ids: string[]): void {
  const unknown = ids.filter((id) => !player.findSound(id));
  if (unknown.length > 0) throw new Error(`Unknown sound: ${unknown.join(', ')}`);
}

export async function runCommand(command: Command): Promise<void> {
  switch (command.name) {
    case 'playMix':
      requireSounds(Object.keys(command.args.layers));
      await player.playMix(command.args.layers, command.args.replace);
      break;
    case 'setVolume':
      if (command.args.sound === undefined) player.setMaster(command.args.volume);
      else if (command.args.sound in player.layers.value) player.setVolume(command.args.sound, command.args.volume);
      else throw new Error(`"${command.args.sound}" is not in the current mix`);
      break;
    case 'removeSounds':
      player.removeSounds(command.args.sounds);
      break;
    case 'setPlaying':
      if (!command.args.playing) player.pause();
      else if (Object.keys(player.layers.value).length === 0) throw new Error('The mix is empty, so there is nothing to play');
      else await player.play();
      break;
    case 'setSleepTimer':
      if (command.args.minutes === 0) player.setSleep(null);
      else if (!player.playing.value) throw new Error('Nothing is playing, so there is nothing to stop');
      else player.startSleep(command.args.minutes, command.args.fadeMinutes);
      break;
    case 'savePreset':
      if (command.args.layers) requireSounds(Object.keys(command.args.layers));
      player.savePreset(command.args.name, command.args.layers);
      break;
    case 'playPreset':
      await player.playMix(requirePreset(command.args.preset).layers);
      break;
    case 'deletePreset':
      player.deletePreset(requirePreset(command.args.preset).id);
      break;
  }
}

const post = (path: string, body: unknown) =>
  fetch(path, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });

async function handle(event: MessageEvent<string>): Promise<void> {
  const command = JSON.parse(event.data) as CommandEnvelope;
  let error: string | undefined;
  try {
    await runCommand(command);
  } catch (reason) {
    error = reason instanceof Error ? reason.message : 'The command failed';
  }
  const result: CommandResult = { id: command.id, ok: !error, ...(error ? { error } : {}), state: snapshot() };
  await post('api/player/result', { player: deviceId, result });
}

export async function startRemote(): Promise<void> {
  // The app may be on a plain web host, or the Mac may be asleep.
  const health = await fetch('api/health').then((response) => response.json()).catch(() => null) as { app?: string } | null;
  if (health?.app !== 'onkei') {
    window.addEventListener('online', () => void startRemote(), { once: true });
    return;
  }
  const events = new EventSource(`api/player/events?player=${deviceId}&label=${encodeURIComponent(label)}`);
  let timer = 0;
  const report = () => {
    clearTimeout(timer);
    timer = window.setTimeout(() => {
      if (connected.value) void post('api/player/state', { player: deviceId, state: snapshot() }).catch(() => undefined);
    }, 200);
  };
  events.onopen = () => (connected.value = true);
  events.onerror = () => (connected.value = false);
  events.addEventListener('command', (event) => void handle(event as MessageEvent<string>).catch(() => undefined));
  effect(() => {
    snapshot();
    if (connected.value) report();
  });
}
