import { readFileSync } from 'node:fs';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import type { CallToolResult } from '@modelcontextprotocol/sdk/types.js';
import { z } from 'zod';
import { CATALOG } from '../src/shared/catalog.ts';
import { LIMITS, type Command, type Layers, type PlayerInfo, type PlayerState } from '../src/shared/protocol.ts';
import type { PlayerGateway } from './hub.ts';

const GUIDE = readFileSync(new URL('../docs/agent-guide.md', import.meta.url), 'utf8');

const INSTRUCTIONS = `Onkei plays looping background sounds on the owner's phone or browser. These tools control the player that is open there; sound never comes from this computer.
Start with list_sounds for ids and get_player for what is playing and which presets exist. Use play_mix for a new combination and play_preset for a saved one.
Volumes run from 0 to 1; 0.2 to 0.7 suits most layers. If a result says needs_tap, iOS is holding the sound back until the owner taps play in the app, so tell them that.
Only save or delete presets when the owner asks. Read onkei://guide for mixing advice and troubleshooting.`;

const volume = z.number().min(0).max(1);
const layer = z.object({ sound: z.string().describe('Sound id from list_sounds'), volume: volume.default(0.5) });
const layerList = z.array(layer).min(1).max(LIMITS.layers);
const player = z.string().optional().describe('Player id from get_player. Leave out to use the one that is playing, or the latest one.');

const toLayers = (list: z.infer<typeof layerList>): Layers => Object.fromEntries(list.map((item) => [item.sound, item.volume]));

function describe(state: PlayerState) {
  return {
    playing: state.playing,
    needs_tap: state.needsTap,
    overall_volume: state.master,
    mix: Object.entries(state.layers).map(([sound, level]) => ({ sound, volume: level })),
    sleep_timer: state.sleep && {
      silent_at: new Date(state.sleep.endsAt).toISOString(),
      minutes_left: Math.max(0, Math.round((state.sleep.endsAt - Date.now()) / 60_000)),
      fade_minutes: state.sleep.fadeMs / 60_000,
    },
  };
}

function describePlayer(info: PlayerInfo) {
  return {
    player: info.player,
    device: info.label,
    connected: info.connected,
    last_seen: new Date(info.lastSeen).toISOString(),
    ...describe(info.state),
    presets: info.state.presets.map((preset) => ({
      name: preset.name,
      mix: Object.entries(preset.layers).map(([sound, level]) => ({ sound, volume: level })),
    })),
    own_sounds: info.state.customSounds,
    offline_sounds: info.state.offlineSounds,
  };
}

const reply = (value: unknown): CallToolResult => ({ content: [{ type: 'text', text: JSON.stringify(value, null, 2) }] });
const failure = (error: unknown): CallToolResult => ({
  isError: true,
  content: [{ type: 'text', text: error instanceof Error ? error.message : 'Something went wrong' }],
});

