# PinRange — iOS (SwiftUI)

Native SwiftUI port of PinRange — same look, same features, same math as the Android app (`pinrange-repo/`). **Pin it. Know it.**

**Bundle ID:** `com.hosungna.pinrange` · **Version:** 1.0.0 (build 1) · **iOS 16.0+** · **iPhone only (portrait)** · **Team `LK6D22CWRJ`** · Swift 5.0, Google Mobile Ads Swift Package `13.13.0+`, system frameworks only otherwise (AVFoundation, CoreMotion, PhotosUI, ImageIO, AppTrackingTransparency) — **no API keys, $0/month**.

## Features (mirrors Android 1:1)

- **Flagstick photo distance** — take a photo (in-app `AVCaptureSession` camera) or pick one (`PhotosPicker`), mark the flagstick TOP and BASE, and read an honest yardage range (e.g. `118–132 yds`).
- **Pinhole math engine** (`Logic.swift`): `d = H · f_px / p` with `f_px = (imageH / 2) / tan(vFOV / 2)`; flagstick height default **7.0 ft / 2.1336 m** (editable 1.5–3.7 m); honest uncertainty range from ±1 px per marker end, ±3% FOV uncertainty (±1.5% when the lens is calibrated) and an extra 4% per 120 yd past 120 yd.
- **Slope “Plays Like”** — CoreMotion gravity pitch live in the camera HUD (`pitch = atan2(gz, −gy)`), recorded at capture; `d_h = d·cos θ`, `Δh = d·sin θ`, plays-like = `d_h + Δh·1.0` uphill / `d_h + Δh·0.7` downhill (labelled as an estimate). Manual slider ±15° (0.5° steps) and an on/off toggle for uploaded photos.
- **Auto FOV** — camera: `activeFormat.videoFieldOfView` (main wide camera, long axis) → oriented to the photo with the 4:3 short-axis rule for landscape shots; uploads: EXIF `FocalLenIn35mmFilm` (preferred) or `FocalLength` via `CGImageSource` (`ExifFov.swift`). Manual lens chips `0.5× / 1× / 2× / 3× / 5×` + custom 35mm-equivalent focal length (8–300 mm).
- **Precision marker placement** (`MarkerView.swift`) — pinch-to-zoom (1–10×) + pan, tap to place TOP then BASE, drag either pin, a **floating zoom loupe** that sits above the active pin (never under the thumb), and a **1-pixel D-pad** with a TOP/BASE toggle in its center.
- **1-tap Calibration Wizard** — enter a known distance (default 100 yd / 91 m), pick a lens, mark the flagstick → saves `known / raw` scale factor per lens in `UserDefaults` (`pinrange_settings_v1` → `calibration`).
- **Editable golf bag + club suggestion** — Driver → LW (13 clubs, 230 → 60 yd, stored in yards, edited in yds or m). Suggests the nearest two clubs (e.g. `PW / 9i`) for the plays-like distance (or straight distance when slope is off).
- **Estimate log** — thumbnail, date/time, range, straight, plays-like, lens + FOV, club; delete with a 6-second Undo bar (`pinrange_log_v1` JSON in `UserDefaults`, photos in `Documents/photos/`).
- **Instant `yds ↔ m` and `EN | KO`** toggles — every label lives in `Strings.swift` (EN/KO parity with Android `values/strings.xml` + `values-ko/strings.xml`, checked by `tools/logic_test.py`).
- **Masters Emerald & Gold HUD theme** (`Theme.swift`): `#0D3326` / `#134A38` emerald, `#D8B86A` brushed gold, `#F8F7F2` chalk readouts, `#E23B33` flag red; vector hero drawn in a SwiftUI `Canvas` (golf green + red flagstick + gold reticle).
- **Disclaimer**: photo estimates are approximate and not tournament-legal; slope is a rough estimate only.
- **AdMob banner** (`Ads.swift`, `BannerAdContainer`): live IDs from `pub-2947983745736162` — `AdMobIDs.appID = "ca-app-pub-2947983745736162~8345465549"` (AdMob app "PinRange iOS") and `AdMobIDs.bannerUnitID = "ca-app-pub-2947983745736162/6093184213"` ("PinRange iOS Banner"); `Info.plist` `GADApplicationIdentifier` = `ca-app-pub-2947983745736162~8345465549`.

## Files

