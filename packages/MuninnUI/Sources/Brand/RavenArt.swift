import SwiftUI

// The keeper raven (docs/brand.md): shared geometry for the menu bar status
// icon and the design gallery's icon explorations. Drawn in code until the
// hand-drawn pixel-fit marks replace it.
//
// Geometry lives in a 100 × 100 unit box, y down, raven facing left.

public enum RavenPose: String, CaseIterable, Identifiable {
    case recording, paused, noAccess, attention
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .recording: "Recording"
        case .paused: "Paused"
        case .noAccess: "No clipboard access"
        case .attention: "Needs attention"
        }
    }

    public var pose: String {
        switch self {
        case .recording: "standing, eye cut open"
        case .paused: "head tucked, no eye"
        case .noAccess: "head turned away, no eye"
        case .attention: "wings raised, eye open"
        }
    }

    /// The status item's accessibility label.
    public var accessibilityLabel: String {
        switch self {
        case .recording: "Muninn, recording"
        case .paused: "Muninn, paused"
        case .noAccess: "Muninn, clipboard access not granted"
        case .attention: "Muninn, needs attention"
        }
    }
}

public enum RavenCut {
    case stroke(Path, width: CGFloat)
    case dot(CGPoint, radius: CGFloat)
}

public enum RavenGeometry {
    /// Sizes that change between the menu bar mark and the larger artwork.
    public struct Build {
        /// Legs are dropped from the menu bar mark: at 18 pt they read as a stand.
        public var legs = true
        public var legWidth: CGFloat = 3
        public init(legs: Bool = true, legWidth: CGFloat = 3) {
            self.legs = legs
            self.legWidth = legWidth
        }
    }

