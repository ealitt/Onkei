import { createServer, type IncomingMessage, type Server, type ServerResponse } from 'node:http';
import { appendFile, mkdir } from 'node:fs/promises';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import type { Command, CommandResult, PlayerState } from '../src/shared/protocol.ts';
import { Hub, NoPlayerError } from './hub.ts';
import { createMcpServer } from './mcp.ts';
import { sendFile } from './files.ts';

export interface AppOptions {
  distDir: string;
  dataDir: string;
  /** Extra host names the app may be opened under. */
  hosts?: string[];
  hub?: Hub;
}

const MAX_BODY = 256 * 1024;
const LOCAL_HOSTS = ['localhost', '127.0.0.1', '[::1]'];

class HttpError extends Error {
  readonly status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

function json(response: ServerResponse, status: number, value: unknown): void {
  response.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }).end(JSON.stringify(value));
}

async function readJson<T>(request: IncomingMessage): Promise<T> {
  if (!request.headers['content-type']?.startsWith('application/json')) throw new HttpError(415, 'Send JSON');
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of request as AsyncIterable<Buffer>) {
    size += chunk.length;
    if (size > MAX_BODY) throw new HttpError(413, 'Too large');
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8')) as T;
  } catch {
    throw new HttpError(400, 'Invalid JSON');
  }
}

/**
 * Keeps other websites out. A page elsewhere can aim requests at localhost, or
 * point its own name at it, so both the Host and the Origin have to be ours.
 */
function checkCaller(request: IncomingMessage, hosts: string[]): void {
  const name = (host: string) => host.replace(/:\d+$/, '').toLowerCase();
  const host = request.headers.host ?? '';
  if (!hosts.includes(name(host)) && !name(host).endsWith('.ts.net')) throw new HttpError(403, 'Unknown host');
  const origin = request.headers.origin;
  if (origin && (!URL.canParse(origin) || new URL(origin).host !== host)) throw new HttpError(403, 'Unknown origin');
}

export function createApp({ distDir, dataDir, hosts = [], hub = new Hub() }: AppOptions): Server {
  const allowed = [...LOCAL_HOSTS, ...hosts.map((host) => host.toLowerCase())];

  function playerEvents(url: URL, request: IncomingMessage, response: ServerResponse): void {
    const player = url.searchParams.get('player');
    if (!player || player.length > 64) throw new HttpError(400, 'Missing player');
    response.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-store', 'X-Accel-Buffering': 'no' });
    response.write('retry: 3000\n\n');
    const disconnect = hub.connect(player, (url.searchParams.get('label') ?? 'Browser').slice(0, 40),
      (data) => response.write(`event: command\ndata: ${data}\n\n`));
    const heartbeat = setInterval(() => response.write(': still here\n\n'), 20_000);
    request.on('close', () => {
      clearInterval(heartbeat);
      disconnect();
    });
  }

  async function mcp(request: IncomingMessage, response: ServerResponse): Promise<void> {
    // Stateless: every request gets its own server, and the hub holds the state.
    if (request.method !== 'POST') return json(response, 405, { error: 'Use POST' });
    const server = createMcpServer(hub);
    const transport = new StreamableHTTPServerTransport({ enableJsonResponse: true });
    response.on('close', () => void server.close());
    // The SDK types its optional callbacks more loosely than exact optionals allow.
    await server.connect(transport as Parameters<typeof server.connect>[0]);
    await transport.handleRequest(request, response);
  }

  async function route(request: IncomingMessage, response: ServerResponse): Promise<void> {
    checkCaller(request, allowed);
    const url = new URL(request.url ?? '/', 'http://localhost');
    switch (`${request.method} ${url.pathname}`) {
      case 'GET /api/health':
        return json(response, 200, { app: 'onkei' });
      case 'GET /api/player/events':
        return playerEvents(url, request, response);
      case 'POST /api/player/state': {
        const { player, state } = await readJson<{ player: string; state: PlayerState }>(request);
        hub.report(player, state);
        return json(response, 200, {});
      }
      case 'POST /api/player/result': {
        const { player, result } = await readJson<{ player: string; result: CommandResult }>(request);
        hub.finish(player, result);
        return json(response, 200, {});
      }
      case 'GET /api/agent/players':
        return json(response, 200, await hub.players());
      case 'POST /api/agent/command': {
        const { command, player } = await readJson<{ command: Command; player?: string }>(request);
        return json(response, 200, await hub.send(command, player));
      }
      case 'POST /api/lock-test': {
        const result = await readJson<unknown>(request);
        await mkdir(dataDir, { recursive: true });
        await appendFile(`${dataDir}/lock-test.jsonl`, `${JSON.stringify(result)}\n`);
        return json(response, 200, {});
      }
    }
    if (url.pathname === '/mcp') return mcp(request, response);
    if (url.pathname.startsWith('/api/')) throw new HttpError(404, 'Not found');
    if (request.method !== 'GET' && request.method !== 'HEAD') throw new HttpError(405, 'Not allowed');
    if (!(await sendFile(distDir, url.pathname, request, response))) throw new HttpError(404, 'Not found');
  }

  return createServer((request, response) => {
    route(request, response).catch((error: unknown) => {
      const status = error instanceof HttpError ? error.status : error instanceof NoPlayerError ? 503 : 500;
      if (status === 500) console.error(error);
      if (response.headersSent) response.end();
      else json(response, status, { error: status === 500 ? 'Server error' : (error as Error).message });
    });
  });
}
