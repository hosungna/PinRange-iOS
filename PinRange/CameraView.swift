import SwiftUI
import UIKit
import AVFoundation
import CoreMotion

/// Lets SwiftUI's shutter button reach the AVFoundation view controller.
final class FlagstickCameraController: ObservableObject {
    weak var camera: FlagstickCameraViewController?
    func capture() { camera?.capturePhoto() }
}

/// AVCaptureSession flagstick camera:
///  - live gravity pitch from CoreMotion (pitch = atan2(gz, −gy); + = uphill) for Plays Like
///  - auto FOV from `activeFormat.videoFieldOfView` (main wide camera, long axis)
///  - photo output → (UIImage, longVfovDeg, pitchDeg)
final class FlagstickCameraViewController: UIViewController, AVCapturePhotoCaptureDelegate {
    var onCapture: ((UIImage, Double, Double) -> Void)?
    var onPitch: ((Double) -> Void)?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.hosungna.pinrange.camera")
    private let photoOutput = AVCapturePhotoOutput()
    private let motion = CMMotionManager()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var configured = false
    private var captured = false
    private var longVfovDeg: Double = Logic.defaultLongVfovDeg
    private var pitchDeg: Double = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureIfNeeded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startSession()
        startMotion()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSession()
        motion.stopDeviceMotionUpdates()
    }

    private func configureIfNeeded() {
        guard !configured else { return }
        configured = true
        session.beginConfiguration()
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
           let input = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(input) {
            session.addInput(input)
            // Auto FOV: activeFormat.videoFieldOfView is the wide-axis (landscape horizontal) FOV.
            let fov = Double(device.activeFormat.videoFieldOfView)
            if fov > 5.0 && fov < 170.0 { longVfovDeg = fov }
        }
        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
        session.commitConfiguration()

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer
    }

    private func startMotion() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { [weak self] dm, _ in
            guard let self = self, let g = dm?.gravity else { return }
            let p = Logic.pitchFromGravity(gx: g.x, gy: g.y, gz: g.z)
            self.pitchDeg = p
            self.onPitch?(p)
        }
    }

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func capturePhoto() {
        guard !captured else { return }
        let settings = AVCapturePhotoSettings()
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        captured = true
        onCapture?(image, longVfovDeg, pitchDeg)
    }
}

struct FlagstickCameraPreview: UIViewControllerRepresentable {
    let controller: FlagstickCameraController
    let onCapture: (UIImage, Double, Double) -> Void
    let onPitch: (Double) -> Void

    func makeUIViewController(context: Context) -> FlagstickCameraViewController {
        let vc = FlagstickCameraViewController()
        vc.onCapture = onCapture
        vc.onPitch = onPitch
        controller.camera = vc
        return vc
    }

    func updateUIViewController(_ uiViewController: FlagstickCameraViewController, context: Context) {}
}

/// Full-screen SwiftUI flagstick camera: gold HUD reticle, live slope pill, shutter.
struct CameraScreen: View {
    let s: Strings
    let onClose: () -> Void
    let onCapture: (UIImage, Double, Double) -> Void

    @StateObject private var controller = FlagstickCameraController()
    @State private var status: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var finished = false
    @State private var pitchDeg: Double = 0

    private var pal: Palette { .pin }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if status == .authorized {
                FlagstickCameraPreview(controller: controller, onCapture: { image, vfov, pitch in
                    guard !finished else { return }
                    finished = true
                    onCapture(image, vfov, pitch)
                }, onPitch: { p in
                    pitchDeg = p
                })
                .ignoresSafeArea()

                // Gold HUD reticle
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let boxW = w * 0.62
                    let boxH = h * 0.52
                    let left = (w - boxW) / 2
                    let top = (h - boxH) / 2
                    let right = left + boxW
                    let bottom = top + boxH
                    let arm: CGFloat = w * 0.08
                    Path { p in
                        // TL
                        p.move(to: CGPoint(x: left, y: top + arm)); p.addLine(to: CGPoint(x: left, y: top))
                        p.addLine(to: CGPoint(x: left + arm, y: top))
                        // TR
                        p.move(to: CGPoint(x: right, y: top + arm)); p.addLine(to: CGPoint(x: right, y: top))
                        p.addLine(to: CGPoint(x: right - arm, y: top))
                        // BL
                        p.move(to: CGPoint(x: left, y: bottom - arm)); p.addLine(to: CGPoint(x: left, y: bottom))
                        p.addLine(to: CGPoint(x: left + arm, y: bottom))
                        // BR
                        p.move(to: CGPoint(x: right, y: bottom - arm)); p.addLine(to: CGPoint(x: right, y: bottom))
                        p.addLine(to: CGPoint(x: right - arm, y: bottom))
                        // centre tick
                        p.move(to: CGPoint(x: w / 2 - 12, y: h / 2)); p.addLine(to: CGPoint(x: w / 2 + 12, y: h / 2))
                        p.move(to: CGPoint(x: w / 2, y: h / 2 - 12)); p.addLine(to: CGPoint(x: w / 2, y: h / 2 + 12))
                    }
                    .stroke(pal.gold.opacity(0.92), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                }
                .allowsHitTesting(false)

                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Button(action: onClose) {
                            Text("✕")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(pal.chalk)
                                .frame(width: 40, height: 40)
                                .background(Color.black.opacity(0.6))
                                .clipShape(Circle())
                        }
                        Text(s.camTitle)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(pal.chalk)
                        Spacer()
                        let arrow = pitchDeg > 0.25 ? "▲" : (pitchDeg < -0.25 ? "▼" : "•")
                        Text(s.camSlopeLive("\(arrow) \(Logic.fmtSlope(pitchDeg))°"))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(pal.gold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(hex: 0x0D3326).opacity(0.7))
                            .overlay(Capsule().stroke(pal.gold.opacity(0.6), lineWidth: 1))
                            .clipShape(Capsule())
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    Spacer()

                    Text(finished ? s.camCapturing : s.camHint)
                        .font(.system(size: 13))
                        .foregroundColor(pal.chalk)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    Button(action: { controller.capture() }) {
                        ZStack {
                            Circle()
                                .stroke(pal.chalk, lineWidth: 4)
                                .frame(width: 78, height: 78)
                            Circle()
                                .fill(pal.gold)
                                .frame(width: 58, height: 58)
                        }
                    }
                    .disabled(finished)
                    .padding(.top, 16)
                    .padding(.bottom, 26)
                }
            } else if status == .denied || status == .restricted {
                VStack(spacing: 14) {
                    Text(s.camDeniedTitle)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(pal.chalk)
                    Text(s.camDeniedBody)
                        .font(.system(size: 14))
                        .foregroundColor(pal.muted)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 12) {
                        Button(action: openSettings) {
                            Text(s.camOpenSettings)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(pal.onGold)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 11)
                                .background(pal.gold)
                                .clipShape(Capsule())
                        }
                        Button(action: onClose) {
                            Text(s.camBack)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(pal.chalk)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 11)
                                .overlay(Capsule().stroke(pal.chalk.opacity(0.4), lineWidth: 1))
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(28)
            }
        }
        .onAppear { requestIfNeeded() }
    }

    private func requestIfNeeded() {
        status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    status = granted ? .authorized : AVCaptureDevice.authorizationStatus(for: .video)
                }
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