    /// Back, wedge tail, belly and chest; a heavy bird leaning forward.
    public static func body() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 44, y: 24))
        p.addCurve(to: CGPoint(x: 74, y: 44), control1: CGPoint(x: 58, y: 24), control2: CGPoint(x: 68, y: 34))
        p.addCurve(to: CGPoint(x: 96, y: 70), control1: CGPoint(x: 82, y: 54), control2: CGPoint(x: 90, y: 63))
        p.addLine(to: CGPoint(x: 99, y: 79))
        p.addLine(to: CGPoint(x: 92, y: 76))
        p.addLine(to: CGPoint(x: 88, y: 81))
        p.addCurve(to: CGPoint(x: 66, y: 72), control1: CGPoint(x: 82, y: 79), control2: CGPoint(x: 72, y: 76))
        p.addCurve(to: CGPoint(x: 40, y: 62), control1: CGPoint(x: 56, y: 71), control2: CGPoint(x: 46, y: 68))
        p.addCurve(to: CGPoint(x: 30, y: 38), control1: CGPoint(x: 33, y: 55), control2: CGPoint(x: 29, y: 46))
        p.addCurve(to: CGPoint(x: 44, y: 24), control1: CGPoint(x: 31, y: 30), control2: CGPoint(x: 36, y: 25))
        p.closeSubpath()
        return p
    }

    /// Shaggy throat feathers, the raven's tell next to a crow.
    public static func hackles() -> Path {
        var p = Path()
        let teeth: [(CGPoint, CGPoint, CGPoint)] = [
            (CGPoint(x: 31, y: 37), CGPoint(x: 22, y: 43), CGPoint(x: 31, y: 44)),
            (CGPoint(x: 31, y: 43), CGPoint(x: 23, y: 50), CGPoint(x: 33, y: 50)),
            (CGPoint(x: 33, y: 49), CGPoint(x: 27, y: 56), CGPoint(x: 36, y: 56)),
        ]
        for (a, b, c) in teeth {
            p.move(to: a); p.addLine(to: b); p.addLine(to: c); p.closeSubpath()
        }
        return p
    }

    /// Head with the long, deep raven beak around `center`. The beak points
    /// left unless `mirrored`, then turns by `angle` (degrees, clockwise on screen).
    public static func head(center: CGPoint, angle: Double, mirrored: Bool = false) -> Path {
        var local = Path()
        // A flat crown sloping straight into the beak.
        local.move(to: CGPoint(x: -4, y: -9))
        local.addCurve(to: CGPoint(x: 10, y: 0), control1: CGPoint(x: 4, y: -12), control2: CGPoint(x: 10, y: -8))
        local.addCurve(to: CGPoint(x: 0, y: 10), control1: CGPoint(x: 10, y: 6), control2: CGPoint(x: 6, y: 10))
        local.addLine(to: CGPoint(x: -8, y: 8))
        // Lower mandible to the tip, then the hooked upper mandible back.
        local.addQuadCurve(to: CGPoint(x: -31, y: 5), control: CGPoint(x: -19, y: 9))
        local.addQuadCurve(to: CGPoint(x: -29, y: 1.5), control: CGPoint(x: -31.5, y: 3))
        local.addQuadCurve(to: CGPoint(x: -4, y: -9), control: CGPoint(x: -17, y: -7.5))
        local.closeSubpath()
        var t = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: angle * .pi / 180)
        if mirrored { t = t.scaledBy(x: -1, y: 1) }
        return local.applying(t)
    }

    public static func legs(_ build: Build) -> Path {
        var p = Path()
        guard build.legs else { return p }
        let w = build.legWidth
        p.addRect(CGRect(x: 54, y: 70, width: w, height: 18))
        p.addRect(CGRect(x: 62, y: 72, width: w, height: 16))
        // Toes gripping a perch, not a pedestal.
        for x in [54.0, 62.0] {
            var toe = Path()
            toe.move(to: CGPoint(x: x + w / 2, y: 87))
            toe.addLine(to: CGPoint(x: x - 4, y: 89.5))
            toe.addLine(to: CGPoint(x: x - 4, y: 89.5 + w * 0.8))
            toe.addLine(to: CGPoint(x: x + w + 3, y: 89.5 + w * 0.8))
            toe.addLine(to: CGPoint(x: x + w, y: 87))
            toe.closeSubpath()
            p.addPath(toe)
        }
        return p
    }

    /// The wing, raised for the attention pose.
    public static func wing() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 46, y: 32))
        p.addCurve(to: CGPoint(x: 94, y: 70), control1: CGPoint(x: 66, y: 32), control2: CGPoint(x: 84, y: 54))
        p.addLine(to: CGPoint(x: 86, y: 70))
        p.addLine(to: CGPoint(x: 84, y: 66))
        p.addCurve(to: CGPoint(x: 52, y: 58), control1: CGPoint(x: 74, y: 64), control2: CGPoint(x: 60, y: 62))
        p.addCurve(to: CGPoint(x: 46, y: 32), control1: CGPoint(x: 44, y: 50), control2: CGPoint(x: 42, y: 38))
        p.closeSubpath()
        return p
    }

    public static let raisedWing = CGAffineTransform(translationX: 50, y: 36).rotated(by: -38 * .pi / 180).translatedBy(x: -50, y: -36)

    public static func headCenter(_ pose: RavenPose) -> CGPoint {
        switch pose {
        case .recording, .attention: CGPoint(x: 38, y: 22)
        case .paused: CGPoint(x: 42, y: 33)
        case .noAccess: CGPoint(x: 40, y: 21)
        }
    }

    /// Filled one by one (the parts overlap, so that's a union).
    public static func parts(_ pose: RavenPose, _ build: Build = Build()) -> [Path] {
        let c = headCenter(pose)
        var parts = [body(), legs(build)]
        switch pose {
        case .recording:
            parts += [hackles(), head(center: c, angle: 4)]
        case .paused:
            // Head sunk into puffed shoulders, beak down along the chest.
            var puff = Path()
            puff.addEllipse(in: CGRect(x: 30, y: 22, width: 34, height: 30))
            parts += [puff, head(center: c, angle: -62)]
        case .noAccess:
            // Looking back over its shoulder: the beak points away.
            parts += [hackles(), head(center: c, angle: -14, mirrored: true)]
        case .attention:
            parts += [hackles(), head(center: c, angle: -2), wing().applying(raisedWing)]
        }
        return parts
    }

    public static func eye(_ pose: RavenPose) -> CGPoint {
        let c = headCenter(pose)
        return CGPoint(x: c.x - 2, y: c.y - 3)
    }

    /// Negative space: 2–3 cuts per pose (docs/brand.md, menu bar icon).
    public static func cuts(_ pose: RavenPose) -> [RavenCut] {
        var wingCut = Path()
        wingCut.move(to: CGPoint(x: 52, y: 40))
        wingCut.addCurve(to: CGPoint(x: 88, y: 70), control1: CGPoint(x: 64, y: 44), control2: CGPoint(x: 78, y: 56))
        var neckCut = Path()
        neckCut.move(to: CGPoint(x: 39, y: 37))
        neckCut.addQuadCurve(to: CGPoint(x: 50, y: 30), control: CGPoint(x: 46, y: 36))

        switch pose {
        case .recording:
            return [.dot(eye(pose), radius: 3.6), .stroke(wingCut, width: 5), .stroke(neckCut, width: 4)]
        case .paused:
            var tuck = Path()
            tuck.move(to: CGPoint(x: 50, y: 26))
            tuck.addQuadCurve(to: CGPoint(x: 62, y: 44), control: CGPoint(x: 60, y: 30))
            return [.stroke(wingCut, width: 5), .stroke(tuck, width: 4)]
        case .noAccess:
            var turn = Path()
            turn.move(to: CGPoint(x: 34, y: 30))
            turn.addQuadCurve(to: CGPoint(x: 40, y: 36), control: CGPoint(x: 34, y: 35))
            return [.stroke(wingCut, width: 5), .stroke(turn, width: 4)]
        case .attention:
            var under = Path()
            under.move(to: CGPoint(x: 48, y: 50))
            under.addCurve(to: CGPoint(x: 86, y: 34), control1: CGPoint(x: 60, y: 50), control2: CGPoint(x: 76, y: 44))
            return [.dot(eye(pose), radius: 3.6), .stroke(under, width: 4.5)]
        }
    }

    /// The area the menu bar mark is fitted to (no legs).
    public static let markRegion = CGRect(x: 0, y: 2, width: 100, height: 86)
}

