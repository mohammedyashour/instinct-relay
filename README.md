# Instinct Relay (Android)

Personal Arabic (RTL) Android app, version 1.7. A background service polls a command file; the assistant can trigger a loud alarm, spoken voice, reminders and chat messages on the phone. Also: prayer times, habit streaks, mascot "Fanak" with levels and points, work focus mode, privacy lock, encrypted backup, and a read-only memory view.

Plain Android Views in Java. No AndroidX, no third-party libraries. Min SDK 26, target 34. No emulator tests so far.

## Secrets are NOT in this repo
Fill these placeholders before building:

| File | Placeholder | What to put |
|---|---|---|
| `PollService.java` | `YOUR_RELAY_FILE_ID`, `YOUR_RELAY_TOKEN` | Your relay file download id and its token. |
| `Memory.java` | `YOUR_MEMORY_FILE_ID`, `YOUR_64_HEX_CHARS_AES256_KEY` | Memory snapshot file id and a 64-hex-char AES-256 key (the same key used to encrypt the snapshot). |
| `MainActivity.java` | `YOUR_ASSISTANT_WHATSAPP_NUMBER` | Digits only, with country code. |

The relay command format is not documented here on purpose. See `PollService.execute` for the accepted commands.

## Build (no Gradle)
1. Install JDK 17 and the Android SDK (platform android-34, build-tools 34).
2. `aapt2 link -o base.apk -I android.jar --manifest app/AndroidManifest.xml --min-sdk-version 26 --target-sdk-version 34`
3. `javac -encoding UTF-8 --release 8 -cp android.jar -d classes app/src/com/instinct/relay/*.java`
4. `d8 --min-api 26 --lib android.jar --output dex $(find classes -name '*.class')`
5. Add `dex/classes.dex` to `base.apk` with `zip`, run `zipalign -f 4`, then sign with `apksigner` using your own keystore.

Keep the same keystore for every release so updates install in place, and bump `versionCode` each time. Never commit the keystore or its password.

`tools/mascot_preview.py` redraws the mascot with Pillow for mockups.
