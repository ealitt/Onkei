// Keeps the app itself available offline. Audio has its own cache, which
// src/audio/library.ts manages. The build fills in the two constants.
const VERSION = '__VERSION__';
const FILES = __FILES__;
const CACHE = `onkei-app-${VERSION}`;

self.addEventListener('install', (event) => {
  // Skip the browser's own cache, which may still hold the previous build.
  const requests = FILES.map((file) => new Request(file, { cache: 'reload' }));
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(requests)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) if (key.startsWith('onkei-app-') && key !== CACHE) await caches.delete(key);
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);
  if (event.request.method !== 'GET' || url.origin !== location.origin) return;
  const path = url.pathname.slice(new URL(self.registration.scope).pathname.length);
  if (/^(api|sounds)\/|^mcp$/.test(path)) return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    return (await cache.match(url.pathname)) ?? fetch(event.request);
  })());
});
