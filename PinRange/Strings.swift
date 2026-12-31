import Foundation

/// Every visible label in the app, in the currently chosen in-app language (KO / EN).
/// Mirrors the Android res/values/strings.xml + res/values-ko/strings.xml word for word.
struct Strings {
    let lang: Lang
    var isKO: Bool { lang == .KO }
    private func t(_ en: String, _ ko: String) -> String { isKO ? ko : en }

    // App
    var appName: String { "PinRange" }
    var langKo: String { "KO" }
    var langEn: String { "EN" }
    var unitYds: String { "yds" }
    var unitM: String { "m" }
    var save: String { t("Save", "저장") }
    var cancel: String { t("Cancel", "취소") }
    var apply: String { t("Apply", "적용") }
    var undo: String { t("Undo", "되돌리기") }
    var deleted: String { t("Removed", "삭제됨") }
    var today: String { t("Today", "오늘") }
    var yesterday: String { t("Yesterday", "어제") }

    // Hero / home
    var heroPre: String { t("Pin it.", "핀을 찍으면,") }
    var heroAccent: String { t("Know it.", "거리가 보입니다.") }
    func heroPlaysLike(_ v: String) -> String { t("PLAYS LIKE \(v)", "경사 적용 \(v)") }
    var heroSub: String {
        t("Photograph the flagstick, mark its top and base — get an honest yardage range with a plays-like slope estimate.",
          "깃대를 촬영하고 위·아래 끝을 표시하면 정직한 거리 범위와 경사 보정(플레이스 라이크)까지 알려드립니다.")
    }
    var howTitle: String { t("How it works", "사용 방법") }
    var how1: String {
        t("Stand behind the ball and frame the flagstick — portrait, as level as you can.",
          "공 뒤에 서서 깃대를 세로로, 최대한 수평에 맞춰 프레임에 담으세요.")
    }
    var how2: String {
        t("Tap the flagstick’s top, then its base. Pinch to zoom, drag the pins, or nudge 1 px.",
          "깃대 꼭대기와 바닥을 차례로 탭하세요. 핀치 확대, 핀 드래그, 1픽셀 미세 조정이 됩니다.")
    }
    var how3: String {
        t("Read the range, plays-like and club pick — save it to your log.",
          "거리 범위·경사 보정·추천 클럽을 확인하고 기록에 저장하세요.")
    }
    var takePhoto: String { t("Take Photo", "사진 찍기") }
    var uploadPhoto: String { t("Upload Photo", "사진 불러오기") }
    var calibrate: String { t("Calibrate", "보정하기") }
    var settingsTitle: String { t("Settings", "설정") }
    var flagHeight: String { t("Flagstick height", "깃대 높이") }
    var bag: String { t("Golf bag", "골프 백") }
    func bagSub(_ n: Int) -> String { t("\(n) clubs · editable carry distances", "클럽 \(n)개 · 비거리 수정 가능") }
    var calibrationTitle: String { t("Calibration", "렌즈 보정") }
    var calibrationNone: String { t("No lens calibrated yet", "아직 보정한 렌즈가 없습니다") }
    func calibrationFactorFmt(_ lens: String, _ factor: String) -> String { t("\(lens) · ×\(factor)", "\(lens) · ×\(factor)") }
    func calibrationList(_ list: String) -> String { t("Calibrated: \(list)", "보정됨: \(list)") }

