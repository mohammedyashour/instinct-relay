# Instinct Relay (Android)

Personal Arabic RTL Android companion app, version 2.0. A background service polls a command file; the assistant can trigger a loud alarm, spoken voice, reminders and chat messages on the phone. Also includes prayer times, habit streaks, Fanak mascot levels and points, work focus mode, privacy lock and encrypted local backup.

## UI architecture

- Java + Android Views (no Jetpack Compose).
- Material Components for Android 1.12.0, AppCompat 1.7.0 and AndroidX Core 1.13.1.
- Material 3 light theme, Material shape surfaces and buttons, five-destination custom Material navigation, RTL top bars and Material text fields.
- Min SDK 26, target SDK 34.
- Local-first data and existing relay/service logic are retained.

## Build

The project now includes Gradle configuration. Use JDK 17 and Android SDK platform 34 / Build Tools 34.

1. Install Gradle 8.7 or use Android Studio's Gradle integration.
2. From the repository root run `gradle :app:assembleDebug`.
3. The APK is generated at `app/build/outputs/apk/debug/app-debug.apk`.

## Secrets are NOT in this repo

Fill these placeholders before building:

| File | Placeholder | What to put |
|---|---|---|
| `PollService.java` | `YOUR_RELAY_FILE_ID`, `YOUR_RELAY_TOKEN` | Your relay file download id and its token. |
| `Memory.java` | `YOUR_MEMORY_FILE_ID`, `YOUR_64_HEX_CHARS_AES256_KEY` | Memory snapshot file id and a 64-hex-char AES-256 key. |
| `MainActivity.java` | `YOUR_ASSISTANT_WHATSAPP_NUMBER` | Digits only, with country code. |

Keep signing keys and passwords outside the repository. Keep the same keystore for every release so updates install in place.
