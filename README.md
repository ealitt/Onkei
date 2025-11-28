# Background Noise Player

A beautiful, feature-rich Android app for playing calming ambient sounds for focus, work, study, and sleep. Built with Tauri 2.0 and vanilla JavaScript.

## Features

- **20+ Ambient Sounds**: Nature sounds, rain, thunder, ocean waves, campfire, and more
- **Generated Pink Noise**: Scientifically proven to enhance focus and sleep quality
- **Multi-Track Playback**: Play multiple sounds simultaneously
- **Individual Volume Controls**: Adjust volume for each playing track independently
- **Background Playback**: Continues playing when screen is off
- **Bluetooth Support**: Works with Bluetooth headphones
- **Tile Reordering**: Long-press and drag to reorganize tiles (iOS-style wiggle animation)
- **Hide/Show Tiles**: Customize which sounds you want to see
- **Persistent State**: Remembers your tile order, hidden tiles, and volume settings
- **Beautiful UI**: Modern, dark-themed interface optimized for mobile
- **Offline Ready**: All audio streams from public domain sources

## Audio Library

The app includes curated ambient sounds from Internet Archive and Freesound:

### Nature Sounds (5-11 hours each)
- Ocean Waves - Sunset into Night (10h)
- Heavy Rain with Thunder (11h)
- Rainforest Ambience (5h)
- Thunder Storm - Beach (8h)
- Box Fan White Noise (10h)
- Crackling Campfire (10h)
- Snowfall with Light Wind (10h)
- Night Crickets (8h)
- Cosmic Wind / Engine Hum (8h)

### Nature Music
- 8 Hours Nature Music with Birdsong
- Waterfall HD (3h)
- Ocean Relaxation (2h)

### Ambient & Meditation
- Deep Sleep Music (3h)
- Calm Night (2h)
- Mountain Forest (1h)
- Thunderstorm (1h)
- Warm Campfire (2h)

### Color Noise
- Pink Noise (Generated with Tone.js - infinite)
- Brown Noise (10min sample)
- White Noise (10min sample)

## Prerequisites

- **Node.js** (v18 or higher)
- **Rust** (latest stable)
- **Android Studio** (for Android development)
- **Android SDK** (API level 24+)

## Installation

1. **Clone the repository**:
   ```bash
   git clone <repository-url>
   cd Background_Noise_Player
   ```

2. **Install dependencies**:
   ```bash
   npm install
   ```

3. **Initialize Android platform**:
   ```bash
   npm run tauri android init
   ```

## Development

### Desktop Development (for testing)

```bash
npm run tauri dev
```

### Android Development

1. **Start the dev server**:
   ```bash
   npm run tauri android dev
   ```

2. This will:
   - Build the frontend with Vite
   - Compile the Rust backend
   - Launch Android Studio
   - Allow you to select an emulator or connected device

## Building for Production

### Build APK for Android

```bash
npm run tauri android build
```

The APK will be generated in `src-tauri/gen/android/app/build/outputs/apk/`

### Build AAB (for Google Play)

```bash
npm run tauri android build --target aab
```

## Usage

### Playing Audio

1. **Tap a tile** to start playing that sound
2. **Tap again** to stop
3. **Play multiple tiles** simultaneously by tapping different tiles
4. **Adjust volume** using the slider that appears on playing tiles

### Organizing Tiles

1. **Long-press** any tile to enter edit mode
2. Tiles will start **wiggling** (iOS-style)
3. **Drag tiles** to reorder them
4. **Tap the X button** on any tile to hide it
5. **Tap the edit button** in the header to exit edit mode

### Controls

- **Stop All Button**: Stops all currently playing audio
- **Edit Mode Button**: Toggle edit mode for reordering/hiding tiles

## Architecture

### Frontend
- **Vanilla JavaScript** with ES6 modules
- **Vite** for bundling and development
- **Tone.js** for pink noise generation
- **CSS Grid** for responsive tile layout

### Backend
- **Tauri 2.0** framework
- **Rust** for native functionality
- **Tauri plugins**:
  - `tauri-plugin-fs`: File system access
  - `tauri-plugin-store`: Persistent storage
  - `tauri-plugin-opener`: URL opening

### Audio Playback
- **HTML5 Audio API**: For streaming audio files
- **Tone.js**: For generating pink noise procedurally
- **Web Audio API**: Advanced audio processing

### Android Features
- **Wake Lock**: Keeps device awake during playback
- **Foreground Service**: Enables background audio playback
- **Bluetooth Support**: Audio routing to Bluetooth devices

## Permissions

The app requires the following Android permissions:

- `INTERNET`: Stream audio from online sources
- `BLUETOOTH` / `BLUETOOTH_CONNECT`: Bluetooth audio output
- `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK`: Background audio
- `WAKE_LOCK`: Prevent device sleep during playback
- `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE`: Future feature for custom audio files

## Customization

### Adding More Audio Files

To add more audio tracks, edit `src/assets/data/audioLibrary.json`:

```json
{
  "id": "your_track_id",
  "title": "Track Title",
  "description": "Description",
  "duration": "10h",
  "durationSeconds": 36000,
  "format": "mp3",
  "url": "https://example.com/audio.mp3",
  "tags": ["tag1", "tag2"],
  "useCase": ["sleep", "focus"]
}
```

### Customizing Colors

Edit CSS variables in `src/styles.css`:

```css
:root {
  --bg-primary: #1a1a2e;
  --bg-tile-active: #e94560;
  --accent: #e94560;
  /* ... */
}
```

## Scientific Background

### Pink Noise
- 81.9% of studies show positive sleep outcomes
- 8-10% improvement in attention for ADHD individuals
- Enhances slow-wave sleep and memory consolidation

### Nature Sounds
- Water sounds show largest effect on health and positive mood
- Birdsong most effective for stress reduction
- Combined natural sounds outperform single elements

## Troubleshooting

### Audio won't play
- Check internet connection (audio streams from online sources)
- Ensure device volume is not muted
- Try refreshing the app

### Background audio stops
- Check if battery optimization is disabled for the app
- Ensure foreground service permission is granted

### Tiles won't reorder
- Make sure you're in edit mode (long-press any tile or tap edit button)
- Try restarting the app if drag-and-drop isn't working

## Future Features

- [ ] File system watching for user-added audio files
- [ ] Support for local audio files (FLAC, MP3, OGG, WAV)
- [ ] Auto-detect and create tiles for new audio files
- [ ] Binaural beats generator
- [ ] Sleep timer
- [ ] Favorites/presets
- [ ] Dark/light theme toggle
- [ ] Export/import settings

## License

This project uses audio from public domain and CC0 sources:
- Internet Archive (public domain)
- Freesound (CC0)

All code is released under the MIT License.

## Credits

- Audio sources: Internet Archive, Freesound
- Framework: Tauri
- Audio generation: Tone.js
- Icons: Emoji (Unicode)
