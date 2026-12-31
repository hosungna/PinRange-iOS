import Foundation

/// Pure PinRange math — distance from a photo, honest uncertainty range, slope "Plays Like",
/// calibration, club suggestion, unit conversion, formatting and persistence.
/// Mirrors the Android Logic.kt and tools/logic_test.py 1:1 — keep all three in sync.
enum Logic {

    // ── Constants ────────────────────────────────────────────────────────────
    static let yardsPerMeter = 1.0936133
    static let metersPerYard = 0.9144
    static let feetPerMeter = 3.2808399

    /// Default flagstick height: 7.0 ft = 2.1336 m (displays "7.0 ft" / "2.13 m").
    static let defaultFlagHeightM = 2.1336
    static let minFlagM = 1.5
    static let maxFlagM = 3.7

    /// Typical phone main-camera vertical FOV (portrait, long axis) when no lens data exists.
    static let defaultLongVfovDeg = 70.0
    /// Typical phone main camera sensor long side (mm) for physical focal-length fallback.
    static let defaultSensorLongMm = 7.0
    /// 4:3 sensor: half of the long side for a 43.27 mm (35mm-format) diagonal = 17.31 mm.
    static let focal35HalfLongMm = 17.31
    /// 4:3 sensor short side / long side.
    static let aspectShortOverLong = 0.75
    static let minCustomFocal35 = 8.0
    static let maxCustomFocal35 = 300.0

    /// Each marker end can be off by about ±1 px → the span can change by ±2 px.
    static let tapErrorPx = 1.0
    /// Relative lens/FOV uncertainty: ±3% uncalibrated, ±1.5% once the lens is calibrated.
    static let fovErrorBase = 0.03
    static let fovErrorCalibrated = 0.015
    /// Past 120 yd the range widens by an extra 4% per further 120 yd.
    static let longRangeYd = 120.0
    static let longRangeExtra = 0.04

    /// Plays Like: horizontal distance + 1.0 × elevation gain uphill / 0.7 × loss downhill.
    static let uphillFactor = 1.0
    static let downhillFactor = 0.7
    /// Slope is clamped to ±20°; the in-app slider spans ±15°.
    static let maxSlopeDeg = 20.0
    static let sliderSlopeDeg = 15.0

    static let minMarkerPx = 2.0
    static let minCal = 0.5
    static let maxCal = 2.0
    static let minCalDistanceM = 9.0
    static let maxCalDistanceM = 370.0
    static let maxBagDistance = 400.0

    /// Default bag (carry distances in yards, Driver → LW).
    static let defaultBag: [BagClub] = [
        BagClub(code: "DR", carryYd: 230), BagClub(code: "3W", carryYd: 210),
        BagClub(code: "5W", carryYd: 195), BagClub(code: "4i", carryYd: 175),
        BagClub(code: "5i", carryYd: 165), BagClub(code: "6i", carryYd: 155),
        BagClub(code: "7i", carryYd: 145), BagClub(code: "8i", carryYd: 135),
        BagClub(code: "9i", carryYd: 125), BagClub(code: "PW", carryYd: 115),
        BagClub(code: "GW", carryYd: 100), BagClub(code: "SW", carryYd: 80),
        BagClub(code: "LW", carryYd: 60)
    ]

    // ── FOV / focal length ───────────────────────────────────────────────────

    /// Vertical FOV (deg) for a sensor dimension `sensorAxisMm` along the photo's vertical axis.
    static func vfovFromFocal(sensorAxisMm: Double, focalMm: Double) -> Double {
        if sensorAxisMm <= 0 || focalMm <= 0 { return defaultLongVfovDeg }
        return 2.0 * atan(sensorAxisMm / (2.0 * focalMm)) * 180.0 / .pi
    }

    /// Long-axis FOV (deg) from a 35mm-equivalent focal length (4:3 phone sensor, portrait axis).
    static func vfovFromFocal35(_ focal35Mm: Double) -> Double {
        if focal35Mm <= 0 { return defaultLongVfovDeg }
        return 2.0 * atan(focal35HalfLongMm / focal35Mm) * 180.0 / .pi
    }

    /// Short-axis (landscape vertical) FOV from the long-axis FOV on a 4:3 sensor.
    static func vfovShortFromLong(_ longVfovDeg: Double) -> Double {
        let half = tan(longVfovDeg * .pi / 360.0) * aspectShortOverLong
        return 2.0 * atan(half) * 180.0 / .pi
    }

