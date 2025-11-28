# Android Setup Instructions

## Prerequisites

- Android Studio installed
- Android SDK (API level 24+)
- Java JDK 11 or higher

## Initialize Android Platform

```bash
npm run tauri android init
```

## Configure Android Permissions

After running `tauri android init`, you'll need to add permissions to the Android manifest.

Edit `src-tauri/gen/android/app/src/main/AndroidManifest.xml` and add these permissions inside the `<manifest>` tag:

```xml
<!-- Internet for streaming audio -->
<uses-permission android:name="android.permission.INTERNET" />

<!-- Bluetooth for headphone support -->
<uses-permission android:name="android.permission.BLUETOOTH" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />

<!-- Background audio playback -->
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />

<!-- Keep device awake during playback -->
<uses-permission android:name="android.permission.WAKE_LOCK" />

<!-- File system access (future feature) -->
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
```

## Build Configuration

Edit `src-tauri/gen/android/app/build.gradle.kts` and ensure:

```kotlin
android {
    namespace = "com.backgroundnoise.player"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.backgroundnoise.player"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "0.1.0"
    }
}
```

## Development

### Run on Emulator/Device

```bash
npm run tauri android dev
```

This will:
1. Build the frontend
2. Compile Rust code
3. Launch Android Studio
4. Allow you to select an emulator or connected device

### Build APK

```bash
npm run tauri android build
```

APK location: `src-tauri/gen/android/app/build/outputs/apk/`

### Build AAB (for Google Play)

```bash
npm run tauri android build --target aab
```

AAB location: `src-tauri/gen/android/app/build/outputs/bundle/`

## Troubleshooting

### Gradle sync issues
- Ensure Android SDK is properly installed
- Check that ANDROID_HOME environment variable is set
- Try `cd src-tauri/gen/android && ./gradlew clean`

### App crashes on startup
- Check logcat for errors: `adb logcat | grep backgroundnoise`
- Verify all permissions are granted in app settings

### Audio doesn't play in background
- Ensure `FOREGROUND_SERVICE_MEDIA_PLAYBACK` permission is granted
- Check battery optimization settings for the app
- Verify wake lock is working

## Testing Background Playback

1. Open the app
2. Start playing some audio
3. Press the home button (don't swipe away the app)
4. Audio should continue playing
5. Lock the screen - audio should still play

## Notes

- The app requires an internet connection to stream audio
- First launch will download audio metadata
- Bluetooth permissions may require runtime permission grant on Android 12+
