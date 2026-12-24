# Visual Timer — App Store Launch Checklist

## 1. Identifiers & Store Setup
- **Main App Bundle ID:** `com.orehruoy.visualtimer`
- **Widget / Live Activity Extension Bundle ID:** `com.orehruoy.visualtimer.widget`
- **Deployment Target:** iOS 17.0+ (uses iOS 26 `AlarmKit` when available, with automatic `UNUserNotificationCenter` fallback on iOS 17–25)
- **Primary Category:** Productivity (Secondary: Utilities)
- **Age Rating:** 4+
- **Pricing:** Free download, 100% ad-free

## 2. In-App Purchase (StoreKit 2)
- **Product ID:** `orehruoy.visualtimer.pro`
- **Type:** Non-Consumable (one-time unlock — NO subscription, NO trial)
- **Price Tier:** $3.99 USD (dynamically rendered via StoreKit 2 `product.displayPrice`, never hardcoded in UI)
- **Family Sharing:** **ON** (enabled in App Store Connect and `VisualTimer.storekit`)
- **Features Unlocked:** Unlimited saved labeled presets (free tier allows 3 saved custom presets + 3 starter presets), 4 extra visual color styles, 3 extra bundled end sounds.
- **Restore Purchases:** Included in Settings.

## 3. Privacy & Compliance
- **Privacy Nutrition Label:** **Data Not Collected**
- **Tracking:** None (zero AdMob, zero analytics/tracking SDKs, zero backend, zero accounts, zero ATT prompt, zero Critical Alerts entitlement)
- **Privacy Manifests:** `PrivacyInfo.xcprivacy` included in both main app and widget extension (UserDefaults `CA92.1` only)
- **App Store Guideline 2.3.8:** Position strictly as a 4+ Productivity/Utility timer (focus, classrooms, kitchens, work sprints, home routines). Avoid child-targeted category/subtitle phrasing in metadata and screenshots.
- **Copy Check:** No artificial-intelligence buzzwords in UI or store copy.
- **Localizations (11 languages, no Russian):** `en`, `es-ES`, `es-419`, `de`, `fr`, `it`, `ja`, `ko`, `pt-BR`, `nl`, `zh-Hant`.
- **Live Activity 8-Hour Cap:** iOS caps Live Activities at 8 hours. Timers over 8 hours skip Live Activity cleanly and display a clear note while keeping the end alarm/notification active.

## 4. Physical iPhone Pre-Submission Tests (REQUIRED)
Before submitting to App Store Review, test on a physical iPhone:
1. **iOS 26 AlarmKit Permission & Silent/Focus Mode:** Start a short timer (e.g. 15 seconds), put the iPhone in **Silent mode** and **Focus / Do Not Disturb**, lock the screen, and confirm the AlarmKit end alert sounds and displays reliably.
2. **Background & App Switch:** Start a timer, switch to another app or lock the screen, and confirm both the Live Activity / Dynamic Island countdown and the end alert fire on time.
3. **Notification Fallback:** Deny Alarms permission in iOS Settings, start a timer, and confirm the fallback local notification fires and the in-app Silent-mode notice banner appears.
4. **Pause / Resume / Reset / Hold-to-Stop:** Verify Live Activity and scheduled alarm stay in sync.
5. **StoreKit 2 Sandbox Purchase & Restore:** Test purchasing `orehruoy.visualtimer.pro` and tapping Restore Purchases.

## 5. GitHub Actions TestFlight Secrets (When Wiring Signing Later)
Keep all signing material in GitHub Actions Secrets — never commit certs or profiles to this public repo:
- `APPLE_TEAM_ID`
- `APP_STORE_CONNECT_API_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`
- `APP_STORE_CONNECT_PRIVATE_KEY`
- `IOS_DIST_CERT_P12_BASE64`
- `IOS_DIST_CERT_PASSWORD`
- `IOS_PROVISIONING_PROFILE_APP_BASE64`
- `IOS_PROVISIONING_PROFILE_WIDGET_BASE64`
