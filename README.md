# Meeqat for macOS (ميقات)

Native macOS port of **Meeqat**, built in pure Swift, SwiftUI, and AppKit with zero third-party network analytics and 100% offline prayer time calculation.

## Features

- **Offline Prayer Calculation (14 Methods):** Full astronomical solver supporting Muslim World League, Egyptian, Karachi, Umm Al-Qura (including Ramadan +30 min Isha), Dubai, Moonsighting Committee, ISNA (North America), Kuwait, Qatar, MUIS Singapore, Tehran, Diyanet Turkey, Jordan (+5 min Maghrib), and Edmonton (seasonal Fajr & Isha rules), Shafi‘i / Hanafi Asr shadow, High Latitude rules, and ±190 min per-prayer offsets.
- **Offline City Database & Location:** Bundled GeoNames SQLite FTS4 city search, reverse geocoding, coordinate entry (`lat, lon`), CoreLocation detection, and automatic country calculation-method recommendations with Undo.
- **Today Themes & Living Sky:** Full-bleed **Lakeside** and **Architecture** scenes across 7 periods (Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha, Qiyam), **Living Sky** hero card with Girih filigree and SunCalc lunar illumination, Seven Times / Compact layouts, and a 7-day schedule strip.
- **Prayer Alarms & Full-Screen Overlay:**
  - Multi-rule alarms per prayer (Sunrise, Fajr, Dhuhr, Asr, Maghrib, Isha, Qiyam) measured Before End, % Elapsed, or From Start.
  - **Alarm Profiles** (Punctual, Balanced, Delayed) with 5-level Undo, **Default settings**, **Skip next** + Undo, and **Isha window end** (Next Fajr or Islamic Midnight).
  - **Traveler Mode** with Home base, 80 km trip suggestion, Dhuhr/Maghrib pausing, and automatic Asr/Isha borrowing.
  - **Configurable Ring Duration & Waveform Trimming:** Timed (15 s – 10 min with whole-cycle completion for shorter chimes), Full clip, or Custom waveform-trimmed clips with draggable gold handles, ±0.1 s nudges, 3 s edge audition, and zoom.
  - **Full-Screen Ringing Overlay** with Prayer Theme / Classic Halo / Custom Photo / Night Sky backgrounds, Acknowledge/Dismiss, Snooze, Super Snooze, Final Reminder, gradual crescendo, and repeat quiet-gap protection.
- **Native macOS Menu Bar & Floating Desktop Widgets:** Live next-prayer countdown in the macOS menu bar with dropdown controls, plus pinnable floating desktop widgets in all 3 Meeqat layouts (Next Prayer 2×2, Daily Schedule 4×2, and Prayer Countdowns 4×1 Strip).
- **Desktop Live Wallpaper & Night Skies:** Render Crescent, Lakeside, Architecture, Custom Photo (Fit/Crop), or 60 SHA-256-verified Night Skies (single or prayer-slot rotation) with an interactive pixel-accurate Position Editor and apply directly to your Mac Desktop.
- **Qibla Astrolabe Compass:** Brass & obsidian astrolabe with shortest-arc rotation, distance to Makkah, bearing & cardinal readout, and interactive dial.
- **13-Month Timetable & Exports:** Dual Gregorian/Hijri timetable (Umm al-Qura, Islamic Civil, Islamic Tabular, ±2 day correction), Ramadan highlighting, CSV export, multi-page A4 PDF export, and Apple Calendar (EventKit) sync/removal.
- **9 Languages + RTL:** English, Arabic (العربية), Turkish, Indonesian, Malay, Urdu (اردو), French, German, and Spanish.
- **Isolated GitHub Releases Updater:** Strict HTTPS-only GitHub host allowlist, SHA-256 verification, and Keychain-backed optional PAT.

## Architecture

- `Sources/MeeqatCore` — Pure Swift cross-Apple domain, astronomical, audio, wallpaper, database, export, and localization library (designed to be shared directly with a future `meeqat-iOS` repository).
- `Sources/MeeqatApp` — Native macOS SwiftUI + AppKit application, Menu Bar Extra, floating widgets, and full-screen alarm overlay.
- `Tests/MeeqatCoreTests` — Comprehensive Swift Testing suite covering every calculation method, alarm rule, profile, traveler mode, audio clip plan, repeat/snooze engine, city DB, CSV/PDF export, wallpaper renderer, Night Skies, updater security, and all 9 localizations.

## Build & Test

Requires macOS 14+ and Swift 6 (Xcode Command Line Tools are sufficient; full Xcode is not required):

```bash
# Run the full test suite
swift test

# Build and sign the runnable Meeqat.app bundle
chmod +x scripts/build_app.sh
./scripts/build_app.sh release

# Launch Meeqat
open build/Meeqat.app
```

## License

MIT License — see [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
