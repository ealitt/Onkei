// Shapes shared by the app, the local server and the MCP tools.

export const LIMITS = {
  /** Each playing layer holds about 27 MB of decoded audio. */
  layers: 8,
  sleepMinutes: 720,
  fadeMinutes: 60,
  presetName: 40,
} as const;

/** Volume (0 to 1) of each sound in a mix, by sound id. */
export type Layers = Record<string, number>;

export interface Preset {
  id: string;
  name: string;
  layers: Layers;
}

export interface SleepTimer {
  /** When the sound is fully silent, in epoch milliseconds. */
  endsAt: number;
  fadeMs: number;
}

/** What a player reports about itself. */
export interface PlayerState {
  playing: boolean;
  /** iOS wants a tap in the app before sound can start. */
  needsTap: boolean;
  master: number;
  layers: Layers;
  sleep: SleepTimer | null;
  presets: Preset[];
  customSounds: { id: string; name: string }[];
  /** Sounds that play without a network connection. */
  offlineSounds: string[];
}

export interface Commands {
  playMix: { layers: Layers; replace: boolean };
  setVolume: { sound?: string | undefined; volume: number };
  removeSounds: { sounds: string[] };
  setPlaying: { playing: boolean };
  setSleepTimer: { minutes: number; fadeMinutes: number };
  savePreset: { name: string; layers?: Layers | undefined };
  playPreset: { preset: string };
  deletePreset: { preset: string };
}

export type CommandName = keyof Commands;
export type Command = { [N in CommandName]: { name: N; args: Commands[N] } }[CommandName];
export type CommandEnvelope = Command & { id: string };

export interface CommandResult {
  id: string;
  ok: boolean;
  error?: string;
  state: PlayerState;
}

export interface PlayerInfo {
  player: string;
  label: string;
  connected: boolean;
  lastSeen: number;
  state: PlayerState;
}
