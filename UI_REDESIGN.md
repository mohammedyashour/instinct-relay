# Flutter interface

## Design direction

Arabic-first RTL screens use an emerald-and-alabaster palette with full Light and Dark theme support, tactile press feedback (`0.97` scale), custom vector Fanak mascot (`FanakMascot`) with level/mood progression, Material 3 surfaces, and unified navigation.

## Flutter structure

- `lib/main.dart`: `InstinctRelayApp`, `RelayShell`, theme state, and navigation shell.
- `lib/theme/app_theme.dart`: Light/Dark `RelayPalette` tokens, Material 3 theme builder, and motion constants.
- `lib/services/relay_api.dart`: `MethodChannel('com.instinct.relay/app')` bridge and date/time helpers.
- `lib/widgets/fanak_mascot.dart`: Pure vector `CustomPainter` Fanak fox with 6 progression levels and 4 moods.
- `lib/widgets/ui_kit.dart`: Shared `PressableScale`, `SurfaceCard`, `PageHeader`, `SectionTitle`, `StatusPill`, `EmptyState`, and `BentoTile` components.
- `lib/screens/`: Modular screens (`home_page.dart`, `chat_page.dart`, `memory_page.dart`, `habits_page.dart`, `reminders_page.dart`, `settings_page.dart`, `log_page.dart`).

## Native Android overlays

Android-only capabilities remain behind `MethodChannel` in `FlutterBridgeActivity`; their service, launcher, and overlay implementations (`AlarmActivity`, `AskActivity`, `PhoenixScreen`, `PhoenixActivity`) remain in `app/src` and share the updated emerald/obsidian styling.

## Build

Run `flutter pub get`, then `flutter run` or `flutter build apk` from the repository root. Android application ID remains `com.instinct.relay`, min SDK 26, target SDK 34, version 2.26.