public func unitTransform(_ rect: CGRect, region: CGRect = CGRect(x: 0, y: 0, width: 100, height: 100)) -> CGAffineTransform {
    let s = min(rect.width / region.width, rect.height / region.height)
    let dx = rect.midX - region.midX * s
    let dy = rect.midY - region.midY * s
    return CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: dx, ty: dy)
}

public enum Palette {
    public static let ink = Color(red: 0.106, green: 0.098, blue: 0.086)
    public static let inkDeep = Color(red: 0.07, green: 0.065, blue: 0.058)
    public static let bone = Color(red: 0.93, green: 0.90, blue: 0.84)
    public static let ember = Color(red: 0.85, green: 0.55, blue: 0.22)
    /// The keeper's eye (variant D): the one red in Muninn.
    public static let eyeRed = Color(red: 0.87, green: 0.17, blue: 0.14)
}

public enum KeyRaven {
    /// A key hanging from the beak: bow (ring), shaft, two teeth.
    public static let bowCenter = CGPoint(x: 12, y: 33)
    public static let bowRadius: CGFloat = 6.2
    public static let bowHole: CGFloat = 2.6

    public static func bow() -> Path {
        Path(ellipseIn: CGRect(x: bowCenter.x - bowRadius, y: bowCenter.y - bowRadius,
                               width: bowRadius * 2, height: bowRadius * 2))
    }

    public static func shaftAndTeeth() -> Path {
        var p = Path()
        p.addRect(CGRect(x: 9.8, y: 37, width: 4.6, height: 26))
        p.addRect(CGRect(x: 3.5, y: 53, width: 7, height: 4))
        p.addRect(CGRect(x: 3.5, y: 59, width: 7, height: 4))
        return p
    }

