# Onkei

A background noise mixer: an installable web app for iPhone, with a small local
server that serves it and exposes it to agents over MCP. For personal use.

## Stack

- TypeScript, Preact with signals, Vite. Web Audio for sound.
- Node 22.18+ runs `server/*.ts` directly, so use only erasable TypeScript
  syntax and write `.ts` extensions in imports.

## Layout

```
src/shared/   catalog of sounds, and the types shared with the server
src/audio/    engine, noise, sleep fade, audio cache, output to iOS
src/state/    signals and every action on them; the UI and agents both use these
src/ui/       components, styles, and all user-facing text in strings.ts
src/sw.js     service worker for the app shell (audio is cached separately)
server/       static files, relay to open players (hub), MCP tools
sounds/       sources and licenses of the recordings
tools/        builds the loops in public/sounds and src/shared/recorded.json
```

## Commands

```bash
npm run dev      # app with live reload; run "npm start" too for /api
npm run check    # types
npm test         # tests
npm run build && npm start
npm run sounds   # rebuild the loops; needs ffmpeg
```

Run `npm run check` and `npm test` before a commit. Use conventional commits.

## Things that are easy to break

- iOS starts sound only from a tap. In `Engine.play` nothing may be awaited
  before the context and the media element have both been started.
- iOS ignores `volume` on media elements, so volumes have to be gain nodes.
- `AudioContext.resume()` can hang for good after the app was in the background
  (WebKit bug 291892). `Engine.recover` then builds a new context.
- The sleep fade is scheduled on the audio clock. Do not move it to a timer:
  iOS throttles timers behind a locked screen.
- Recorded loops play from `loopStart` to `loopEnd`, not the whole file, because
  AAC adds silence at the ends.
- Decoded audio takes about 27 MB per layer, hence the limit of 8.
- Presets live only on the device. The server keeps no copy.
- The server listens on 127.0.0.1 and checks Host and Origin. Keep both.

## Conventions

- Performance and accessibility first: labels on every control, 44 px targets.
- Colours come from the CSS variables of the themes. Text goes in `strings.ts`.
- Files stay under 300 lines. No new dependency without a clear need.
- New sounds must be CC0 or public domain, with their source in `sources.json`.
- When a tool changes, update `docs/agent-guide.md`: agents read it at run time.
