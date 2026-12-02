# Instinct Relay branding

The Android launcher identity combines the Fanak fox with an infinity-shaped AI relay mark. The mark is drawn as a native vector so it remains crisp at launcher and splash-screen sizes without adding image or UI dependencies.

## Android launcher icon

- Adaptive icon: `app/res/mipmap-anydpi-v26/ic_launcher.xml`
- Adaptive foreground: `app/res/drawable/ic_launcher_foreground.xml`
- Adaptive background: `app/res/values/colors.xml` (`ic_launcher_background`)
- Legacy launcher fallback: `app/res/mipmap/ic_launcher.xml`

## Splash screen

The launcher activity is `SplashActivity`. It displays the native brand mark, Instinct Relay name, and Arabic tagline before opening `MainActivity`. The splash theme uses a drawable window background and shared colors from `app/res/values/colors.xml`, so it works on the app's minimum supported Android version (API 26) without depending on the Android 12 SplashScreen API or third-party libraries.

The app version is now 1.9 (versionCode 10).