```
pinrange-ios-repo/
  project.yml                      → XcodeGen spec (com.hosungna.pinrange, iOS 16.0, Team LK6D22CWRJ, GoogleMobileAds SPM)
  PinRange.xcodeproj/              → committed generated project (project.pbxproj + shared scheme PinRange; built by tools/make_xcodeproj.py)
  codemagic.yaml                   → ios-release (→ TestFlight) + ios-simulator-build (compile check); APP_STORE_APPLE_ID = 6854462128 ("PinRange - Flagstick Yardage")
  tools/make_xcodeproj.py          → regenerates PinRange.xcodeproj from the PinRange/ folder
  LICENSE (proprietary © 2026 Hosung Na), .gitignore, README.md
  PinRange/
    PinRangeApp.swift              → @main; starts AdsManager (ATT → MobileAds.shared.start()), dark scheme
    AppModel.swift                 → ObservableObject state + actions (settings, log, capture/upload → Shot, save log/calibration, undo)
    Models.swift                   → Lang, Units, BagClub, LensChoice, AppSettings, Shot, CalibRequest, LogEntry, MarkerOutcome, Notice
    Logic.swift                    → FOV/focal math, pinhole distance, uncertainty range, slope/plays-like, calibration, club suggestion, units, formatting + Store (UserDefaults JSON)
    Strings.swift                  → every label in EN/KO (struct Strings)
    Theme.swift                    → Palette.pin + Color(hex:)
    PhotoStore.swift               → Documents/photos JPEG store (1600 px, orientation-normalized), thumbnails
    ExifFov.swift                  → EXIF focal length → FOV (CGImageSource)
    Ads.swift                      → AdMob IDs (PinRange iOS) + ATT + BannerAdView / BannerAdContainer
    CameraView.swift               → FlagstickCameraViewController (AVCaptureSession + photo output + CoreMotion pitch + videoFieldOfView) + CameraScreen
    MarkerView.swift               → MarkerScreenView (zoom/pan/drag markers, loupe, D-pad, lens chips, result card, slope slider, flag height) + FlagHeightSheet + CustomFocalSheet
    ContentView.swift              → Home (top bar, notice, HeroView canvas, headline, how-it-works, settings card, log, disclaimer, bottom action buttons + undo + banner) + BagSheet + CalibrationSheet
    Info.plist                     → display name "PinRange", GADApplicationIdentifier ca-app-pub-2947983745736162~8345465549, camera/photo/motion/ATT strings, 50 SKAdNetworkItems
    Assets.xcassets/AppIcon.appiconset/AppIcon.png   → 1024×1024, no alpha
```

## Validation done locally (2026-12-30)

- All 12 Swift files parse with **tree-sitter-swift: 0 syntax errors** (checked by `pinrange-repo/tools/logic_test.py` section 11).
- `project.pbxproj` structure check: braces/parens balanced, every 24-hex object ID referenced is defined and vice versa, all 12 Swift files in Sources, `Assets.xcassets` in Resources, scheme target ID matches.
- `Strings.swift` carries every EN and KO string chunk from the Android `strings.xml` files (parity checked by the test suite).
- No Swift compiler is available in this Linux workspace, so the first real Xcode build is exercised by Codemagic `ios-simulator-build`.
- The math in `Logic.swift` is a line-for-line mirror of the Kotlin/Python versions verified by `pinrange-repo/tools/logic_test.py`.

## Build / CI

- `project.yml` is an XcodeGen spec; the generated `PinRange.xcodeproj` is committed (same approach as `caloriecalc-ios-repo`).
- Codemagic: `ios-simulator-build` (compile check, no signing) and `ios-release` (uses the `pickle-golfhandicap-ci` App Store Connect integration + `xcode-project` signing; `APP_STORE_APPLE_ID` = `6854462128` (App Store Connect app "PinRange - Flagstick Yardage")).

## Next steps once the browser is free

1. ~~AdMob~~ DONE: iOS app `PinRange iOS` + banner `PinRange iOS Banner` created under `hosungna.cpa@gmail.com` / `pub-2947983745736162`; live IDs wired into `Ads.swift` and `PinRange/Info.plist`.
2. Push `pinrange-ios-repo/` → GitHub `hosungna/PinRange-iOS`.
3. App Store Connect: create the PinRange app record (`com.hosungna.pinrange`), put its Apple ID into `codemagic.yaml`, run `ios-simulator-build` first, then `ios-release` → TestFlight.
