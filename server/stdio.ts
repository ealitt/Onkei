// MCP over stdio, for clients that start a command rather than open a URL.
// It passes everything on to the server that "npm start" runs.
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import type { PlayerGateway } from './hub.ts';
import { createMcpServer } from './mcp.ts';

const base = process.env.ONKEI_URL ?? `http://localhost:${process.env.ONKEI_PORT ?? 4173}`;

async function call<T>(path: string, body?: unknown): Promise<T> {
  const init = body === undefined ? {} : { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) };
  const response = await fetch(base + path, init).catch(() => {
    throw new Error(`The Onkei server is not running at ${base}. Start it with "npm start" in the project folder.`);
  });
  const value = await response.json() as T & { error?: string };
  if (!response.ok) throw new Error(value.error ?? 'The Onkei server refused the request');
  return value;
}

const gateway: PlayerGateway = {
  players: () => call('/api/agent/players'),
  send: (command, player) => call('/api/agent/command', { command, player }),
};

await createMcpServer(gateway).connect(new StdioServerTransport());
