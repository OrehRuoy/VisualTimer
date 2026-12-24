# Visual Timer

A clean, ad-free, offline-first native SwiftUI visual countdown timer for iOS (focus, classrooms, kitchens, work sprints, and home routines).

## Highlights
- **Second-precision setup:** Hour / minute / second wheel picker (1-second steps up to 24 hours), optional custom labels, starter presets, and saved presets.
- **Full-screen shrinking visual disc:** Smooth SwiftUI `Shape` + `TimelineView` countdown with optional show/hide numeric readout.
- **Live Activity & Dynamic Island:** Real-time Lock Screen and Dynamic Island countdown (handles Apple's 8-hour Live Activity cap cleanly).
- **Reliable end alerts:** Uses iOS 26 `AlarmKit` (sounds even in Silent and Focus mode with user permission) and falls back cleanly to time-sensitive local notifications on iOS 17–25 or when Alarms permission is off.
- **100% ad-free & privacy-clean:** Zero ads, zero analytics, zero accounts, zero network calls.
- **One-time Pro unlock:** StoreKit 2 non-consumable (`orehruoy.visualtimer.pro`) with Family Sharing and Restore Purchases — no subscription.
- **11 languages:** English, Spanish (Spain & Latin America), German, French, Italian, Japanese, Korean, Portuguese (Brazil), Dutch, and Traditional Chinese.

## Project Structure
- `project.yml` — XcodeGen spec for `VisualTimer`, `VisualTimerWidget`, and `VisualTimerTests`
- `Shared/` — Shared countdown math, styles, sounds, presets, and ActivityKit/AlarmKit metadata
- `VisualTimer/` — Main SwiftUI app, stores, views, localized string catalogs, and bundled sounds
- `VisualTimerWidget/` — Live Activity & Dynamic Island widget extension
- `VisualTimerTests/` — XCTest unit tests
- `VisualTimer.storekit` — Local StoreKit 2 test configuration
- `scripts/verify_project.py` — Localization, compliance, and asset verification script
- `docs/LAUNCH_CHECKLIST.md` — App Store & physical-device testing checklist

## Local Setup & CI
```bash
python3 scripts/verify_project.py
brew install xcodegen
xcodegen generate
open VisualTimer.xcodeproj
```

GitHub Actions (`.github/workflows/ios-build.yml`) runs on every push to `main` on `macos-26` to verify localization/compliance, generate the Xcode project, run unit tests, and inspect the built unsigned Simulator bundle.
