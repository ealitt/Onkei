# Onkei (音景)

A background noise mixer that installs on an iPhone from the browser. Layer
rain, campfire, ocean, brown noise and more, save the mixes you like, and fall
asleep to a slow fade-out. Agents can control it through an MCP server.

- 14 looping sounds: 10 free recordings and 4 kinds of generated noise
- A volume for each sound, and up to 8 sounds at once
- Presets, and your last mix ready when you come back
- A sleep timer that fades out, scheduled on the audio clock so a locked phone does not delay it
- Works offline: each sound is saved on the phone when first played, or all at once
- Lock screen controls, and any speaker the phone plays to, Bluetooth included
- Your own audio files, up to 5 minutes each
- Five themes from the original app, plus a dark one

## Run it

Needs Node 22.18 or newer.

```bash
npm install
npm run build
npm start
```

The app is then at http://localhost:4173, on this computer only.

## Put it on the iPhone

An iPhone only allows offline storage over HTTPS. [Tailscale](https://tailscale.com)
gives the Mac a private HTTPS address that only your own devices can open.

1. Turn on Tailscale on the Mac and the iPhone, signed in to the same account.
2. With `npm start` running, share the app with your devices:

   ```bash
   /Applications/Tailscale.app/Contents/MacOS/Tailscale serve --bg 4173
   ```

   It prints an address that ends in `.ts.net`. The first time, it may ask you
   to turn on HTTPS certificates, which puts the Mac's name in a public
   certificate log. The app itself stays private. Do not use `tailscale funnel`,
   which would make it public.
3. Open that address in Safari on the iPhone, then Share > Add to Home Screen.
4. Open Onkei from the Home Screen, then Settings > Download all.

After that the app works without the Mac. Agent control needs the Mac on, and
Onkei open on the phone.

### Check the lock screen

Whether iOS keeps the sound going behind a locked screen depends on its version.
Settings > Run the lock screen test compares four methods in about five minutes
and saves the answers in `data/lock-test.jsonl` on the Mac. If Standard stops
and Media stream does not, switch under Settings > Lock screen playback.

## Let agents control it

With `npm start` running, for Claude Code:

```bash
claude mcp add --transport http onkei http://localhost:4173/mcp
```

For apps that start a command instead, such as Claude Desktop:

```json
{ "mcpServers": { "onkei": { "command": "node", "args": ["/path/to/Background_Noise_Player/server/stdio.ts"] } } }
```

The tools are `list_sounds`, `get_player`, `play_mix`, `set_volume`,
`remove_sounds`, `set_playing`, `set_sleep_timer`, `play_preset`, `save_preset`
and `delete_preset`. [docs/agent-guide.md](docs/agent-guide.md) explains how to
use them well, and agents can read it as `onkei://guide`.

| Setting | Meaning |
| --- | --- |
| `ONKEI_PORT` | Port to use instead of 4173 |
| `ONKEI_HOSTS` | Extra host names to accept, separated by commas. `localhost` and `*.ts.net` always work |
| `ONKEI_URL` | Where the command version finds the server |

There is no password: anyone who can open the address can control the sound.

## Recordings

All recordings are CC0 or marked public domain. [sounds/sources.json](sounds/sources.json)
has the author, license and source of each, and the app shows them in Settings.
`npm run sounds` downloads the originals and rebuilds the loops (needs ffmpeg).

## The earlier apps

The Flutter app is on the branch `claude/tauri-audio-app-01QtGAUfXCGgWjWpy2bDeRhG`.
Its last changes, which were never committed there, are in commit `b16f758`.
