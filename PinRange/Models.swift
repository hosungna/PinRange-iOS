import Foundation
import UIKit

enum Lang: String, Codable {
    case EN
    case KO
}

enum Units: String, Codable {
    case YD
    case M
}

/// One club in the user's bag. Carry distances are stored in yards (canonical) and converted
/// for display in metres when the user prefers metric.
struct BagClub: Codable, Equatable, Identifiable {
    var code: String
    var carryYd: Double
    var id: String { code }
}

/// A selectable lens relative to the phone's main 1× camera (zoom scales the 1× FOV; nil = custom
/// 35mm-equivalent focal length). Mirrors LENS_CHOICES in Models.kt.
struct LensChoice: Identifiable {
    let key: String
    let label: String
    let zoom: Double?
    var id: String { key }
}

let LENS_CHOICES: [LensChoice] = [
    LensChoice(key: "0.5x", label: "0.5×", zoom: 0.5),
    LensChoice(key: "1x", label: "1×", zoom: 1.0),
    LensChoice(key: "2x", label: "2×", zoom: 2.0),
    LensChoice(key: "3x", label: "3×", zoom: 3.0),
    LensChoice(key: "5x", label: "5×", zoom: 5.0),
    LensChoice(key: "custom", label: "custom", zoom: nil)
]

func lensLabel(_ key: String) -> String {
    LENS_CHOICES.first(where: { $0.key == key })?.label ?? key
}

/// Persisted user settings (UserDefaults JSON as pinrange_settings_v1).
struct AppSettings: Codable, Equatable {
    var lang: Lang
    var units: Units
    var flagHeightM: Double
    var bag: [BagClub]
    var calibration: [String: Double]
    var lastLensKey: String
}

/// A captured or uploaded photo ready for marker placement.
struct Shot: Identifiable {
    let id = UUID()
    let image: UIImage
    let photoFile: String
    /// Vertical FOV (degrees) of the photo's height axis at 1×, from camera/EXIF or the 70° default.
    let baseVfovDeg: Double
    let autoLensKey: String
    /// Camera tilt at capture: + uphill, − downhill, 0 level (uploaded photos: 0).
    let capturedPitchDeg: Double
    let fromCamera: Bool
    /// True when baseVfovDeg came from camera optics or EXIF; false when it is the 70° default.
    let autoFov: Bool
}

/// Known-distance calibration request: the lens being calibrated and the true distance in metres.
struct CalibRequest: Equatable {
    let knownM: Double
    let lensKey: String
}

/// One saved estimate in the log (UserDefaults JSON as pinrange_log_v1).
struct LogEntry: Codable, Identifiable, Equatable {
    var id: String
    var createdAt: Double
    var dateKey: String
    var straightM: Double
    var lowM: Double
    var highM: Double
    var playsLikeM: Double
    var slopeDeg: Double
    var slopeEnabled: Bool
    var lensKey: String
    var vfovDeg: Double
    var club: String
    var flagHeightM: Double
    var markerPx: Double
    var imageHeightPx: Int
    var photoFile: String?
}

/// What MarkerScreen hands back when the user saves an estimate to the log.
struct MarkerOutcome: Equatable {
    var straightM: Double
    var lowM: Double
    var highM: Double
    var playsLikeM: Double
    var slopeDeg: Double
    var slopeEnabled: Bool
    var lensKey: String
    var vfovDeg: Double
    var club: String
    var flagHeightM: Double
    var markerPx: Double
    var imageHeightPx: Int
}

/// One-line notice banner on the home screen.
enum Notice: Equatable {
    case photoError
    case calSaved(lens: String, factor: String)

    func text(_ s: Strings) -> String {
        switch self {
        case .photoError: return s.photoError
        case .calSaved(let lens, let factor): return s.calSaved(lens, factor)
        }
    }
}

enum MarkerKind {
    case top
    case base
}
