import SwiftUI
import UIKit
import PhotosUI

// MARK: - Root

struct ContentView: View {
    @StateObject private var model = AppModel()
    @State private var pickerItem: PhotosPickerItem?
    private let pal: Palette = .pin

    private var s: Strings { Strings(lang: model.settings.lang) }

    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            if model.showCamera {
                CameraScreen(
                    s: s,
                    onClose: {
                        model.showCamera = false
                        if model.calibMode != nil { model.calibMode = nil }
                    },
                    onCapture: { image, vfov, pitch in
                        model.handleCameraCapture(image, longVfovDeg: vfov, pitchDeg: pitch)
                    }
                )
            } else {
                home
            }
        }
        .fullScreenCover(item: $model.activeShot) { shot in
            MarkerScreenView(
                shot: shot,
                settings: model.settings,
                calib: model.calibMode,
                s: s,
                onClose: { model.closeMarker() },
                onSaveLog: { o in model.saveOutcome(o) },
                onSaveCalibration: { lensKey, factor, knownM in
                    model.saveCalibration(lensKey: lensKey, factor: factor, knownM: knownM)
                }
            )
        }
        .photosPicker(isPresented: $model.showPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { item in
            guard let item = item else {
                if model.calibMode != nil { model.calibMode = nil }
                return
            }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await MainActor.run { model.handleUpload(data: data) }
                } else {
                    await MainActor.run {
                        model.notice = .photoError
                        model.calibMode = nil
                    }
                }
                await MainActor.run { pickerItem = nil }
            }
        }
        .sheet(isPresented: $model.showFlagSheet) {
            FlagHeightSheet(units: model.settings.units, s: s, flagM: model.settings.flagHeightM) { m in
                model.setFlagHeight(m)
            }
        }
        .sheet(isPresented: $model.showBagSheet) {
            BagSheet(units: model.settings.units, s: s, bag: model.settings.bag) { b in
                model.setBag(b)
            }
        }
        .sheet(isPresented: $model.showCalSheet) {
            CalibrationSheet(
                units: model.settings.units, s: s,
                lastLensKey: model.settings.lastLensKey,
                calibration: model.settings.calibration
            ) { knownM, lensKey, useCamera in
                model.startCalibration(knownM: knownM, lensKey: lensKey, useCamera: useCamera)
            }
        }
    }

    // MARK: Home

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                topBar
                if let n = model.notice { noticeBanner(n) }
                HeroView(s: s, units: model.settings.units).padding(.top, 10)
                headline
                howCard
                settingsCard
                logSection
                disclaimer
            }
            .padding(.horizontal, 16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Canvas { ctx, size in
                    let w = size.width
                    let h = size.height
                    ctx.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: w, height: h)), with: .color(pal.gold.opacity(0.18)))
                    var pole = Path()
                    pole.move(to: CGPoint(x: w * 0.36, y: h * 0.82))
                    pole.addLine(to: CGPoint(x: w * 0.36, y: h * 0.16))
                    ctx.stroke(pole, with: .color(pal.chalk), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    var flag = Path()
                    flag.move(to: CGPoint(x: w * 0.38, y: h * 0.16))
                    flag.addLine(to: CGPoint(x: w * 0.82, y: h * 0.32))
                    flag.addLine(to: CGPoint(x: w * 0.38, y: h * 0.48))
                    flag.closeSubpath()
                    ctx.fill(flag, with: .color(pal.flagRed))
                }
                .frame(width: 20, height: 20)
                Text(s.appName)
                    .font(.system(size: 16, weight: .black))
                    .foregroundColor(pal.chalk)
            }
            Spacer()
            // units pill: yds | m
            HStack(spacing: 0) {
                pill(s.unitYds, active: model.settings.units == .YD) { model.setUnits(.YD) }
                pill(s.unitM, active: model.settings.units == .M) { model.setUnits(.M) }
            }
            .padding(3)
            .background(pal.card)
            .overlay(Capsule().stroke(pal.border, lineWidth: 1))
            .clipShape(Capsule())
            // language pill: KO | EN
            HStack(spacing: 0) {
                pill(s.langKo, active: model.settings.lang == .KO) { model.setLang(.KO) }
                pill(s.langEn, active: model.settings.lang == .EN) { model.setLang(.EN) }
            }
            .padding(3)
            .background(pal.card)
            .overlay(Capsule().stroke(pal.border, lineWidth: 1))
            .clipShape(Capsule())
        }
        .padding(.top, 8)
    }

    private func pill(_ text: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(active ? pal.onGold : pal.muted)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(active ? pal.gold : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func noticeBanner(_ n: Notice) -> some View {
        Button(action: { model.notice = nil }) {
            Text(n.text(s) + "  ✕")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(pal.onGold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(pal.gold)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(s.heroPre)
                    .font(.system(size: 27, weight: .regular, design: .serif))
                    .foregroundColor(pal.chalk)
                Text(s.heroAccent)
                    .font(.system(size: 27, weight: .bold, design: .serif))
                    .foregroundColor(pal.gold)
            }
            Text(s.heroSub)
                .font(.system(size: 13))
                .foregroundColor(pal.muted)
                .lineSpacing(4)
        }
        .padding(.top, 14)
        .padding(.bottom, 14)
    }

    private var howCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(s.howTitle.uppercased())
                .font(.system(size: 11, weight: .black))
                .foregroundColor(pal.gold)
            howRow(1, s.how1)
            howRow(2, s.how2)
            howRow(3, s.how3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(pal.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func howRow(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text("\(n)")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(pal.gold)
                .frame(width: 20, height: 20)
                .background(pal.gold.opacity(0.18))
                .overlay(Circle().stroke(pal.gold, lineWidth: 1))
                .clipShape(Circle())
            Text(text)
                .font(.system(size: 12.5))
                .foregroundColor(pal.chalk)
                .lineSpacing(3)
        }
    }

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(s.settingsTitle.uppercased())
                .font(.system(size: 11, weight: .black))
                .foregroundColor(pal.gold)
                .padding(.bottom, 4)
            settingRow(s.flagHeight, Logic.flagHeightText(model.settings.flagHeightM, units: model.settings.units), gold: true) {
                model.showFlagSheet = true
            }
            settingRow(s.bag, s.bagSub(model.settings.bag.filter { $0.carryYd > 0 }.count), gold: true) {
                model.showBagSheet = true
            }
            settingRow(s.calibrationTitle, calText, gold: !model.settings.calibration.isEmpty) {
                model.showCalSheet = true
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(pal.card)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(pal.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.top, 12)
    }

    private var calText: String {
        let cal = model.settings.calibration
        if cal.isEmpty { return s.calibrationNone }
        let parts = cal.map { entry in s.calibrationFactorFmt(lensLabel(entry.key), Logic.fmtFactor(entry.value)) }
        return parts.joined(separator: "   ")
    }

    private func settingRow(_ title: String, _ value: String, gold: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(pal.chalk)
                Text(value)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(gold ? pal.gold : pal.muted)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text("›")
                    .font(.system(size: 14))
                    .foregroundColor(pal.muted)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(s.logTitle)
                .font(.system(size: 21, weight: .regular, design: .serif))
                .foregroundColor(pal.chalk)
                .padding(.top, 16)
                .padding(.bottom, 6)
            if model.log.isEmpty {
                Text(s.logEmpty)
                    .font(.system(size: 12))
                    .foregroundColor(pal.muted)
                    .lineSpacing(3)
                    .padding(.bottom, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(model.log.enumerated()), id: \.element.id) { idx, e in
                        logRow(e)
                        if idx != model.log.count - 1 {
                            Rectangle().fill(pal.border).frame(height: 1)
                        }
                    }
                }
                .background(pal.card)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(pal.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
        }
    }

    private func logRow(_ e: LogEntry) -> some View {
        HStack(spacing: 10) {
            ZStack {
                if let thumb = PhotoStore.thumbnail(e.photoFile, maxPixel: 160) {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                } else {
                    Text("⛳").font(.system(size: 20))
                }
            }
            .frame(width: 48, height: 48)
            .background(pal.cardDeep)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 1) {
                Text(Logic.formatRange(lowM: e.lowM, highM: e.highM, units: model.settings.units) + "   ·   " + Logic.formatStamp(e.createdAt, lang: model.settings.lang))
                    .font(.system(size: 10.5))
                    .foregroundColor(pal.muted)
                Text(
                    e.slopeEnabled && abs(e.slopeDeg) >= 0.05
                        ? s.logStraightPlays(
                            Logic.formatDist(e.straightM, units: model.settings.units),
                            Logic.formatDist(e.playsLikeM, units: model.settings.units)
                        )
                        : s.logStraightOnly(Logic.formatDist(e.straightM, units: model.settings.units))
                )
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(pal.chalk)
                Text(logMeta(e))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(pal.gold)
            }
            Spacer(minLength: 4)
            Button(action: { model.deleteEntry(e) }) {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(pal.muted)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func logMeta(_ e: LogEntry) -> String {
        var m = s.logMetaLens(lensLabel(e.lensKey), Logic.fmtFov(e.vfovDeg))
        if !e.club.isEmpty { m += " · " + s.logMetaClub(e.club) }
        return m
    }

    private var disclaimer: some View {
        Text(s.disclaimer)
            .font(.system(size: 10.5))
            .foregroundColor(pal.muted)
            .lineSpacing(3)
            .padding(.top, 14)
            .padding(.bottom, 18)
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            if model.lastDeleted != nil {
                HStack {
                    Text(s.deleted)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(pal.chalk)
                    Spacer()
                    Button(action: { model.undoDelete() }) {
                        Text(s.undo)
                            .font(.system(size: 13, weight: .black))
                            .foregroundColor(pal.gold)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(pal.cardDeep)
            }
            VStack(spacing: 8) {
                Button(action: { model.showCamera = true }) {
                    Text(s.takePhoto)
                        .font(.system(size: 17, weight: .black))
                        .foregroundColor(pal.onGold)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(pal.gold)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
                HStack(spacing: 10) {
                    Button(action: { model.showPicker = true }) {
                        Text(s.uploadPhoto)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(pal.gold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(pal.card)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.gold.opacity(0.75), lineWidth: 1.5))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    Button(action: { model.showCalSheet = true }) {
                        Text(s.calibrate)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(pal.gold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(pal.card)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.gold.opacity(0.75), lineWidth: 1.5))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 6)
            .background(pal.bg)
            BannerAdContainer(adUnitID: AdMobIDs.bannerUnitID, background: pal.bg)
        }
        .background { pal.bg.ignoresSafeArea(edges: .bottom) }
    }
}

// MARK: - Hero graphic (golf green + red flagstick + gold HUD reticle)

struct HeroView: View {
    let s: Strings
    let units: Units
    private let pal: Palette = .pin

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Canvas { ctx, size in
                drawHero(&ctx, size: size)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(Logic.formatRangeVal(lowM: Logic.ydToM(118), highM: Logic.ydToM(132), units: units))
                    .font(.system(size: 30, weight: .black))
                    .foregroundColor(pal.chalk)
                Text(Logic.unitLabel(units) + " · " + s.resultEstimateTag)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(pal.gold)
            }
            .padding(14)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(alignment: .topTrailing) {
            Text(s.heroPlaysLike(Logic.formatDist(Logic.ydToM(131), units: units)))
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(pal.goldHi)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(hex: 0x0A2A1F).opacity(0.4))
                .overlay(Capsule().stroke(pal.gold.opacity(0.7), lineWidth: 1))
                .clipShape(Capsule())
                .padding(12)
        }
    }

    private func drawHero(_ ctx: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let bgRect = CGRect(origin: .zero, size: size)
        let bgPath = Path(roundedRect: bgRect, cornerRadius: 22)
        ctx.fill(bgPath, with: .linearGradient(
            Gradient(colors: [Color(hex: 0x1B5C46), Color(hex: 0x0D3326)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: h)
        ))
        // soft radial light top-left
        let glowRect = CGRect(x: w * 0.12 - w * 0.7, y: h * 0.05 - w * 0.7, width: w * 1.4, height: w * 1.4)
        ctx.fill(Path(ellipseIn: glowRect), with: .radialGradient(
            Gradient(colors: [pal.chalk.opacity(0.13), pal.chalk.opacity(0)]),
            center: CGPoint(x: w * 0.12, y: h * 0.05), startRadius: 0, endRadius: w * 0.7
        ))

        // putting green (striped oval)
        let gx = w * 0.68
        let gy = h * 0.92
        let grx = w * 0.52
        let gry = h * 0.42
        let ovalRect = CGRect(x: gx - grx, y: gy - gry, width: grx * 2, height: gry * 2)
        let ovalPath = Path(ellipseIn: ovalRect)
        ctx.fill(ovalPath, with: .color(Color(hex: 0x1E6A52)))
        ctx.drawLayer { layer in
            layer.clip(to: ovalPath)
            let stripe = gry * 0.42
            var y = gy - gry
            var i = 0
            while y < gy + gry {
                if i % 2 == 1 {
                    var stripePath = Path()
                    stripePath.addRect(CGRect(x: gx - grx, y: y, width: grx * 2, height: stripe))
                    layer.fill(stripePath, with: .color(.white.opacity(0.15)))
                }
                y += stripe
                i += 1
            }
        }
        ctx.stroke(ovalPath, with: .color(Color(hex: 0xB9E4CE).opacity(0.5)), lineWidth: 1.5)

        // hole
        let holeX = w * 0.66
        let holeY = h * 0.80
        let holeRect = CGRect(x: holeX - 16, y: holeY - 4.5, width: 32, height: 9)
        ctx.fill(Path(ellipseIn: holeRect), with: .color(Color(hex: 0x04120C)))
        ctx.stroke(Path(ellipseIn: holeRect), with: .color(pal.chalk.opacity(0.35)), lineWidth: 1)

        // gold HUD brackets around the flagstick
        let left = holeX - 34
        let topY = h * 0.10
        let right = holeX + 66
        let bottom = holeY + 8
        let arm: CGFloat = 14
        var brackets = Path()
        brackets.move(to: CGPoint(x: left, y: topY + arm)); brackets.addLine(to: CGPoint(x: left, y: topY)); brackets.addLine(to: CGPoint(x: left + arm, y: topY))
        brackets.move(to: CGPoint(x: right, y: topY + arm)); brackets.addLine(to: CGPoint(x: right, y: topY)); brackets.addLine(to: CGPoint(x: right - arm, y: topY))
        brackets.move(to: CGPoint(x: left, y: bottom - arm)); brackets.addLine(to: CGPoint(x: left, y: bottom)); brackets.addLine(to: CGPoint(x: left + arm, y: bottom))
        brackets.move(to: CGPoint(x: right, y: bottom - arm)); brackets.addLine(to: CGPoint(x: right, y: bottom)); brackets.addLine(to: CGPoint(x: right - arm, y: bottom))
        ctx.stroke(brackets, with: .color(pal.gold), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

        // flagstick pole + red pennant + gold finial
        let poleTop = h * 0.16
        var shadow = Path()
        shadow.move(to: CGPoint(x: holeX + 2, y: holeY))
        shadow.addLine(to: CGPoint(x: holeX + 2, y: poleTop + 2))
        ctx.stroke(shadow, with: .color(.black.opacity(0.33)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        var pole = Path()
        pole.move(to: CGPoint(x: holeX, y: holeY))
        pole.addLine(to: CGPoint(x: holeX, y: poleTop))
        ctx.stroke(pole, with: .color(pal.chalk), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))

        let fw: CGFloat = 52
        let fh: CGFloat = 26
        var pennant = Path()
        pennant.move(to: CGPoint(x: holeX + 1, y: poleTop - 2))
        pennant.addLine(to: CGPoint(x: holeX + fw, y: poleTop + fh * 0.42))
        pennant.addLine(to: CGPoint(x: holeX + 1, y: poleTop + fh))
        pennant.closeSubpath()
        ctx.fill(pennant, with: .color(pal.flagRed))
        ctx.stroke(pennant, with: .color(Color(hex: 0xF5A39B)), lineWidth: 1)
        ctx.fill(Path(ellipseIn: CGRect(x: holeX - 4.5, y: poleTop - 6.5, width: 9, height: 9)), with: .color(pal.goldHi))

        // dashed measurement line beside the pole
        var dash = Path()
        dash.move(to: CGPoint(x: holeX - 18, y: poleTop + 4))
        dash.addLine(to: CGPoint(x: holeX - 18, y: holeY - 2))
        ctx.stroke(dash, with: .color(pal.goldHi.opacity(0.7)),
                   style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [6, 5]))
    }
}

// MARK: - Sheets: bag editor, calibration wizard

struct BagSheet: View {
    let units: Units
    let s: Strings
    let onSave: ([BagClub]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String]
    @State private var invalid = false
    private let pal: Palette = .pin
    private let order: [String] = Logic.defaultBag.map { $0.code }

    init(units: Units, s: Strings, bag: [BagClub], onSave: @escaping ([BagClub]) -> Void) {
        self.units = units
        self.s = s
        self.onSave = onSave
        var d: [String: String] = [:]
        for c in Logic.defaultBag { d[c.code] = String(Logic.bagDisplayValue(c.carryYd, units: units)) }
        for c in bag { d[c.code] = String(Logic.bagDisplayValue(c.carryYd, units: units)) }
        _values = State(initialValue: d)
    }

    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 8) {
                Text(s.bagDialogTitle)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(pal.chalk)
                Text(s.bagDialogHint(Logic.unitLabel(units)))
                    .font(.system(size: 12))
                    .foregroundColor(pal.muted)
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(order, id: \.self) { code in
                            HStack(spacing: 8) {
                                Text(code)
                                    .font(.system(size: 14, weight: .black))
                                    .foregroundColor(pal.chalk)
                                    .frame(width: 40, alignment: .leading)
                                TextField("", text: Binding(
                                    get: { values[code] ?? "" },
                                    set: { values[code] = $0; invalid = false }
                                ))
                                .keyboardType(.numberPad)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(pal.chalk)
                                .padding(8)
                                .background(pal.card)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(pal.border, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                Text(Logic.unitLabel(units))
                                    .font(.system(size: 12))
                                    .foregroundColor(pal.muted)
                                    .frame(width: 30, alignment: .leading)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                if invalid {
                    Text(s.bagInvalid(Logic.unitLabel(units)))
                        .font(.system(size: 12))
                        .foregroundColor(pal.danger)
                }
                HStack(spacing: 8) {
                    Button(action: reset) {
                        Text(s.bagReset)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(pal.muted)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button(action: { dismiss() }) {
                        Text(s.cancel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(pal.muted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    Button(action: save) {
                        Text(s.save)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(pal.onGold)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(pal.gold)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .presentationDetents([.large])
    }

    private func reset() {
        for c in Logic.defaultBag { values[c.code] = String(Logic.bagDisplayValue(c.carryYd, units: units)) }
        invalid = false
    }

    private func save() {
        var out: [BagClub] = []
        for code in order {
            let text = (values[code] ?? "").trimmingCharacters(in: .whitespaces)
            guard let v = Double(text), v >= 0, v <= Logic.maxBagDistance else {
                invalid = true
                return
            }
            out.append(BagClub(code: code, carryYd: Logic.bagValueFromInput(v, units: units)))
        }
        onSave(out)
        dismiss()
    }
}

struct CalibrationSheet: View {
    let units: Units
    let s: Strings
    let calibration: [String: Double]
    let onStart: (Double, String, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var lensKey: String
    @State private var text: String
    @State private var invalid = false
    private let pal: Palette = .pin
    private let zoomLenses = LENS_CHOICES.filter { $0.zoom != nil }

    init(
        units: Units, s: Strings, lastLensKey: String, calibration: [String: Double],
        onStart: @escaping (Double, String, Bool) -> Void
    ) {
        self.units = units
        self.s = s
        self.calibration = calibration
        self.onStart = onStart
        let valid = LENS_CHOICES.contains(where: { $0.key == lastLensKey && $0.zoom != nil })
        _lensKey = State(initialValue: valid ? lastLensKey : "1x")
        _text = State(initialValue: units == .M ? "91" : "100")
    }

    private var existingText: String {
        if calibration.isEmpty { return s.calibrationNone }
        let parts = calibration.map { entry in s.calibrationFactorFmt(lensLabel(entry.key), Logic.fmtFactor(entry.value)) }
        return s.calibrationList(parts.joined(separator: "   "))
    }

    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 10) {
                Text(s.calDialogTitle)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(pal.chalk)
                Text(s.calDialogBody)
                    .font(.system(size: 12))
                    .foregroundColor(pal.muted)
                    .lineSpacing(3)
                Text(s.calDistanceLabel(Logic.unitLabel(units)))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(pal.chalk)
                TextField("", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(pal.chalk)
                    .padding(10)
                    .background(pal.card)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(invalid ? pal.danger : pal.border, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onChange(of: text) { _ in invalid = false }
                Text(s.calLensLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(pal.chalk)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(zoomLenses) { lens in
                            let sel = lensKey == lens.key
                            Button(action: { lensKey = lens.key }) {
                                Text(lens.label)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(sel ? pal.onGold : pal.chalk)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(sel ? pal.gold : pal.cardDeep)
                                    .overlay(Capsule().stroke(sel ? pal.gold : pal.border, lineWidth: 1))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Text(existingText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(calibration.isEmpty ? pal.muted : pal.gold)
                if invalid {
                    Text(s.calInvalid(Logic.unitLabel(units)))
                        .font(.system(size: 12))
                        .foregroundColor(pal.danger)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button(action: { dismiss() }) {
                        Text(s.cancel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(pal.muted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button(action: { start(true) }) {
                        Text(s.takePhoto)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(pal.onGold)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(pal.gold)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button(action: { start(false) }) {
                        Text(s.uploadPhoto)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(pal.gold)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(pal.card)
                            .overlay(Capsule().stroke(pal.gold.opacity(0.75), lineWidth: 1.5))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .presentationDetents([.large])
    }

    private func start(_ useCamera: Bool) {
        guard let v = Double(text.replacingOccurrences(of: ",", with: ".")), v >= 10, v <= 400 else {
            invalid = true
            return
        }
        let knownM = units == .YD ? Logic.ydToM(v) : v
        onStart(knownM, lensKey, useCamera)
    }
}
