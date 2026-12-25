// Serves the app and lets agents control it over MCP at /mcp.
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createApp } from './app.ts';

const distDir = fileURLToPath(new URL('../dist', import.meta.url));
const dataDir = fileURLToPath(new URL('../data', import.meta.url));
const port = Number(process.env.ONKEI_PORT ?? 4173);
const hosts = (process.env.ONKEI_HOSTS ?? '').split(',').map((host) => host.trim()).filter(Boolean);

if (!existsSync(distDir)) {
  console.error('Run "npm run build" first.');
  process.exit(1);
}
// Only this computer can connect. Tailscale Serve forwards the phone to it.
createApp({ distDir, dataDir, hosts }).listen(port, '127.0.0.1', () => {
  console.log(`Onkei is on http://localhost:${port} (MCP at /mcp)`);
});