    // Log
    var logTitle: String { t("Estimate log", "거리 기록") }
    var logEmpty: String { t("No estimates yet. Take or upload a photo to start.", "아직 기록이 없습니다. 사진을 찍거나 불러와 시작하세요.") }
    func logStraightPlays(_ a: String, _ b: String) -> String { t("Straight \(a) · Plays like \(b)", "직선 \(a) · 경사 적용 \(b)") }
    func logStraightOnly(_ a: String) -> String { t("Straight \(a)", "직선 \(a)") }
    func logMetaLens(_ lens: String, _ fov: String) -> String { t("Lens \(lens) · FOV \(fov)°", "렌즈 \(lens) · 화각 \(fov)°") }
    func logMetaClub(_ club: String) -> String { t("Club \(club)", "추천 클럽 \(club)") }
    var deleteEstimate: String { t("Delete estimate", "기록 삭제") }
    var disclaimer: String {
        t("Photo estimates are approximate and not tournament-legal — a laser rangefinder measures straight-line distance directly. Slope (“Plays Like”) is a rough estimate only.",
          "사진 추정치는 근사값이며 대회 규정에서 허용하는 거리측정기가 아닙니다. 레이저 거리측정기는 직선 거리를 직접 측정합니다. 경사(플레이스 라이크) 보정은 어림값입니다.")
    }
    var photoError: String { t("Couldn’t read that photo. Try another.", "사진을 읽지 못했습니다. 다른 사진을 시도해 보세요.") }

    // Flag height dialog
    var flagHeightDialogTitle: String { t("Flagstick height", "깃대 높이") }
    func flagHeightHint(_ unit: String) -> String { t("Height in \(unit)", "높이 (\(unit))") }
    var flagHeightInvalid: String { t("Enter a height between 5 and 12 ft (1.5–3.7 m)", "5~12 ft(1.5~3.7 m) 사이 값을 입력하세요") }

    // Bag dialog
    var bagDialogTitle: String { t("My golf bag", "내 골프 백") }
    func bagDialogHint(_ unit: String) -> String { t("Carry distance for each club in \(unit). Enter 0 to skip a club.", "클럽별 평균 비거리를 \(unit) 단위로 입력하세요. 사용하지 않는 클럽은 0으로 두세요.") }
    var bagReset: String { t("Reset to defaults", "기본값으로 되돌리기") }
    func bagInvalid(_ unit: String) -> String { t("Enter distances between 0 and 400 \(unit)", "0~400 \(unit) 사이 거리를 입력하세요") }

    // Calibration
    var calDialogTitle: String { t("Calibration Wizard", "보정 마법사") }
    var calDialogBody: String {
        t("Stand at a known distance from the flagstick (e.g. the 100-yd marker), choose the lens, then take or upload a photo and mark the flagstick. The app saves a scale factor for that lens.",
          "깃대까지의 거리를 아는 지점(예: 100 yd 표지판)에 서서 렌즈를 고른 뒤, 사진을 찍거나 불러와 깃대를 표시하세요. 해당 렌즈의 배율이 저장됩니다.")
    }
    func calDistanceLabel(_ unit: String) -> String { t("Known distance (\(unit))", "아는 거리 (\(unit))") }
    var calLensLabel: String { t("Lens", "렌즈") }
    func calInvalid(_ unit: String) -> String { t("Enter a distance between 10 and 400 \(unit)", "10~400 \(unit) 사이 거리를 입력하세요") }
    func calBanner(_ lens: String, _ dist: String) -> String { t("Calibrating \(lens) at \(dist) — mark the flagstick", "\(dist) 거리 · \(lens) 렌즈 보정 — 깃대를 표시하세요") }
    var calSaveButton: String { t("Save Calibration", "보정 저장") }
    func calSaved(_ lens: String, _ factor: String) -> String { t("Calibration saved: \(lens) → ×\(factor)", "보정 저장됨: \(lens) → ×\(factor)") }

    // Lens
    var lensCustom: String { t("Custom", "직접 입력") }
    func lensFov(_ v: String) -> String { t("FOV \(v)°", "화각 \(v)°") }
    var lensAuto: String { t("Auto", "자동") }
    var lensCalibrated: String { t("Calibrated", "보정됨") }
    var lensUncalibrated: String { t("Uncalibrated", "보정 안 됨") }
    var customFocalTitle: String { t("Custom focal length", "초점거리 직접 입력") }
    var customFocalLabel: String { t("35mm-equivalent focal length (mm)", "35mm 환산 초점거리 (mm)") }
    var customFocalInvalid: String { t("Enter 8–300 mm", "8~300 mm 사이로 입력하세요") }

