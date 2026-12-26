import SwiftUI

/// The Ledger's dark-mode palette — the concrete values from docs/brand.md
/// (2026-12-25). Dark mode is the scratchboard: bone on ink. The eye is the
/// only red. Light mode is out of scope for this slice.
public enum Ledger {
    public static let ink = Color(hex: 0x171716)      // window ground
    public static let surface = Color(hex: 0x232321)  // reader, raised rows
    public static let border = Color(hex: 0x373735)   // hairlines, episode rules
    public static let bone = Color(hex: 0xE9E4D8)     // text, illustration ground
    public static let eye = Color(hex: 0xD93D22)      // the keeper's eye — the only red
    public static let ember = Color(hex: 0xD9922D)    // attention (provisional)

    /// Bone, stepped down for secondary and tertiary text on ink.
    public static let boneDim = bone.opacity(0.62)
    public static let boneFaint = bone.opacity(0.40)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1)
    }
}
