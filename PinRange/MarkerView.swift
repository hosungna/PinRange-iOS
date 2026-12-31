import SwiftUI
import UIKit

private enum DragMode: Equatable {
    case pan
    case marker(MarkerKind)
}

/// Precision marker placement over the captured flagstick photo — iOS mirror of MarkerScreen.kt:
///  - pinch-to-zoom + pan, tap to place TOP then BASE, drag either pin
///  - floating zoom loupe above the active pin (never under the thumb)
///  - 1-pixel D-pad nudge with a TOP/BASE toggle in the center
///  - lens chips (0.5×/1×/2×/3×/5× + custom focal) and FOV readout
///  - live result: honest range, straight, plays-like, club suggestion
///  - slope slider (starts at the capture pitch; can be turned off) and flag height
///  - Save to Log, or Save Calibration when `calib` is set
struct MarkerScreenView: View {
    let shot: Shot
    let settings: AppSettings
    let calib: CalibRequest?
    let s: Strings
    let onClose: () -> Void
    let onSaveLog: (MarkerOutcome) -> Void
    let onSaveCalibration: (String, Double, Double) -> Void

    @State private var lensKey: String
    @State private var customFocal35: Double? = nil
    @State private var showCustomSheet = false

    @State private var top: CGPoint? = nil
    @State private var base: CGPoint? = nil
    @State private var active: MarkerKind = .top

    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var pinchStarted = false
    @State private var zoomAtPinchStart: CGFloat = 1
    @State private var dragMode: DragMode? = nil
    @State private var panStart: CGSize = .zero
    @State private var movedDuringDrag = false
    @State private var isDragging = false
    @State private var loupeOn = false
    @State private var loupeToken = 0

    @State private var slopeEnabled = true
    @State private var slopeDeg: Double
    @State private var flagHeightM: Double
    @State private var showFlagSheet = false

    private let pal: Palette = .pin

    init(
        shot: Shot, settings: AppSettings, calib: CalibRequest?, s: Strings,
        onClose: @escaping () -> Void,
        onSaveLog: @escaping (MarkerOutcome) -> Void,
        onSaveCalibration: @escaping (String, Double, Double) -> Void
    ) {
        self.shot = shot
        self.settings = settings
        self.calib = calib
        self.s = s
        self.onClose = onClose
        self.onSaveLog = onSaveLog
        self.onSaveCalibration = onSaveCalibration
        _lensKey = State(initialValue: calib?.lensKey ?? shot.autoLensKey)
        _slopeDeg = State(initialValue: Logic.snapHalf(shot.capturedPitchDeg))
        _flagHeightM = State(initialValue: settings.flagHeightM)
    }

    // ── Image geometry ───────────────────────────────────────────────────────
    private var imgSize: CGSize { PhotoStore.pixelSize(shot.image) }
    private var imgW: CGFloat { max(1, imgSize.width) }
    private var imgH: CGFloat { max(1, imgSize.height) }
    private var imgHeightPx: Int { Int(imgH.rounded()) }

    private func fitScale(_ size: CGSize) -> CGFloat {
        min(size.width / imgW, size.height / imgH)
    }

    private func imgToScr(_ p: CGPoint, _ size: CGSize) -> CGPoint {
        let sc = fitScale(size) * zoom
        return CGPoint(
            x: size.width / 2 + pan.width + (p.x - imgW / 2) * sc,
            y: size.height / 2 + pan.height + (p.y - imgH / 2) * sc
        )
    }

    private func scrToImg(_ p: CGPoint, _ size: CGSize) -> CGPoint {
        let sc = fitScale(size) * zoom
        if sc <= 0 { return CGPoint(x: imgW / 2, y: imgH / 2) }
        return CGPoint(
            x: imgW / 2 + (p.x - size.width / 2 - pan.width) / sc,
            y: imgH / 2 + (p.y - size.height / 2 - pan.height) / sc
        )
    }