    /// The photo's vertical-axis FOV: portrait images use the long axis, landscape images the short.
    static func verticalVfovForImage(_ longVfovDeg: Double, imageW: Int, imageH: Int) -> Double {
        return imageH >= imageW ? longVfovDeg : vfovShortFromLong(longVfovDeg)
    }

    /// Vertical FOV for a custom 35mm-equivalent focal length, oriented to the photo's shape.
    static func verticalVfovFromFocal35(_ focal35Mm: Double, imageW: Int, imageH: Int) -> Double {
        return verticalVfovForImage(vfovFromFocal35(focal35Mm), imageW: imageW, imageH: imageH)
    }

    /// Lens chip zoom factor (0.5× ultra-wide … 5× tele) applied to the 1× vertical FOV.
    static func vfovForZoom(_ baseVfovDeg: Double, zoom: Double) -> Double {
        if zoom <= 0 { return baseVfovDeg }
        let half = tan(baseVfovDeg * .pi / 360.0) / zoom
        return 2.0 * atan(half) * 180.0 / .pi
    }

    /// Pinhole focal length in pixels for an image of `imageHeightPx` and vertical FOV `vfovDeg`.
    static func focalPx(imageHeightPx: Int, vfovDeg: Double) -> Double {
        return (Double(imageHeightPx) / 2.0) / tan(vfovDeg * .pi / 360.0)
    }

    // ── Distance ─────────────────────────────────────────────────────────────

    /// Pinhole distance: d = H · f_px / p. Returns metres, or nil for unusable inputs.
    static func rawDistanceM(markerPx: Double, imageHeightPx: Int, vfovDeg: Double, flagHeightM: Double) -> Double? {
        if markerPx < minMarkerPx || imageHeightPx <= 0 || vfovDeg <= 0 || flagHeightM <= 0 { return nil }
        return flagHeightM * focalPx(imageHeightPx: imageHeightPx, vfovDeg: vfovDeg) / markerPx
    }

    static func clampCal(_ factor: Double) -> Double { min(max(factor, minCal), maxCal) }

    /// Calibrated straight-line distance in metres: raw distance × per-lens scale factor.
    static func straightDistanceM(
        markerPx: Double, imageHeightPx: Int, vfovDeg: Double, flagHeightM: Double, calFactor: Double
    ) -> Double? {
        guard let raw = rawDistanceM(markerPx: markerPx, imageHeightPx: imageHeightPx, vfovDeg: vfovDeg, flagHeightM: flagHeightM) else {
            return nil
        }
        return raw * clampCal(calFactor)
    }

    /// Honest uncertainty range (low, high) in metres around the calibrated straight distance.
    static func uncertaintyRangeM(
        markerPx: Double, imageHeightPx: Int, vfovDeg: Double, flagHeightM: Double,
        calFactor: Double, calibrated: Bool
    ) -> (low: Double, high: Double)? {
        guard let mid = straightDistanceM(
            markerPx: markerPx, imageHeightPx: imageHeightPx, vfovDeg: vfovDeg,
            flagHeightM: flagHeightM, calFactor: calFactor
        ) else { return nil }
        let cal = clampCal(calFactor)
        let fovErr = calibrated ? fovErrorCalibrated : fovErrorBase
        let pClose = markerPx + 2.0 * tapErrorPx
        let pFar = max(minMarkerPx, markerPx - 2.0 * tapErrorPx)
        // A wider true FOV (or a longer span) puts the flag closer; a narrower FOV (or shorter span) farther.
        let dClose = flagHeightM * focalPx(imageHeightPx: imageHeightPx, vfovDeg: vfovDeg * (1.0 + fovErr)) / pClose * cal
        let dFar = flagHeightM * focalPx(imageHeightPx: imageHeightPx, vfovDeg: vfovDeg * (1.0 - fovErr)) / pFar * cal
        let dYards = mToYd(mid)
        let extra = max(0.0, dYards - longRangeYd) / longRangeYd * longRangeExtra
        let low = min(dClose * (1.0 - extra), mid)
        let high = max(dFar * (1.0 + extra), mid)
        return (low, high)
    }

    // ── Slope / Plays Like ───────────────────────────────────────────────────

    static func clampSlope(_ deg: Double) -> Double { min(max(deg, -maxSlopeDeg), maxSlopeDeg) }

