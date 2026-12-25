import { randomUUID } from 'node:crypto';
import type { Command, CommandResult, PlayerInfo, PlayerState } from '../src/shared/protocol.ts';

/** How agents reach players: directly, or through the HTTP API (stdio mode). */
export interface PlayerGateway {
  players(): Promise<PlayerInfo[]>;
  /** Runs a command on one player, or on the one used last. */
  send(command: Command, player?: string): Promise<{ player: PlayerInfo; result: CommandResult }>;
}

interface Connection {
  info: PlayerInfo;
  push: ((data: string) => void) | null;
}

export class NoPlayerError extends Error {}

const EMPTY: PlayerState = {
  playing: false, needsTap: false, master: 1, layers: {}, sleep: null, presets: [], customSounds: [], offlineSounds: [],
};

/** Relays commands to the phones and browsers that have Onkei open. */
export class Hub implements PlayerGateway {
  private readonly connections = new Map<string, Connection>();
  private readonly waiting = new Map<string, { player: string; done: (result: CommandResult) => void }>();
  private readonly timeoutMs: number;

  constructor(timeoutMs = 8000) {
    this.timeoutMs = timeoutMs;
  }

  /** Registers a player's event stream. Returns the function that ends it. */
  connect(player: string, label: string, push: (data: string) => void): () => void {
    const known = this.connections.get(player);
    const info: PlayerInfo = { player, label, connected: true, lastSeen: Date.now(), state: known?.info.state ?? EMPTY };
    const connection: Connection = { info, push };
    this.connections.set(player, connection);
    return () => {
      connection.info.connected = false;
      connection.push = null;
    };
  }

  report(player: string, state: PlayerState): void {
    const connection = this.connections.get(player);
    if (connection) Object.assign(connection.info, { state, lastSeen: Date.now() });
  }

  finish(player: string, result: CommandResult): void {
    this.report(player, result.state);
    const waiting = this.waiting.get(result.id);
    if (waiting?.player === player) waiting.done(result);
  }

  async players(): Promise<PlayerInfo[]> {
    return [...this.connections.values()].map(({ info }) => info).sort((a, b) => b.lastSeen - a.lastSeen);
  }

  async send(command: Command, player?: string): Promise<{ player: PlayerInfo; result: CommandResult }> {
    const target = await this.pick(player);
    const id = randomUUID();
    const result = await new Promise<CommandResult>((resolve, reject) => {
      const timer = setTimeout(() => {
        this.waiting.delete(id);
        reject(new NoPlayerError('The player did not answer. The phone may have paused the app: ask the owner to open Onkei.'));
      }, this.timeoutMs);
      this.waiting.set(id, {
        player: target.info.player,
        done: (value) => {
          clearTimeout(timer);
          this.waiting.delete(id);
          resolve(value);
        },
      });
      target.push!(JSON.stringify({ ...command, id }));
    });
    return { player: target.info, result };
  }

  private async pick(player?: string): Promise<Connection> {
    const live = (await this.players()).filter((info) => info.connected && (!player || info.player === player));
    // Something already playing is what the owner most likely means.
    const info = live.find((item) => item.state.playing) ?? live[0];
    if (!info) {
      throw new NoPlayerError(player
        ? `Player ${player} is not connected. Call get_player to see which are.`
        : 'No player is connected. Ask the owner to open Onkei on their phone, then try again.');
    }
    return this.connections.get(info.player)!;
  }
}
