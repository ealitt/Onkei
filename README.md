# Background Noise Player (Flutter)

A premium background noise player built with Flutter, featuring nature sounds, white noise, and mixing capabilities.

## Features

- **Mixing**: Play multiple sounds simultaneously (e.g., Rain + Fire).
- **Offline Support**: Download full tracks or lightweight loops.
- **Background Playback**: Continues playing when screen is off.
- **Themes**: Choose from Earth, Moss, Stone, Clay, and Mist themes.
- **Sleep Timer**: Schedule playback to stop automatically.

## Getting Started

### Prerequisites

- [Flutter SDK](https://flutter.dev/docs/get-started/install) installed.

### Setup

1. This project requires platform scaffolding. Run the following command to generate it:

   ```bash
   flutter create .
   ```

2. Get dependencies:

   ```bash
   flutter pub get
   ```

3. Run the app:

   ```bash
   flutter run
   ```

## Audio Sources

Audio tracks are sourced from Internet Archive and Freesound.org (CC0/Public Domain).
Downloads are stored locally in the app's document directory.

## Troubleshooting

- **No Sound**: Ensure your device volume is up and silent mode didn't mute media (check system settings).
- **Background Playback**: If audio stops when screen locks, ensure the app has permission to run in background (Android typically handles this via `just_audio`'s service, but aggressive battery savers might interfere).