    // Marker placement
    var markerTitle: String { t("Mark the flagstick", "깃대 표시") }
    var markerHintTop: String { t("Tap the TOP of the flagstick", "깃대 꼭대기를 탭하세요") }
    var markerHintBase: String { t("Tap the BASE of the flagstick (at the hole)", "깃대 바닥(홀)을 탭하세요") }
    var markerHintAdjust: String { t("Drag a pin, pinch to zoom, or nudge 1 px below", "핀을 드래그하거나 핀치로 확대, 아래 방향키로 1픽셀씩 조정하세요") }
    var pinTop: String { t("TOP", "위") }
    var pinBase: String { t("BASE", "아래") }
    var nudgeLabel: String { t("Nudge 1 px", "1픽셀 조정") }
    func zoomFmt(_ v: String) -> String { t("Zoom \(v)×", "확대 \(v)×") }
    var zoomFit: String { t("Fit", "전체") }
    var markerNoDistance: String { t("Place both pins to measure", "두 핀을 모두 놓으면 거리가 계산됩니다") }
    func markerPxFmt(_ v: String) -> String { t("\(v) px", "\(v) px") }

    // Result
    func resultStraight(_ v: String) -> String { t("Straight \(v)", "직선 \(v)") }
    func resultPlaysLike(_ v: String) -> String { t("Plays like \(v)", "경사 적용 \(v)") }
    func resultClub(_ c: String) -> String { t("Club \(c)", "추천 클럽 \(c)") }
    var resultClubNone: String { t("Add bag distances for club picks", "골프 백 비거리를 입력하면 클럽을 추천합니다") }
    func resultLensLine(_ lens: String, _ fov: String) -> String { t("Lens \(lens) · FOV \(fov)°", "렌즈 \(lens) · 화각 \(fov)°") }
    var resultUncalibrated: String { t("uncalibrated", "보정 안 됨") }
    func resultCalibrated(_ f: String) -> String { t("calibrated ×\(f)", "보정 ×\(f)") }
    var resultEstimateTag: String { t("estimate", "추정") }

    // Slope
    var slopeLabel: String { t("Slope · Plays Like", "경사 · 플레이 보정") }
    var slopeOff: String { t("Off", "끔") }
    var slopeLevel: String { t("Level", "평지") }
    func slopeUphill(_ v: String) -> String { t("▲ \(v)° uphill", "▲ \(v)° 오르막") }
    func slopeDownhill(_ v: String) -> String { t("▼ \(v)° downhill", "▼ \(v)° 내리막") }
    var slopeRecorded: String { t("Recorded at capture — adjust if needed", "촬영 시 측정 — 필요하면 조정하세요") }
    var slopeUploadHint: String { t("Uploaded photo — set slope manually if needed", "업로드 사진 — 필요하면 경사를 직접 맞추세요") }

    // Save
    var saveToLog: String { t("Save to Log", "기록에 저장") }

    // Camera
    var camTitle: String { t("Flagstick camera", "깃대 카메라") }
    var camHint: String { t("Fit the flagstick in the frame — tilt is recorded for Plays Like.", "깃대를 프레임 안에 맞추세요 — 기울기는 플레이 보정에 기록됩니다.") }
    func camSlopeLive(_ v: String) -> String { t("Slope \(v)", "경사 \(v)") }
    var camDeniedTitle: String { t("Camera access needed", "카메라 권한 필요") }
    var camDeniedBody: String { t("Allow camera access in Settings to take a photo — or go back and upload one instead.", "사진을 찍으려면 설정에서 카메라 권한을 허용하세요. 또는 뒤로 가서 사진을 불러오세요.") }
    var camOpenSettings: String { t("Open Settings", "설정 열기") }
    var camBack: String { t("Back", "뒤로") }
    var camCapturing: String { t("Processing…", "처리 중…") }
}