    private func clampPan(_ p: CGSize, _ size: CGSize) -> CGSize {
        let sc = fitScale(size) * zoom
        let maxX = max(0, (imgW * sc - size.width) / 2)
        let maxY = max(0, (imgH * sc - size.height) / 2)
        return CGSize(width: min(max(p.width, -maxX), maxX), height: min(max(p.height, -maxY), maxY))
    }

    private func clampToImage(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(max(p.x, 0), imgW - 1), y: min(max(p.y, 0), imgH - 1))
    }

    // ── Derived measurement ──────────────────────────────────────────────────
    private var vfovDeg: Double {
        switch lensKey {
        case "custom":
            if let f = customFocal35 {
                return Logic.verticalVfovFromFocal35(f, imageW: Int(imgW), imageH: Int(imgH))
            }
            return shot.baseVfovDeg
        default:
            let z = LENS_CHOICES.first(where: { $0.key == lensKey })?.zoom ?? 1.0
            return Logic.vfovForZoom(shot.baseVfovDeg, zoom: z)
        }
    }

    private var calFactor: Double { settings.calibration[lensKey] ?? 1.0 }
    private var calibrated: Bool { settings.calibration[lensKey] != nil }

    private var markerPx: Double? {
        guard let t = top, let b = base else { return nil }
        return Double(hypot(t.x - b.x, t.y - b.y))
    }

    private var distM: Double? {
        guard let px = markerPx else { return nil }
        return Logic.straightDistanceM(
            markerPx: px, imageHeightPx: imgHeightPx, vfovDeg: vfovDeg,
            flagHeightM: flagHeightM, calFactor: calFactor
        )
    }

    private var range: (low: Double, high: Double)? {
        guard let px = markerPx else { return nil }
        return Logic.uncertaintyRangeM(
            markerPx: px, imageHeightPx: imgHeightPx, vfovDeg: vfovDeg,
            flagHeightM: flagHeightM, calFactor: calFactor, calibrated: calibrated
        )
    }

    private var slopeEff: Double { slopeEnabled ? slopeDeg : 0.0 }
    private var playsM: Double? {
        guard let d = distM else { return nil }
        return Logic.playsLikeM(distanceM: d, slopeDeg: slopeEff)
    }
    private var clubs: [String] {
        guard let target = slopeEnabled ? playsM : distM else { return [] }
        return Logic.suggestClubs(targetM: target, bag: settings.bag)
    }
    private var showPlays: Bool { slopeEnabled && abs(slopeDeg) >= 0.05 }

    private var hintText: String {
        if top == nil { return s.markerHintTop }
        if base == nil { return s.markerHintBase }
        return s.markerHintAdjust
    }

    // ── Body ─────────────────────────────────────────────────────────────────
    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if let c = calib { calBanner(c) }
                lensChips
                imageArea
                    .padding(.horizontal, 12)
                dpadRow
                resultCard
                slopeSection
                bottomRow
            }
        }
        .sheet(isPresented: $showFlagSheet) {
            FlagHeightSheet(units: settings.units, s: s, flagM: flagHeightM) { v in
                flagHeightM = v
            }
        }
        .sheet(isPresented: $showCustomSheet) {
            CustomFocalSheet(s: s, initial: customFocal35) { f in
                customFocal35 = f
                lensKey = "custom"
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 4) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(pal.chalk)
                    .frame(width: 40, height: 40)
            }
            Text(s.markerTitle)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(pal.chalk)
            Spacer()
            Text(s.lensFov(Logic.fmtFov(vfovDeg)))
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(pal.gold)
                .padding(.trailing, 8)
        }
        .padding(.horizontal, 8)
    }

    private func calBanner(_ c: CalibRequest) -> some View {
        Text(s.calBanner(lensLabel(lensKey), Logic.formatDist(c.knownM, units: settings.units)))
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(pal.onGold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(pal.gold)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
    }

    private var lensChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LENS_CHOICES) { lens in
                    let label: String = {
                        if lens.key == "custom" {
                            if lensKey == "custom", let f = customFocal35 {
                                return String(format: "%.0fmm", locale: Locale(identifier: "en_US_POSIX"), f)
                            }
                            return s.lensCustom
                        }
                        return lens.label
                    }()
                    let sel = lensKey == lens.key
                    Button(action: { selectLens(lens.key) }) {
                        Text(label)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(sel ? pal.onGold : pal.chalk)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(sel ? pal.gold : pal.card)
                            .overlay(Capsule().stroke(sel ? pal.gold : pal.border, lineWidth: 1))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    private func selectLens(_ key: String) {
        if key == "custom" {
            if customFocal35 == nil { showCustomSheet = true } else { lensKey = "custom" }
        } else {
            lensKey = key
        }
    }

    private var imageArea: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Color(hex: 0x0A2A1F)
                Image(uiImage: shot.image)
                    .resizable()
                    .interpolation(.medium)
                    .frame(width: imgW * fitScale(size) * zoom, height: imgH * fitScale(size) * zoom)
                    .position(x: size.width / 2 + pan.width, y: size.height / 2 + pan.height)
                Canvas { context, sz in
                    drawOverlay(&context, size: sz)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .contentShape(Rectangle())
            .gesture(dragGesture(size))
            .simultaneousGesture(magnifyGesture(size))
            .overlay(alignment: .topLeading) {
                Text(hintText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(pal.chalk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.7))
                    .clipShape(Capsule())
                    .padding(8)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topTrailing) {
                if zoom > 1.02 {
                    Button(action: { zoom = 1; pan = .zero }) {
                        Text(s.zoomFit)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(pal.onGold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(pal.gold)
                            .clipShape(Capsule())
                    }
                    .padding(8)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    // ── Canvas overlay: line, pins, loupe ────────────────────────────────────
    private func drawOverlay(_ ctx: inout GraphicsContext, size: CGSize) {
        let sc = fitScale(size) * zoom
        if let t = top, let b = base {
            var line = Path()
            line.move(to: imgToScr(t, size))
            line.addLine(to: imgToScr(b, size))
            ctx.stroke(line, with: .color(pal.gold.opacity(0.85)),
                       style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [10, 7]))
        }
        if let t = top { drawPin(&ctx, at: imgToScr(t, size), kind: .top, isActive: active == .top) }
        if let b = base { drawPin(&ctx, at: imgToScr(b, size), kind: .base, isActive: active == .base) }

        let anchor: CGPoint? = active == .top ? top : base
        if (isDragging || loupeOn), let a = anchor {
            drawLoupe(&ctx, size: size, anchorImg: a, aScr: imgToScr(a, size), sc: sc)
        }
    }

    private func drawPin(_ ctx: inout GraphicsContext, at p: CGPoint, kind: MarkerKind, isActive: Bool) {
        let r: CGFloat = 11
        let ring = kind == .top ? pal.gold : pal.flagRed
        if isActive {
            let halo = CGRect(x: p.x - r - 6, y: p.y - r - 6, width: 2 * (r + 6), height: 2 * (r + 6))
            ctx.stroke(Path(ellipseIn: halo), with: .color(pal.goldHi.opacity(0.9)), lineWidth: 1.5)
            let a = r + 9
            let l: CGFloat = 5
            var ticks = Path()
            ticks.move(to: CGPoint(x: p.x - a, y: p.y - a)); ticks.addLine(to: CGPoint(x: p.x - a + l, y: p.y - a))
            ticks.move(to: CGPoint(x: p.x - a, y: p.y - a)); ticks.addLine(to: CGPoint(x: p.x - a, y: p.y - a + l))
            ticks.move(to: CGPoint(x: p.x + a, y: p.y - a)); ticks.addLine(to: CGPoint(x: p.x + a - l, y: p.y - a))
            ticks.move(to: CGPoint(x: p.x + a, y: p.y - a)); ticks.addLine(to: CGPoint(x: p.x + a, y: p.y - a + l))
            ticks.move(to: CGPoint(x: p.x - a, y: p.y + a)); ticks.addLine(to: CGPoint(x: p.x - a + l, y: p.y + a))
            ticks.move(to: CGPoint(x: p.x - a, y: p.y + a)); ticks.addLine(to: CGPoint(x: p.x - a, y: p.y + a - l))
            ticks.move(to: CGPoint(x: p.x + a, y: p.y + a)); ticks.addLine(to: CGPoint(x: p.x + a - l, y: p.y + a))
            ticks.move(to: CGPoint(x: p.x + a, y: p.y + a)); ticks.addLine(to: CGPoint(x: p.x + a, y: p.y + a - l))
            ctx.stroke(ticks, with: .color(pal.goldHi), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        let haloRect = CGRect(x: p.x - r - 2, y: p.y - r - 2, width: 2 * (r + 2), height: 2 * (r + 2))
        ctx.stroke(Path(ellipseIn: haloRect), with: .color(.black.opacity(0.7)), lineWidth: 5)
        let ringRect = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
        ctx.stroke(Path(ellipseIn: ringRect), with: .color(ring), lineWidth: 3)
        let barY = kind == .top ? p.y : p.y + r * 0.45
        var glyph = Path()
        glyph.move(to: CGPoint(x: p.x - r * 0.5, y: barY))
        glyph.addLine(to: CGPoint(x: p.x + r * 0.5, y: barY))
        if kind == .top {
            glyph.move(to: CGPoint(x: p.x, y: p.y - r * 0.45))
            glyph.addLine(to: CGPoint(x: p.x, y: p.y - r * 0.05))
        }
        ctx.stroke(glyph, with: .color(pal.chalk), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    private func drawLoupe(_ ctx: inout GraphicsContext, size: CGSize, anchorImg: CGPoint, aScr: CGPoint, sc: CGFloat) {
        let lr: CGFloat = 62
        let gap: CGFloat = 94
        let lx = min(max(aScr.x, lr + 6), max(lr + 6, size.width - lr - 6))
        var ly = aScr.y - gap - lr
        if ly < lr + 6 { ly = aScr.y + gap + lr }
        ly = min(max(ly, lr + 6), max(lr + 6, size.height - lr - 6))
        let circleRect = CGRect(x: lx - lr, y: ly - lr, width: lr * 2, height: lr * 2)
        let totalScale = sc * 2.5
        let dest = CGRect(
            x: lx - anchorImg.x * totalScale,
            y: ly - anchorImg.y * totalScale,
            width: imgW * totalScale,
            height: imgH * totalScale
        )
        ctx.drawLayer { layer in
            layer.clip(to: Path(ellipseIn: circleRect))
            layer.fill(Path(ellipseIn: circleRect), with: .color(Color(hex: 0x06170F)))
            layer.draw(Image(uiImage: shot.image), in: dest)
            var cross = Path()
            cross.move(to: CGPoint(x: lx - lr, y: ly)); cross.addLine(to: CGPoint(x: lx - 8, y: ly))
            cross.move(to: CGPoint(x: lx + 8, y: ly)); cross.addLine(to: CGPoint(x: lx + lr, y: ly))
            cross.move(to: CGPoint(x: lx, y: ly - lr)); cross.addLine(to: CGPoint(x: lx, y: ly - 8))
            cross.move(to: CGPoint(x: lx, y: ly + 8)); cross.addLine(to: CGPoint(x: lx, y: ly + lr))
            layer.stroke(cross, with: .color(pal.goldHi.opacity(0.85)), lineWidth: 1)
            let centerRing = CGRect(x: lx - 5, y: ly - 5, width: 10, height: 10)
            layer.stroke(Path(ellipseIn: centerRing), with: .color(pal.gold), lineWidth: 1.8)
        }
        ctx.stroke(Path(ellipseIn: circleRect.insetBy(dx: -2, dy: -2)), with: .color(.black.opacity(0.8)), lineWidth: 5)
        ctx.stroke(Path(ellipseIn: circleRect), with: .color(pal.goldHi), lineWidth: 2.2)
    }

    // ── Gestures ─────────────────────────────────────────────────────────────
    private func hitTest(_ p: CGPoint, _ size: CGSize) -> MarkerKind? {
        guard let t = top, let b = base else { return nil }
        let ts = imgToScr(t, size)
        let bs = imgToScr(b, size)
        let dT = hypot(p.x - ts.x, p.y - ts.y)
        let dB = hypot(p.x - bs.x, p.y - bs.y)
        let hitR: CGFloat = 40
        if dT <= hitR && dT <= dB { return .top }
        if dB <= hitR { return .base }
        return nil
    }

    private func dragGesture(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if pinchStarted { return }
                if dragMode == nil {
                    if let hit = hitTest(value.startLocation, size) {
                        dragMode = .marker(hit)
                        active = hit
                        isDragging = true
                    } else {
                        dragMode = .pan
                        panStart = pan
                    }
                }
                switch dragMode {
                case .marker(let k):
                    let ip = clampToImage(scrToImg(value.location, size))
                    if k == .top { top = ip } else { base = ip }
                    movedDuringDrag = true
                case .pan:
                    let t = value.translation
                    if abs(t.width) > 1 || abs(t.height) > 1 { movedDuringDrag = true }
                    if zoom > 1.001 && movedDuringDrag {
                        pan = clampPan(CGSize(width: panStart.width + t.width, height: panStart.height + t.height), size)
                    }
                case .none:
                    break
                }
            }
            .onEnded { value in
                if pinchStarted {
                    dragMode = nil
                    return
                }
                if dragMode == .pan && !movedDuringDrag {
                    let ip = clampToImage(scrToImg(value.startLocation, size))
                    if top == nil {
                        top = ip
                        active = .top
                    } else if base == nil {
                        base = ip
                        active = .base
                        bumpLoupe()
                    }
                } else if case .marker = dragMode {
                    bumpLoupe()
                }
                dragMode = nil
                isDragging = false
                movedDuringDrag = false
            }
    }

    private func magnifyGesture(_ size: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { v in
                if !pinchStarted {
                    pinchStarted = true
                    zoomAtPinchStart = zoom
                }
                zoom = min(max(zoomAtPinchStart * v, 1), 10)
                if zoom <= 1.001 {
                    zoom = 1
                    pan = .zero
                } else {
                    pan = clampPan(pan, size)
                }
            }
            .onEnded { _ in
                pinchStarted = false
            }
    }

    private func bumpLoupe() {
        loupeOn = true
        loupeToken += 1
        let token = loupeToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if loupeToken == token && !isDragging { loupeOn = false }
        }
    }

    private func nudge(_ dx: CGFloat, _ dy: CGFloat) {
        if active == .top, let t = top {
            top = clampToImage(CGPoint(x: t.x + dx, y: t.y + dy))
        } else if active == .base, let b = base {
            base = clampToImage(CGPoint(x: b.x + dx, y: b.y + dy))
        } else {
            return
        }
        bumpLoupe()
    }

    // ── D-pad ────────────────────────────────────────────────────────────────
    private var dpadRow: some View {
        HStack(spacing: 12) {
            VStack(spacing: 3) {
                dpadButton("↑") { nudge(0, -1) }
                HStack(spacing: 3) {
                    dpadButton("←") { nudge(-1, 0) }
                    Button(action: {
                        active = active == .top ? .base : .top
                        bumpLoupe()
                    }) {
                        Text(active == .top ? s.pinTop : s.pinBase)
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(pal.onGold)
                            .frame(width: 46, height: 32)
                            .background(pal.gold)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    dpadButton("→") { nudge(1, 0) }
                }
                dpadButton("↓") { nudge(0, 1) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(s.nudgeLabel)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(pal.gold)
                Text(markerPx != nil ? s.markerPxFmt(String(Logic.roundInt(markerPx!))) : s.markerNoDistance)
                    .font(.system(size: 12))
                    .foregroundColor(pal.muted)
                Text(s.zoomFmt(Logic.fmtFov(Double(zoom))))
                    .font(.system(size: 11))
                    .foregroundColor(pal.muted)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private func dpadButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(.system(size: 16, weight: .black))
                .foregroundColor(pal.chalk)
                .frame(width: 34, height: 32)
                .background(pal.card)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(pal.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    // ── Result card ──────────────────────────────────────────────────────────
    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let d = distM, let rg = range, let pl = playsM {
                HStack(alignment: .bottom) {
                    Text(Logic.formatRangeVal(lowM: rg.low, highM: rg.high, units: settings.units))
                        .font(.system(size: 42, weight: .black))
                        .foregroundColor(pal.chalk)
                    Text(Logic.unitLabel(settings.units))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(pal.gold)
                        .padding(.bottom, 7)
                    Spacer()
                    Text(s.resultEstimateTag)
                        .font(.system(size: 10))
                        .foregroundColor(pal.muted)
                        .padding(.bottom, 10)
                }
                HStack(spacing: 0) {
                    Text(s.resultStraight(Logic.formatDist(d, units: settings.units)))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(pal.chalk)
                    if showPlays {
                        Text("  ·  ")
                            .font(.system(size: 13))
                            .foregroundColor(pal.muted)
                        Text(s.resultPlaysLike(Logic.formatDist(pl, units: settings.units)))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(pal.gold)
                    }
                }
                Text(clubs.isEmpty ? s.resultClubNone : s.resultClub(clubs.joined(separator: " / ")))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(clubs.isEmpty ? pal.muted : pal.gold)
                Text(
                    s.resultLensLine(
                        lensKey == "custom" ? s.lensCustom : lensLabel(lensKey),
                        Logic.fmtFov(vfovDeg)
                    ) + " · " + (calibrated ? s.resultCalibrated(Logic.fmtFactor(calFactor)) : s.resultUncalibrated)
                )
                .font(.system(size: 11))
                .foregroundColor(pal.muted)
            } else {
                Text(s.markerNoDistance)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(pal.muted)
                    .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(pal.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 16)
    }

    // ── Slope (Plays Like) ───────────────────────────────────────────────────
    private var slopeSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Toggle("", isOn: $slopeEnabled)
                    .labelsHidden()
                    .toggleStyle(SwitchToggleStyle(tint: pal.gold))
                    .scaleEffect(0.85, anchor: .leading)
                    .frame(width: 44, alignment: .leading)
                Text(s.slopeLabel)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(pal.chalk)
                Spacer()
                Text(slopeStatusText)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(slopeEnabled ? pal.gold : pal.muted)
            }
            if slopeEnabled {
                HStack(spacing: 4) {
                    Text("−15°").font(.system(size: 10)).foregroundColor(pal.muted)
                    Slider(value: $slopeDeg, in: -15...15, step: 0.5)
                        .tint(pal.gold)
                    Text("+15°").font(.system(size: 10)).foregroundColor(pal.muted)
                }
                Text(shot.fromCamera ? s.slopeRecorded : s.slopeUploadHint)
                    .font(.system(size: 10))
                    .foregroundColor(pal.muted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    private var slopeStatusText: String {
        if !slopeEnabled { return s.slopeOff }
        if abs(slopeDeg) < 0.25 { return s.slopeLevel }
        if slopeDeg > 0 { return s.slopeUphill(Logic.fmtSlope(slopeDeg)) }
        return s.slopeDownhill(Logic.fmtSlope(slopeDeg))
    }

    // ── Flag height + Save ───────────────────────────────────────────────────
    private var bottomRow: some View {
        HStack {
            Button(action: { showFlagSheet = true }) {
                Text(s.flagHeight + " " + Logic.flagHeightText(flagHeightM, units: settings.units))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(pal.chalk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .overlay(Capsule().stroke(pal.gold.opacity(0.7), lineWidth: 1))
            }
            .buttonStyle(.plain)
            Spacer()
            let canSave = distM != nil && range != nil && playsM != nil && markerPx != nil
            Button(action: saveTapped) {
                Text(calib != nil ? s.calSaveButton : s.saveToLog)
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(canSave ? pal.onGold : pal.muted)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(canSave ? pal.gold : pal.card)
                    .clipShape(Capsule())
            }
            .disabled(!canSave)
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 10)
    }

    private func saveTapped() {
        guard let px = markerPx else { return }
        if let c = calib {
            let raw = Logic.rawDistanceM(markerPx: px, imageHeightPx: imgHeightPx, vfovDeg: vfovDeg, flagHeightM: flagHeightM)
            if let f = Logic.calibrationFactor(rawM: raw, knownM: c.knownM) {
                onSaveCalibration(lensKey, f, c.knownM)
            }
        } else if let d = distM, let rg = range, let pl = playsM {
            onSaveLog(MarkerOutcome(
                straightM: d, lowM: rg.low, highM: rg.high, playsLikeM: pl,
                slopeDeg: slopeEff, slopeEnabled: slopeEnabled,
                lensKey: lensKey, vfovDeg: vfovDeg,
                club: clubs.joined(separator: " / "),
                flagHeightM: flagHeightM, markerPx: px, imageHeightPx: imgHeightPx
            ))
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sheets: flagstick height, custom focal length
// ─────────────────────────────────────────────────────────────────────────────

struct FlagHeightSheet: View {
    let units: Units
    let s: Strings
    let onApply: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var invalid = false
    private let pal: Palette = .pin

    init(units: Units, s: Strings, flagM: Double, onApply: @escaping (Double) -> Void) {
        self.units = units
        self.s = s
        self.onApply = onApply
        _text = State(initialValue: Logic.trimNum(Logic.flagHeightInputValue(flagM, units: units)))
    }

    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Text(s.flagHeightDialogTitle)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(pal.chalk)
                Text(s.flagHeightHint(Logic.flagUnitLabel(units)))
                    .font(.system(size: 13))
                    .foregroundColor(pal.muted)
                TextField("", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(pal.chalk)
                    .padding(12)
                    .background(pal.card)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(invalid ? pal.danger : pal.border, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onChange(of: text) { _ in invalid = false }
                if invalid {
                    Text(s.flagHeightInvalid)
                        .font(.system(size: 12))
                        .foregroundColor(pal.danger)
                }
                Spacer()
                HStack {
                    Spacer()
                    Button(action: { dismiss() }) {
                        Text(s.cancel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(pal.muted)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                    }
                    Button(action: apply) {
                        Text(s.apply)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(pal.onGold)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(pal.gold)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(20)
        }
        .presentationDetents([.medium])
    }

    private func apply() {
        let v = Double(text.replacingOccurrences(of: ",", with: "."))
        let ok: Bool
        if let v = v {
            ok = units == .YD ? (v >= 5.0 && v <= 12.0) : (v >= 1.5 && v <= 3.7)
        } else {
            ok = false
        }
        guard ok, let value = v else {
            invalid = true
            return
        }
        onApply(Logic.flagHeightFromInput(value, units: units))
        dismiss()
    }
}

struct CustomFocalSheet: View {
    let s: Strings
    let onApply: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var invalid = false
    private let pal: Palette = .pin

    init(s: Strings, initial: Double?, onApply: @escaping (Double) -> Void) {
        self.s = s
        self.onApply = onApply
        _text = State(initialValue: initial.map { Logic.trimNum($0) } ?? "26")
    }

    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Text(s.customFocalTitle)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(pal.chalk)
                Text(s.customFocalLabel)
                    .font(.system(size: 13))
                    .foregroundColor(pal.muted)
                TextField("", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(pal.chalk)
                    .padding(12)
                    .background(pal.card)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(invalid ? pal.danger : pal.border, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onChange(of: text) { _ in invalid = false }
                if invalid {
                    Text(s.customFocalInvalid)
                        .font(.system(size: 12))
                        .foregroundColor(pal.danger)
                }
                Spacer()
                HStack {
                    Spacer()
                    Button(action: { dismiss() }) {
                        Text(s.cancel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(pal.muted)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                    }
                    Button(action: apply) {
                        Text(s.apply)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(pal.onGold)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(pal.gold)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(20)
        }
        .presentationDetents([.medium])
    }

    private func apply() {
        guard let v = Double(text.replacingOccurrences(of: ",", with: ".")),
              v >= Logic.minCustomFocal35, v <= Logic.maxCustomFocal35 else {
            invalid = true
            return
        }
        onApply(v)
        dismiss()
    }
}
