# Instinct Relay — Interface redesign

## Visual direction

A polished Arabic-first interface with a forest-green and warm-white palette, clear RTL hierarchy, generous spacing and restrained rounded surfaces. Fanak is the visual anchor of the dashboard and habits experience.

## Shared components

- Material 3 light theme with updated forest-green tokens, warm surfaces, tonal cards and consistent button states.
- Five-destination bottom navigation; Memory remains accessible from Settings and the dashboard.
- Shared page headers and spacing across the home, chat, memory, habits, reminders, command log and settings screens.
- Dashboard with a Fanak hero, readable connection status, highlighted prayer times and a compact action grid.
- Habit overview with daily completion progress and a more prominent mascot card.
- Refined chat identity, message bubbles and composer, plus clearer settings categories and search fields.
- Polished the quick ask sheet, Phoenix settings and full-screen alarm while preserving their existing flows.

## Screens covered by shared design system

The shared components are used across all main destinations and settings sections. Existing screen-specific controls and data flows remain in place.

## Build configuration

- Added Gradle project configuration and Android application module.
- Source paths remain compatible with the existing repository layout (`app/src`, `app/res`, `app/AndroidManifest.xml`).
- Material dependencies are declared in `app/build.gradle`.
- Min SDK 26 and target SDK 34 are retained.

## Behavior intentionally preserved

Polling, alarm playback, text-to-speech, WhatsApp hand-off, prayer calculations, reminders, local storage, privacy lock, encrypted backup, points, streaks and mascot progression were not intentionally changed.

## Verification

A full Android build and real-device visual QA have not been run in this environment. Before release, verify Gradle dependency resolution, API 26 and current Android devices, all six destinations, Arabic RTL layout, keyboard/composer behavior, dynamic screen refresh, alarms, reminders, relay service, privacy lock and encrypted backup.


## December 2026 visual-system pass

- Refined the shared forest-green / warm-neutral palette and semantic color tokens.
- Standardized shared surfaces, cards, action tiles, badges, form fields, buttons and selection states through `Ui`.
- Updated the six-destination bottom navigation with clearer active-state contrast and larger touch targets.
- Unified shared page headers, spacing and typography across Home, Chat, Memory, Sync, Health, AI, Reminders, Command Log, Habits and Settings.
- Standalone flows that use the shared `Ui` helpers inherit the same tokens and component styling; existing app logic and local-first data behavior remain unchanged.
- Kept the implementation on native Android Views and the existing Material Components stack; no Compose migration or new UI framework was introduced.
- Tuned secondary text for WCAG AA contrast on warm-white surfaces and raised shared body/value text sizes for easier reading.