    /// Camera elevation above horizontal from an accelerometer reading (m/s², includes gravity):
    /// pitch = atan2(−az, ay). + = camera aiming uphill.
    static func pitchFromAccel(ax: Double, ay: Double, az: Double) -> Double {
        if abs(ay) < 1e-6 && abs(az) < 1e-6 { return 0 }
        return clampSlope(atan2(-az, ay) * 180.0 / .pi)
    }

    /// Same pitch from a CoreMotion gravity vector: pitch = atan2(gz, −gy). + = uphill.
    static func pitchFromGravity(gx: Double, gy: Double, gz: Double) -> Double {
        if abs(gy) < 1e-6 && abs(gz) < 1e-6 { return 0 }
        return clampSlope(atan2(gz, -gy) * 180.0 / .pi)
    }

    /// Horizontal distance d_h = d·cos θ and signed elevation change Δh = d·sin θ (metres).
    static func slopeComponents(distanceM: Double, slopeDeg: Double) -> (horizontal: Double, deltaH: Double) {
        let th = clampSlope(slopeDeg) * .pi / 180.0
        return (distanceM * cos(th), distanceM * sin(th))
    }

    /// Simple golf Plays Like estimate: d_h + Δh·1.0 uphill / d_h + Δh·0.7 downhill.
    static func playsLikeM(distanceM: Double, slopeDeg: Double) -> Double {
        let c = slopeComponents(distanceM: distanceM, slopeDeg: slopeDeg)
        let factor = c.deltaH >= 0 ? uphillFactor : downhillFactor
        return c.horizontal + c.deltaH * factor
    }

    // ── Calibration ──────────────────────────────────────────────────────────

    /// Scale factor for a lens from a known-distance calibration: known / raw.
    static func calibrationFactor(rawM: Double?, knownM: Double) -> Double? {
        guard let raw = rawM, raw > 0, knownM > 0 else { return nil }
        return clampCal(knownM / raw)
    }

    // ── Units & formatting ───────────────────────────────────────────────────

    static func mToYd(_ m: Double) -> Double { m * yardsPerMeter }
    static func ydToM(_ y: Double) -> Double { y / yardsPerMeter }
    static func mToFt(_ m: Double) -> Double { m * feetPerMeter }
    static func ftToM(_ ft: Double) -> Double { ft / feetPerMeter }

    static func roundInt(_ x: Double) -> Int { Int(x.rounded()) }

    static func roundTo(_ x: Double, decimals: Int) -> Double {
        var f = 1.0
        for _ in 0..<decimals { f *= 10.0 }
        return (x * f).rounded() / f
    }

    static func snapHalf(_ v: Double) -> Double { (v * 2.0).rounded() / 2.0 }

    static func unitLabel(_ units: Units) -> String { units == .YD ? "yds" : "m" }
    static func flagUnitLabel(_ units: Units) -> String { units == .YD ? "ft" : "m" }

    /// Distance value rounded to whole yds or m, no unit suffix.
    static func formatDistNum(_ m: Double, units: Units) -> String {
        String(roundInt(units == .YD ? mToYd(m) : m))
    }

    /// "125 yds" / "114 m".
    static func formatDist(_ m: Double, units: Units) -> String {
        formatDistNum(m, units: units) + " " + unitLabel(units)
    }

    /// "118–132" (or a single value when both ends round equal) — unit shown separately in the HUD.
    static func formatRangeVal(lowM: Double, highM: Double, units: Units) -> String {
        let lo = roundInt(units == .YD ? mToYd(lowM) : lowM)
        let hi = roundInt(units == .YD ? mToYd(highM) : highM)
        return lo >= hi ? String(hi) : "\(lo)–\(hi)"
    }

    static func formatRange(lowM: Double, highM: Double, units: Units) -> String {
        formatRangeVal(lowM: lowM, highM: highM, units: units) + " " + unitLabel(units)
    }

    private static func posix(_ format: String, _ v: Double) -> String {
        String(format: format, locale: Locale(identifier: "en_US_POSIX"), v)
    }

    /// Flagstick height text: "7.0 ft" (imperial) / "2.13 m" (metric).
    static func flagHeightText(_ flagM: Double, units: Units) -> String {
        if units == .YD {
            return posix("%.1f", mToFt(flagM)) + " ft"
        }
        return posix("%.3g", flagM) + " m"
    }

    /// Value typed in the flag-height dialog (in the current unit) → metres, clamped.
    static func flagHeightFromInput(_ value: Double, units: Units) -> Double {
        let m = units == .YD ? ftToM(value) : value
        return min(max(m, minFlagM), maxFlagM)
    }