    public static var eyeCenter: CGPoint { RavenGeometry.eye(.recording) }
    public static let eyeRadius: CGFloat = 4.6

    /// The menu bar region: the key reaches further left than the bird.
    public static let markRegion = CGRect(x: 0, y: 2, width: 100, height: 86)
}

/// How the eye shows each state. Shape changes as well as colour, so the
/// state doesn't depend on seeing red.
public enum KeyEye {
    case open(Color)          // recording: a red eye
    case closed               // paused: a shut slit
    case empty                // no clipboard access: an empty socket
    case wide(Color)          // needs attention: a larger amber eye

    public static func forPose(_ pose: RavenPose) -> KeyEye {
        switch pose {
        case .recording: .open(Palette.eyeRed)
        case .paused: .closed
        case .noAccess: .empty
        case .attention: .wide(Color(red: 0.96, green: 0.62, blue: 0.10))
        }
    }

    public var title: String {
        switch self {
        case .open: "red eye open"
        case .closed: "eye shut"
        case .empty: "empty eye"
        case .wide: "wide amber eye"
        }
    }
}

/// The keeper as a two-tone mark: body and key in `body`, the eye per state.
public func drawKeyRavenMark(
    _ ctx: inout GraphicsContext, in rect: CGRect, eye: KeyEye, body: Color,
    pixelScale: CGFloat = 2, legs: Bool = false
) {
    let t = unitTransform(rect, region: KeyRaven.markRegion)
    let floor = 1.15 / (pixelScale * t.a)
    for part in RavenGeometry.parts(.recording, .init(legs: legs)) + [KeyRaven.bow(), KeyRaven.shaftAndTeeth()] {
        ctx.fill(part.applying(t), with: .color(body))
    }
    var cut = ctx
    cut.blendMode = .destinationOut
    func cutDot(_ p: CGPoint, _ r: CGFloat) {
        let c = p.applying(t), rr = r * t.a
        cut.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), with: .color(.black))
    }
    func stroke(_ path: Path, _ w: CGFloat) {
        cut.stroke(path.applying(t), with: .color(.black), style: StrokeStyle(lineWidth: max(w, floor) * t.a, lineCap: .round))
    }
    var wingCut = Path()
    wingCut.move(to: CGPoint(x: 52, y: 40))
    wingCut.addCurve(to: CGPoint(x: 88, y: 70), control1: CGPoint(x: 64, y: 44), control2: CGPoint(x: 78, y: 56))
    stroke(wingCut, 5)
    cutDot(KeyRaven.bowCenter, max(KeyRaven.bowHole, floor * 0.9))

    let e = KeyRaven.eyeCenter
    let er = max(KeyRaven.eyeRadius, floor * 1.6)
    func fillDot(_ r: CGFloat, _ color: Color) {
        let c = e.applying(t), rr = r * t.a
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), with: .color(color))
    }
    switch eye {
    case .open(let color):
        cutDot(e, er)
        fillDot(er * 0.78, color)
    case .closed:
        var slit = Path()
        slit.move(to: CGPoint(x: e.x - er, y: e.y + 0.5))
        slit.addLine(to: CGPoint(x: e.x + er, y: e.y + 0.5))
        stroke(slit, 2.2)
    case .empty:
        cutDot(e, er)
    case .wide(let color):
        cutDot(e, er * 1.25)
        fillDot(er * 1.05, color)
    }
}

public struct KeyRavenMark: View {
    let eye: KeyEye
    var ink: Color = .primary
    @Environment(\.displayScale) private var displayScale

    public init(eye: KeyEye, ink: Color = .primary) {
        self.eye = eye
        self.ink = ink
    }

    public var body: some View {
        Canvas { ctx, size in
            drawKeyRavenMark(&ctx, in: CGRect(origin: .zero, size: size), eye: eye, body: ink, pixelScale: displayScale)
        }
    }
}

