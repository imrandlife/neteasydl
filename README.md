<p align="center">
  <img src="assets/logo.png" alt="NetEasyDL Logo" width="128" />
</p>

<h1 align="center">NetEasyDL</h1>

<p align="center">
  A cross-platform Flutter application for searching, previewing, and downloading music from NetEase Cloud Music on <strong>Android</strong> and <strong>Windows</strong>.
</p>

---

## Features

- **Music Search & Preview** — Search tracks and preview audio directly in the built-in player bar.
- **QR Code Login & VIP Support** — Sign in with your NetEase Cloud Music account via QR code to browse your playlists (including *我喜欢的音乐* / Favorite Songs) and access VIP / lossless streams when eligible.
- **Multi-Format Audio Conversion** — Download and convert tracks to `MP3`, `WAV`, `FLAC`, `AAC`, or `OGG` via FFmpeg (`ffmpeg_kit_flutter_new` on Android, local `ffmpeg.exe` on Windows).
- **Rich Output Folder** — Automatically organizes each download into `Downloads/neteasydl/{song_name}-{song_id}/`, with optional album art (`cover.jpg`) and metadata (`{song_name}.txt`).
- **Android Share Integration** — Share a song link directly from the NetEase Cloud Music app to NetEasyDL to parse and download it.
- **Material 3 Theming** — Supports System, Light, and Dark modes with customizable accent colors.

---

## Supported Platforms

| Platform | Audio Conversion Backend | Default Download Directory |
| --- | --- | --- |
| **Android** (API 24+) | `ffmpeg_kit_flutter_new` (bundled) | `/storage/emulated/0/Download/neteasydl/` |
| **Windows** | External `ffmpeg.exe` | `%USERPROFILE%\Downloads\neteasydl\` |

---

## Prerequisites

- **Flutter SDK** compatible with Dart `^3.13.2` (see `pubspec.yaml`)
- **Android**: Android SDK (compileSdk 36, minSdk 24, targetSdk 34) and JDK 17
- **Windows**: Visual Studio with Desktop development with C++ workload, plus **FFmpeg** for format conversion

### Windows FFmpeg Setup

`ffmpeg.exe` is not committed to this repository. On Windows, NetEasyDL automatically searches for `ffmpeg.exe` in the following order:

1. Next to `neteasydl.exe` (for portable / release builds)
2. `./ffmpeg.exe` or `./windows/ffmpeg/ffmpeg.exe` (if placed in `windows/ffmpeg/ffmpeg.exe`, CMake will automatically bundle it into the Windows build output)
3. `%USERPROFILE%\ffmpeg\bin\ffmpeg.exe`
4. Common install paths (`C:\ffmpeg\bin\ffmpeg.exe`, `C:\Program Files\ffmpeg\bin\ffmpeg.exe`, Chocolatey, etc.)
5. System `PATH`

If FFmpeg is unavailable, downloaded tracks are preserved in their original format.

---

## Building from Source

```bash
# 1. Install dependencies
flutter pub get

# 2. Run on a connected device or desktop
flutter run

# 3. Build release binaries
flutter build apk --release
flutter build windows --release
```

### Android Release Signing

By default, release builds fall back to the debug signing config for local testing. To sign an Android release APK with your own keystore:

1. Generate a keystore (`keytool -genkey -v -keystore upload-keystore.jks ...`).
2. Create `android/key.properties` (this file is gitignored):

   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=YOUR_KEY_ALIAS
   storeFile=PATH_TO_YOUR_KEYSTORE.jks
   ```

3. Run `flutter build apk --release`.

### Android Permissions Note

On Android 11+, the app requests `MANAGE_EXTERNAL_STORAGE` so downloaded songs can be written to the shared `Download/neteasydl/` directory and accessed by other music players.

---

## Testing

```bash
# Run offline unit tests
flutter test

# Run the live network integration test (requires internet + FFmpeg on Windows)
RUN_INTEGRATION_TESTS=true flutter test test/integration_download_test.dart
```

---

## Disclaimer

This project is intended for **personal and educational use only** and is not affiliated with or endorsed by NetEase Cloud Music. Please respect copyright laws and the platform's Terms of Service.

## License

This project is licensed under the [MIT License](LICENSE).

> **Third-party notice:** If you distribute prebuilt binaries that bundle FFmpeg (`ffmpeg.exe` on Windows or `ffmpeg_kit_flutter_new` on Android), you are responsible for complying with the applicable FFmpeg LGPL/GPL license terms.
