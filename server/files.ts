import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { extname, join, normalize, sep } from 'node:path';

const TYPES: Record<string, string> = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.webmanifest': 'application/manifest+json', '.png': 'image/png', '.m4a': 'audio/mp4',
};

/** Serves a built file, with the byte ranges iOS needs for audio. False if there is none. */
export async function sendFile(root: string, pathname: string, request: IncomingMessage, response: ServerResponse): Promise<boolean> {
  let decoded: string;
  try {
    decoded = decodeURIComponent(pathname);
  } catch {
    return false;
  }
  const base = normalize(root + sep);
  const path = join(base, decoded.endsWith('/') ? `${decoded}index.html` : decoded);
  if (!path.startsWith(base) || decoded.includes('\0')) return false;
  const info = await stat(path).catch(() => null);
  if (!info?.isFile()) return false;

  const headers: Record<string, string | number> = {
    'Content-Type': TYPES[extname(path)] ?? 'application/octet-stream',
    // Built file names carry a hash; the rest must be checked for updates.
    'Cache-Control': decoded.startsWith('/assets/') ? 'public, max-age=31536000, immutable' : 'no-cache',
    'X-Content-Type-Options': 'nosniff',
    'Accept-Ranges': 'bytes',
  };
  const range = /^bytes=(\d+)-(\d*)$/.exec(request.headers.range ?? '');
  let start = 0;
  let end = info.size - 1;
  if (range) {
    start = Number(range[1]);
    if (range[2]) end = Math.min(end, Number(range[2]));
    if (start > end) {
      response.writeHead(416, { 'Content-Range': `bytes */${info.size}` }).end();
      return true;
    }
    headers['Content-Range'] = `bytes ${start}-${end}/${info.size}`;
  }
  response.writeHead(range ? 206 : 200, { ...headers, 'Content-Length': info.size === 0 ? 0 : end - start + 1 });
  if (request.method === 'HEAD' || info.size === 0) response.end();
  else createReadStream(path, { start, end }).on('error', () => response.destroy()).pipe(response);
  return true;
}
