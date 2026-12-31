import SwiftUI
import UIKit

/// App state + actions: settings (language, units, flag height, bag, calibration), estimate log,
/// camera/upload flow into the marker screen, calibration save, undo.
/// Mirrors the Android PinRangeApp state holder.
final class AppModel: ObservableObject {
    @Published var settings: AppSettings
    @Published var log: [LogEntry]
    @Published var notice: Notice?
    @Published var activeShot: Shot?
    @Published var calibMode: CalibRequest?
    @Published var showCamera = false
    @Published var showPicker = false
    @Published var showFlagSheet = false
    @Published var showBagSheet = false
    @Published var showCalSheet = false
    @Published var lastDeleted: LogEntry?

    private var undoTimer: DispatchWorkItem?

    init() {
        settings = Store.loadSettings()
        log = Store.loadLog()
    }

    // MARK: Settings

    func persistSettings(_ s: AppSettings) {
        settings = s
        Store.saveSettings(s)
    }

    func setLang(_ lang: Lang) {
        var s = settings
        s.lang = lang
        persistSettings(s)
    }

    func setUnits(_ units: Units) {
        var s = settings
        s.units = units
        persistSettings(s)
    }

    func setFlagHeight(_ m: Double) {
        var s = settings
        s.flagHeightM = m
        persistSettings(s)
    }

    func setBag(_ bag: [BagClub]) {
        var s = settings
        s.bag = bag
        persistSettings(s)
    }

    // MARK: Log mutations

    private func persistLog() { Store.saveLog(log) }

    private func newID() -> String {
        "e\(Int(Date().timeIntervalSince1970 * 1000))-\(Int.random(in: 1000...9999))"
    }

    func deleteEntry(_ e: LogEntry) {
        if let prev = lastDeleted, prev.id != e.id { PhotoStore.delete(prev.photoFile) }
        log.removeAll { $0.id == e.id }
        persistLog()
        lastDeleted = e
        undoTimer?.cancel()
        let task = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if let pending = self.lastDeleted { PhotoStore.delete(pending.photoFile) }
            self.lastDeleted = nil
        }
        undoTimer = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: task)
    }

    func undoDelete() {
        undoTimer?.cancel()
        if let d = lastDeleted, !log.contains(where: { $0.id == d.id }) {
            log.insert(d, at: 0)
            persistLog()
        }
        lastDeleted = nil
    }

    // MARK: Capture / upload → Shot

    /// Camera capture: the controller reports the wide-axis FOV and the gravity pitch at the shutter.
    func handleCameraCapture(_ image: UIImage, longVfovDeg: Double, pitchDeg: Double) {
        showCamera = false
        let id = "p\(Int(Date().timeIntervalSince1970 * 1000))"
        guard let file = PhotoStore.save(image, id: id, maxSide: 1600),
              let stored = PhotoStore.load(file) else {
            notice = .photoError
            calibMode = nil
            return
        }
        let px = PhotoStore.pixelSize(stored)
        let base = Logic.verticalVfovForImage(longVfovDeg, imageW: Int(px.width), imageH: Int(px.height))
        activeShot = Shot(
            image: stored, photoFile: file, baseVfovDeg: base, autoLensKey: "1x",
            capturedPitchDeg: pitchDeg, fromCamera: true, autoFov: true
        )
    }

    /// Uploaded photo data (from PhotosPicker): EXIF focal → long-axis FOV, else the 70° default.
    func handleUpload(data: Data) {
        guard let raw = UIImage(data: data) else {
            notice = .photoError
            calibMode = nil
            return
        }
        let longVfov = ExifFov.longVfovDeg(data: data)
        let id = "p\(Int(Date().timeIntervalSince1970 * 1000))"
        guard let file = PhotoStore.save(raw, id: id, maxSide: 1600),
              let stored = PhotoStore.load(file) else {
            notice = .photoError
            calibMode = nil
            return
        }
        let px = PhotoStore.pixelSize(stored)
        let lf = longVfov ?? Logic.defaultLongVfovDeg
        let base = Logic.verticalVfovForImage(lf, imageW: Int(px.width), imageH: Int(px.height))
        activeShot = Shot(
            image: stored, photoFile: file, baseVfovDeg: base, autoLensKey: "1x",
            capturedPitchDeg: 0, fromCamera: false, autoFov: longVfov != nil
        )
    }

    func saveOutcome(_ o: MarkerOutcome) {
        guard let shot = activeShot else { return }
        let entry = LogEntry(
            id: newID(), createdAt: Date().timeIntervalSince1970 * 1000, dateKey: Logic.todayKey(),
            straightM: o.straightM, lowM: o.lowM, highM: o.highM, playsLikeM: o.playsLikeM,
            slopeDeg: o.slopeDeg, slopeEnabled: o.slopeEnabled,
            lensKey: o.lensKey, vfovDeg: o.vfovDeg, club: o.club,
            flagHeightM: o.flagHeightM, markerPx: o.markerPx, imageHeightPx: o.imageHeightPx,
            photoFile: shot.photoFile
        )
        log.insert(entry, at: 0)
        persistLog()
        activeShot = nil
        calibMode = nil
        notice = nil
    }

    func closeMarker() {
        PhotoStore.delete(activeShot?.photoFile)
        activeShot = nil
        calibMode = nil
    }

    func saveCalibration(lensKey: String, factor: Double, knownM: Double) {
        let rounded = Logic.roundTo(factor, decimals: 4)
        var s = settings
        s.calibration[lensKey] = rounded
        s.lastLensKey = lensKey
        persistSettings(s)
        PhotoStore.delete(activeShot?.photoFile)
        activeShot = nil
        calibMode = nil
        notice = .calSaved(lens: lensLabel(lensKey), factor: Logic.fmtFactor(rounded))
    }

    /// Calibration wizard → next shot (camera cover, or the system photo picker) is a calibration shot.
    /// The short delay lets the wizard sheet finish dismissing before the camera / picker presents.
    func startCalibration(knownM: Double, lensKey: String, useCamera: Bool) {
        showCalSheet = false
        calibMode = CalibRequest(knownM: knownM, lensKey: lensKey)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self = self else { return }
            if useCamera {
                self.showCamera = true
            } else {
                self.showPicker = true
            }
        }
    }
}
