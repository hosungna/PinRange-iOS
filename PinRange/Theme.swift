import SwiftUI

extension Color {
    /// 0xRRGGBB hex color.
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

/// Sunlight-readable Masters Emerald & Gold HUD palette — mirrors Palette in Theme.kt.
/// Always dark, high contrast: deep emerald #0D3326 / #134A38, brushed gold #D8B86A,
/// chalk-white #F8F7F2 readouts, red flag #E23B33.
struct Palette {
    let bg: Color
    let card: Color
    let cardDeep: Color
    let gold: Color
    let goldHi: Color
    let onGold: Color
    let chalk: Color
    let muted: Color
    let border: Color
    let flagRed: Color
    let greenLight: Color
    let danger: Color

    static let pin = Palette(
        bg: Color(hex: 0x0D3326),
        card: Color(hex: 0x134A38),
        cardDeep: Color(hex: 0x0A2A1F),
        gold: Color(hex: 0xD8B86A),
        goldHi: Color(hex: 0xEBD7A2),
        onGold: Color(hex: 0x1A1408),
        chalk: Color(hex: 0xF8F7F2),
        muted: Color(hex: 0xA9C2B6),
        border: Color(hex: 0x1F5C48),
        flagRed: Color(hex: 0xE23B33),
        greenLight: Color(hex: 0x57C08F),
        danger: Color(hex: 0xE0524A)
    )
}
