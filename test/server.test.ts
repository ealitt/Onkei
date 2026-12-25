import { mkdtemp, readFile, stat, writeFile } from 'node:fs/promises';
import { request, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../server/app.ts';
import { Hub } from '../server/hub.ts';
import { CATALOG, RECORDED } from '../src/shared/catalog.ts';
import type { CommandEnvelope, PlayerState } from '../src/shared/protocol.ts';

const state: PlayerState = {
  playing: true, needsTap: false, master: 1, layers: { rain: 0.5 }, sleep: null,
  presets: [{ id: '1', name: 'Night', layers: { brown: 0.5 } }], customSounds: [], offlineSounds: ['rain'],
};

let server: Server, base: string, port: number, dataDir: string;

beforeAll(async () => {
  const distDir = await mkdtemp(join(tmpdir(), 'onkei-dist-'));
  dataDir = join(distDir, 'data');
  await writeFile(join(distDir, 'index.html'), '<h1>Onkei</h1>');
  await writeFile(join(distDir, 'a.m4a'), '0123456789');
  server = createApp({ distDir, dataDir, hub: new Hub(300) });
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  port = (server.address() as AddressInfo).port;
  base = `http://127.0.0.1:${port}`;
});
afterAll(() => { server.closeAllConnections(); server.close(); });

const post = (path: string, body: unknown) =>
  fetch(base + path, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });

/** A stand-in for the phone: answers commands, or ignores them. */
async function fakePhone(answer: boolean) {
  const abort = new AbortController();
  const seen: CommandEnvelope[] = [];
  const response = await fetch(`${base}/api/player/events?player=phone&label=iPhone`, { signal: abort.signal });
  await post('/api/player/state', { player: 'phone', state });
  void (async () => {
    const reader = response.body!.pipeThrough(new TextDecoderStream()).getReader();
    for (;;) {
      const { value, done } = await reader.read();
      if (done) return;
      const data = /^data: (.*)$/m.exec(value)?.[1];
      if (!data) continue;
      const command = JSON.parse(data) as CommandEnvelope;
      seen.push(command);
      if (answer) await post('/api/player/result', { player: 'phone', result: { id: command.id, ok: true, state } });
    }
  })().catch(() => undefined);
  return { seen, close: () => abort.abort() };
}

async function client(kind: 'http' | 'stdio') {
  const mcp = new Client({ name: 'test', version: '1' });
  await mcp.connect(kind === 'http'
    ? new StreamableHTTPClientTransport(new URL(`${base}/mcp`))
    : new StdioClientTransport({ command: process.execPath, args: ['server/stdio.ts'], env: { ...process.env as Record<string, string>, ONKEI_URL: base } }));
  const call = async (name: string, args: Record<string, unknown> = {}) => {
    const result = await mcp.callTool({ name, arguments: args });
    return { error: !!result.isError, text: (result.content as { text: string }[])[0]!.text };
  };
  return { mcp, call };
}

describe('files', () => {
  it('serves the app and byte ranges', async () => {
    expect(await (await fetch(base)).text()).toContain('Onkei');
    const part = await fetch(`${base}/a.m4a`, { headers: { Range: 'bytes=2-4' } });
    expect([part.status, part.headers.get('content-range'), await part.text()]).toEqual([206, 'bytes 2-4/10', '234']);
    expect((await fetch(`${base}/a.m4a`, { headers: { Range: 'bytes=50-' } })).status).toBe(416);
  });

  it('does not leave its folder', async () => {
    expect((await fetch(`${base}/..%2f..%2fetc%2fpasswd`)).status).toBe(404);
    expect((await fetch(`${base}/%zz`)).status).toBe(404);
  });
});

describe('callers', () => {
  const status = (headers: Record<string, string>) => new Promise<number>((resolve, reject) => {
    request({ port, host: '127.0.0.1', path: '/api/health', headers }, (response) => resolve(response.resume().statusCode!)).on('error', reject).end();
  });
  it('turns away other sites and unknown host names', async () => {
    expect(await status({ Host: 'evil.example' })).toBe(403);
    expect(await status({ Host: `localhost:${port}`, Origin: 'https://evil.example' })).toBe(403);
    expect(await status({ Host: 'mac.tail1234.ts.net', Origin: 'https://mac.tail1234.ts.net' })).toBe(200);
  });
  it('accepts only JSON', async () => {
    expect((await fetch(`${base}/api/player/state`, { method: 'POST', body: '{}' })).status).toBe(415);
  });
});

describe.each(['http', 'stdio'] as const)('MCP over %s', (kind) => {
  it('explains itself, and says when no player is open', async () => {
    const { mcp, call } = await client(kind);
    expect(mcp.getInstructions()).toContain('list_sounds');
    const guide = await mcp.readResource({ uri: 'onkei://guide' });
    expect((guide.contents[0] as { text: string }).text).toContain('Sleep timer');
    expect(JSON.parse((await call('list_sounds')).text)).toHaveLength(CATALOG.length);
    expect(await call('set_playing', { playing: false })).toMatchObject({ error: true, text: expect.stringContaining('open Onkei') });
    await mcp.close();
  });

  it('controls a connected phone', async () => {
    const phone = await fakePhone(true);
    const { mcp, call } = await client(kind);
    expect((await call('get_player')).text).toContain('Night');
    expect((await call('play_mix', { layers: [{ sound: 'rain', volume: 0.4 }, { sound: 'wind' }], add: true })).error).toBe(false);
    await call('set_sleep_timer', { minutes: 30 });
    expect(phone.seen).toMatchObject([
      { name: 'playMix', args: { layers: { rain: 0.4, wind: 0.5 }, replace: false } },
      { name: 'setSleepTimer', args: { minutes: 30, fadeMinutes: 5 } },
    ]);
    expect((await call('set_volume', { volume: 3 })).error).toBe(true);
    await mcp.close();
    phone.close();
    await expect.poll(async () => (await (await fetch(`${base}/api/agent/players`)).json())[0].connected).toBe(false);
  });
});

it('reports a phone that does not answer', async () => {
  const phone = await fakePhone(false);
  const { mcp, call } = await client('http');
  expect(await call('set_playing', { playing: true })).toMatchObject({ error: true, text: expect.stringContaining('did not answer') });
  await mcp.close();
  phone.close();
});

it('keeps lock screen test results', async () => {
  await post('/api/lock-test', { method: 'direct', heard: true });
  expect(await readFile(join(dataDir, 'lock-test.jsonl'), 'utf8')).toContain('"heard":true');
});

it('ships every recording with the size the catalog promises', async () => {
  for (const sound of RECORDED) expect((await stat(`public/sounds/${sound.id}.m4a`)).size).toBe(sound.bytes);
});

it('has a service worker that parses', async () => {
  const source = (await readFile('src/sw.js', 'utf8')).replace('__FILES__', '[]');
  expect(() => new Function(source)).not.toThrow();
});
