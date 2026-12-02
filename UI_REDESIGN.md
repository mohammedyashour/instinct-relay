# UI redesign — feature/ui-redesign

This branch applies a native Android Views redesign to Instinct Relay while preserving the existing Java-only architecture and local-first behavior.

## Implemented

- Reworked the six-item bottom navigation with compact icon-like glyphs, two-line labels, selected-state contrast, keyboard focus and accessibility descriptions.
- Refined page spacing, scrolling behavior, card surfaces, borders, corner radii, typography hierarchy, button sizing and option chips in the shared `Ui` helpers.
- Updated the home screen greeting and quick-action labels without changing their underlying command handlers.
- Improved Arabic RTL handling in the chat composer and message text; gave the composer a distinct surface.
- Added a first-run welcome guide. The guide is shown once and its completion flag is stored locally in the existing settings preferences.
- Added a settings search field that filters the existing settings groups by their headings.
- Added a memory search field and a no-results state. Memory contents remain local and edit/delete actions still use the existing WhatsApp hand-off.
- Added a reminder creation shortcut that opens the existing WhatsApp hand-off flow.
- Improved shared empty-state presentation.
- Added tappable outfit previews for all six Fanak levels, preserving the existing point thresholds and unlock rules.
- Added a subtle native View scale animation when Fanak is tapped and accessibility descriptions for the mascot.
- Reduced the foreground screen refresh cadence from two seconds to five seconds. Existing screen-specific refresh callbacks and data sources remain unchanged.

## Deliberately unchanged

- No server, login, cloud storage, AndroidX, Compose, or third-party UI library was added.
- Polling, alarm, text-to-speech, reminders, prayer calculations, local storage, privacy lock, encrypted backup, points and streak logic were not intentionally changed.
- The WhatsApp hand-off behavior remains the same.

## Manual QA checklist

The repository currently contains Java source and a manifest but no Gradle wrapper or Gradle project files. A full APK build and device/emulator verification cannot be run from this repository snapshot alone.

Before release, build using the project's existing manual Android SDK procedure and verify:

1. API 26 device and a current Android release.
2. Narrow 320dp–360dp screens and large system font scaling.
3. RTL ordering, Arabic shaping and mixed Arabic/English text.
4. Six bottom tabs remain readable and individually tappable.
5. Settings search shows/hides the correct settings groups.
6. Memory search handles Arabic and English queries, empty results and cleared queries.
7. The first-run guide appears once and does not reappear after acceptance.
8. Outfit previews reflect the current points level and do not alter points.
9. Fanak tap animation and TalkBack content descriptions.
10. Existing WhatsApp hand-off, alarms, reminders, service controls, privacy lock and encrypted backup.

## Known limitations

- The navigation uses Unicode glyphs rather than a bundled icon font to keep the app dependency-free.
- The system default Android Arabic font remains in use; no font asset or third-party typography library was introduced.
- Dark theme and real-device visual tuning remain future work.
- Settings search currently filters by each section heading, not every individual option label.