    /// Value shown in the flag-height dialog input (in the current unit).
    static func flagHeightInputValue(_ flagM: Double, units: Units) -> Double {
        roundTo(units == .YD ? mToFt(flagM) : flagM, decimals: 2)
    }

    /// Simple slope number for labels: "4.0" (absolute value, one decimal).
    static func fmtSlope(_ deg: Double) -> String { posix("%.1f", abs(deg)) }

    /// FOV with one decimal: "70.0".
    static func fmtFov(_ vfovDeg: Double) -> String { posix("%.1f", vfovDeg) }

    /// Calibration factor with three decimals: "1.034".
    static func fmtFactor(_ factor: Double) -> String { posix("%.3f", factor) }

    /// Compact number for dialog inputs: "7" / "7.5" / "2.13".
    static func trimNum(_ v: Double) -> String {
        if abs(v - Double(roundInt(v))) < 0.005 { return String(roundInt(v)) }
        var s = posix("%.2f", v)
        while s.contains(".") && s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    /// Club carry distance in the current unit, whole number.
    static func bagDisplayValue(_ carryYd: Double, units: Units) -> Int {
        roundInt(units == .YD ? carryYd : carryYd * metersPerYard)
    }

    /// Right-hand side of the bag dialog → canonical yards.
    static func bagValueFromInput(_ value: Double, units: Units) -> Double {
        let yd = units == .YD ? value : value / metersPerYard
        return roundTo(min(max(yd, 0), maxBagDistance), decimals: 1)
    }

    // ── Club suggestion ──────────────────────────────────────────────────────

    /// Up to two clubs nearest the target distance (metres), e.g. ["PW", "9i"].
    static func suggestClubs(targetM: Double, bag: [BagClub]) -> [String] {
        if bag.isEmpty || targetM <= 0 { return [] }
        let usable = bag.filter { $0.carryYd > 0 }
        if usable.isEmpty { return [] }
        let t = mToYd(targetM)
        // Nearest first; on a tie prefer the longer club (deterministic across platforms).
        let ordered = usable.sorted { a, b in
            let da = abs(a.carryYd - t)
            let db = abs(b.carryYd - t)
            if da != db { return da < db }
            return a.carryYd > b.carryYd
        }
        let best = ordered[0]
        var out = [best.code]
        if ordered.count > 1 {
            let second = ordered[1]
            let d1 = abs(best.carryYd - t)
            let d2 = abs(second.carryYd - t)
            if d2 <= d1 + 5.0 && d2 <= 20.0 { out.append(second.code) }
        }
        return out
    }

    // ── Dates ────────────────────────────────────────────────────────────────

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }()

    static func todayKey(_ date: Date = Date()) -> String { keyFormatter.string(from: date) }

    static func formatStamp(_ ms: Double, lang: Lang) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: lang == .KO ? "ko_KR" : "en_US")
        f.dateFormat = lang == .KO ? "M월 d일 a h:mm" : "MMM d, h:mm a"
        return f.string(from: Date(timeIntervalSince1970: ms / 1000.0))
    }

    // ── Defaults ─────────────────────────────────────────────────────────────

    static func defaultSettings(lang: Lang) -> AppSettings {
        AppSettings(
            lang: lang, units: .YD, flagHeightM: defaultFlagHeightM,
            bag: defaultBag, calibration: [:], lastLensKey: "1x"
        )
    }
}

/// UserDefaults JSON persistence (settings + estimate log), surviving launches.
enum Store {
    private static let settingsKey = "pinrange_settings_v1"
    private static let logKey = "pinrange_log_v1"

    static func loadSettings() -> AppSettings {
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let s = try? JSONDecoder().decode(AppSettings.self, from: data) {
            var out = s
            out.flagHeightM = min(max(s.flagHeightM, Logic.minFlagM), Logic.maxFlagM)
            if out.bag.isEmpty { out.bag = Logic.defaultBag }
            for (k, v) in out.calibration { out.calibration[k] = Logic.clampCal(v) }
            return out
        }
        let sys = Locale.preferredLanguages.first ?? "en"
        return Logic.defaultSettings(lang: sys.hasPrefix("ko") ? .KO : .EN)
    }

    static func saveSettings(_ s: AppSettings) {
        if let data = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    static func loadLog() -> [LogEntry] {
        if let data = UserDefaults.standard.data(forKey: logKey),
           let list = try? JSONDecoder().decode([LogEntry].self, from: data) {
            return list
        }
        return []
    }

    static func saveLog(_ list: [LogEntry]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: logKey)
        }
    }
}
