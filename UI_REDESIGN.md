# Instinct Relay — Material UI redesign

## Visual direction

A polished, light Material 3 interface with a calm botanical-green palette, warm white surfaces, soft tonal containers, clear Arabic RTL hierarchy and consistent rounded geometry. The Fanak identity remains the app's visual anchor.

## Shared components

- Added Material Components for Android 1.12.0, AppCompat 1.7.0 and AndroidX Core 1.13.1.
- Migrated the app theme to Material 3 light.
- Rebuilt shared cards with MaterialShapeDrawable surfaces, tonal borders and elevation overlays.
- Rebuilt primary actions as MaterialButton components with consistent sizing, typography, ripple and corner radius.
- Reworked option selectors with Material shape surfaces and selected-state contrast.
- Added MaterialToolbar page headers and a Material TextInputLayout chat composer.
- Replaced the previous glyph strip with six compact Material icon navigation destinations. The six destinations are retained without imposing BottomNavigationView's five-item limit.
- Rebuilt the six destinations as a compact, labeled navigation strip so Memory is reachable directly from every main screen.
- Refined card geometry, outlined search fields, button states, section cards, and RTL spacing across the main pages and settings sections.
- Applied the shared visual language to the quick ask sheet and Phoenix settings, and polished the full-screen alarm surface while keeping its lock-screen behavior.

## Screens covered by shared design system

The shared components are used across Home, Chat, Memory, Habits, Reminders, Command Log, Privacy Lock and Settings. Existing screen-specific controls and data flows remain in place.

## Build configuration

- Added Gradle project configuration and Android application module.
- Source paths remain compatible with the existing repository layout (`app/src`, `app/res`, `app/AndroidManifest.xml`).
- Material dependencies are declared in `app/build.gradle`.
- Min SDK 26 and target SDK 34 are retained.

## Behavior intentionally preserved

Polling, alarm playback, text-to-speech, WhatsApp hand-off, prayer calculations, reminders, local storage, privacy lock, encrypted backup, points, streaks and mascot progression were not intentionally changed.

## Verification

A full Android build and real-device visual QA have not been run in this environment. Before release, verify Gradle dependency resolution, API 26 and current Android devices, all six destinations, Arabic RTL layout, keyboard/composer behavior, dynamic screen refresh, alarms, reminders, relay service, privacy lock and encrypted backup.