export function createMcpServer(gateway: PlayerGateway): McpServer {
  const server = new McpServer({ name: 'onkei', version: '2.0.0' }, { instructions: INSTRUCTIONS });

  const run = async (command: Command, target?: string): Promise<CallToolResult> => {
    try {
      const { result } = await gateway.send(command, target);
      if (!result.ok) return failure(new Error(result.error));
      const hint = result.state.needsTap ? { next_step: 'Ask the owner to tap play in Onkei. iOS requires it before sound can start.' } : {};
      return reply({ ...describe(result.state), ...hint });
    } catch (error) {
      return failure(error);
    }
  };

  server.registerResource('guide', 'onkei://guide',
    { title: 'Onkei agent guide', description: 'Mixing advice, tool choice and troubleshooting', mimeType: 'text/markdown' },
    async (uri) => ({ contents: [{ uri: uri.href, mimeType: 'text/markdown', text: GUIDE }] }));

  server.registerTool('list_sounds', {
    title: 'List sounds',
    description: 'Lists every built-in sound with its id, group, description and tags. Works with no player connected. The owner\'s own files are under own_sounds in get_player.',
    annotations: { readOnlyHint: true, openWorldHint: false },
  }, async () => reply(CATALOG.map(({ id, name, group, description, tags }) => ({ id, name, group, description, tags }))));

  server.registerTool('get_player', {
    title: 'Get player status',
    description: 'Shows each known player: what is playing, volumes, the sleep timer, saved presets, and which sounds work offline. Call it before changing something that already plays.',
    annotations: { readOnlyHint: true, openWorldHint: false },
  }, async () => {
    try {
      const players = await gateway.players();
      if (players.length === 0) return reply({ players: [], next_step: 'Ask the owner to open Onkei on their phone.' });
      return reply({ players: players.map(describePlayer) });
    } catch (error) {
      return failure(error);
    }
  });

  server.registerTool('play_mix', {
    title: 'Play a mix',
    description: `Plays 1 to ${LIMITS.layers} sounds together. Replaces the current mix, unless add is true, which keeps it and adds or adjusts these layers.`,
    inputSchema: { layers: layerList, add: z.boolean().default(false), player },
    annotations: { idempotentHint: true, openWorldHint: false },
  }, ({ layers, add, player: target }) => run({ name: 'playMix', args: { layers: toLayers(layers), replace: !add } }, target));

  server.registerTool('set_volume', {
    title: 'Set volume',
    description: 'Sets the volume of one sound in the current mix, or the overall volume when sound is left out. This does not change the phone\'s own volume.',
    inputSchema: { volume, sound: z.string().optional().describe('Sound id. Leave out for the overall volume.'), player },
    annotations: { idempotentHint: true, openWorldHint: false },
  }, ({ volume: level, sound, player: target }) => run({ name: 'setVolume', args: { sound, volume: level } }, target));

  server.registerTool('remove_sounds', {
    title: 'Remove sounds from the mix',
    description: 'Takes sounds out of the current mix and leaves the rest playing.',
    inputSchema: { sounds: z.array(z.string()).min(1), player },
    annotations: { idempotentHint: true, openWorldHint: false },
  }, ({ sounds, player: target }) => run({ name: 'removeSounds', args: { sounds } }, target));

  server.registerTool('set_playing', {
    title: 'Pause or resume',
    description: 'Pauses the sound, or resumes the same mix. Pausing also cancels the sleep timer. To stop gently, use set_sleep_timer instead.',
    inputSchema: { playing: z.boolean(), player },
    annotations: { idempotentHint: true, openWorldHint: false },
  }, ({ playing, player: target }) => run({ name: 'setPlaying', args: { playing } }, target));

  server.registerTool('set_sleep_timer', {
    title: 'Set the sleep timer',
    description: 'Fades the sound to silence. It is fully silent after minutes, and the fade takes up the last fade_minutes of that. Replaces any running timer. Use minutes 0 to cancel.',
    inputSchema: {
      minutes: z.number().min(0).max(LIMITS.sleepMinutes),
      fade_minutes: z.number().min(0).max(LIMITS.fadeMinutes).default(5),
      player,
    },
    annotations: { idempotentHint: true, openWorldHint: false },
  }, ({ minutes, fade_minutes, player: target }) => run({ name: 'setSleepTimer', args: { minutes, fadeMinutes: fade_minutes } }, target));

  server.registerTool('play_preset', {
    title: 'Play a preset',
    description: 'Plays a saved preset by name. The names are in get_player.',
    inputSchema: { name: z.string(), player },
    annotations: { idempotentHint: true, openWorldHint: false },
  }, ({ name, player: target }) => run({ name: 'playPreset', args: { preset: name } }, target));

  server.registerTool('save_preset', {
    title: 'Save a preset',
    description: 'Saves the current mix, or the given layers, under a name on the player. A preset that has the same name is overwritten, so check get_player first.',
    inputSchema: { name: z.string().trim().min(1).max(LIMITS.presetName), layers: layerList.optional(), player },
    annotations: { destructiveHint: true, idempotentHint: true, openWorldHint: false },
  }, ({ name, layers, player: target }) => run({ name: 'savePreset', args: { name, layers: layers && toLayers(layers) } }, target));

  server.registerTool('delete_preset', {
    title: 'Delete a preset',
    description: 'Deletes a saved preset by name. It cannot be undone, so only do this when the owner asks.',
    inputSchema: { name: z.string(), player },
    annotations: { destructiveHint: true, openWorldHint: false },
  }, ({ name, player: target }) => run({ name: 'deletePreset', args: { preset: name } }, target));

  return server;
}
