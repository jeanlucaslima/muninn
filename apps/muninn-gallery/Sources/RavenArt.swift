import SwiftUI

// Exploration artwork for the scratched raven (docs/brand.md). Drawn in code so
// it can be compared at every size; the chosen design becomes real assets
// (Icon Composer `.icon`, pixel-fit template images) later. Original shapes,
// not traced from any existing raven artwork.
//
// Geometry lives in a 100 × 100 unit box, y down, raven facing left.

enum RavenPose: String, CaseIterable, Identifiable {
    case recording, paused, noAccess, attention
    var id: String { rawValue }

    var title: String {
        switch self {
        case .recording: "Recording"
        case .paused: "Paused"
        case .noAccess: "No clipboard access"
        case .attention: "Needs attention"
        }
    }

    var pose: String {
        switch self {
        case .recording: "standing, eye cut open"
        case .paused: "head tucked, no eye"
        case .noAccess: "head turned away, no eye"
        case .attention: "wings raised, eye open"
        }
    }

    /// The status item's accessibility label.
    var accessibilityLabel: String {
        switch self {
        case .recording: "Muninn, recording"
        case .paused: "Muninn, paused"
        case .noAccess: "Muninn, clipboard access not granted"
        case .attention: "Muninn, needs attention"
        }
    }
}

enum RavenCut {
    case stroke(Path, width: CGFloat)
    case dot(CGPoint, radius: CGFloat)
}

enum RavenGeometry {
    /// Sizes that change between the menu bar mark and the larger artwork.
    struct Build {
        /// Legs are dropped from the menu bar mark: at 18 pt they read as a stand.
        var legs = true
        var legWidth: CGFloat = 3
    }

    /// Back, wedge tail, belly and chest; a heavy bird leaning forward.
    static func body() -> Path {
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
    static func hackles() -> Path {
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
    static func head(center: CGPoint, angle: Double, mirrored: Bool = false) -> Path {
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

    static func legs(_ build: Build) -> Path {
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
    static func wing() -> Path {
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

    static let raisedWing = CGAffineTransform(translationX: 50, y: 36).rotated(by: -38 * .pi / 180).translatedBy(x: -50, y: -36)

    static func headCenter(_ pose: RavenPose) -> CGPoint {
        switch pose {
        case .recording, .attention: CGPoint(x: 38, y: 22)
        case .paused: CGPoint(x: 42, y: 33)
        case .noAccess: CGPoint(x: 40, y: 21)
        }
    }

    /// Filled one by one (the parts overlap, so that's a union).
    static func parts(_ pose: RavenPose, _ build: Build = Build()) -> [Path] {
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

    static func eye(_ pose: RavenPose) -> CGPoint {
        let c = headCenter(pose)
        return CGPoint(x: c.x - 2, y: c.y - 3)
    }

    /// Negative space: 2–3 cuts per pose (docs/brand.md, menu bar icon).
    static func cuts(_ pose: RavenPose) -> [RavenCut] {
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
    static let markRegion = CGRect(x: 0, y: 2, width: 100, height: 86)
}

func unitTransform(_ rect: CGRect, region: CGRect = CGRect(x: 0, y: 0, width: 100, height: 100)) -> CGAffineTransform {
    let s = min(rect.width / region.width, rect.height / region.height)
    let dx = rect.midX - region.midX * s
    let dy = rect.midY - region.midY * s
    return CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: dx, ty: dy)
}

/// The single-colour raven mark: the menu bar template image and variant B's figure.
func drawRavenMark(
    _ ctx: inout GraphicsContext, in rect: CGRect, pose: RavenPose, color: Color,
    build: RavenGeometry.Build = .init(), cutScale: CGFloat = 1,
    region: CGRect = CGRect(x: 0, y: 0, width: 100, height: 100),
    pixelScale: CGFloat = 2, minimumCutPixels: CGFloat = 0
) {
    let t = unitTransform(rect, region: region)
    // Cuts narrower than a pixel turn grey and close up; keep them open.
    let floor = minimumCutPixels / (pixelScale * t.a)
    for part in RavenGeometry.parts(pose, build) {
        ctx.fill(part.applying(t), with: .color(color))
    }
    var cut = ctx
    cut.blendMode = .destinationOut
    for c in RavenGeometry.cuts(pose) {
        switch c {
        case .stroke(let path, let width):
            cut.stroke(path.applying(t), with: .color(.black),
                       style: StrokeStyle(lineWidth: max(width * cutScale, floor) * t.a, lineCap: .round))
        case .dot(let p, let r):
            let center = p.applying(t)
            let rr = max(r * cutScale, floor * 0.75) * t.a
            cut.fill(Path(ellipseIn: CGRect(x: center.x - rr, y: center.y - rr, width: rr * 2, height: rr * 2)),
                     with: .color(.black))
        }
    }
}

/// The menu bar mark: no legs, fitted to its box, cuts at least a pixel wide.
struct RavenMark: View {
    let pose: RavenPose
    var color: Color = .primary
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { ctx, size in
            drawRavenMark(&ctx, in: CGRect(origin: .zero, size: size),
                          pose: pose, color: color, build: .init(legs: false),
                          region: RavenGeometry.markRegion,
                          pixelScale: displayScale, minimumCutPixels: 1.15)
        }
    }
}

// MARK: - App icon variations

enum Palette {
    static let ink = Color(red: 0.106, green: 0.098, blue: 0.086)
    static let inkDeep = Color(red: 0.07, green: 0.065, blue: 0.058)
    static let bone = Color(red: 0.93, green: 0.90, blue: 0.84)
    static let ember = Color(red: 0.85, green: 0.55, blue: 0.22)
    /// The keeper's eye (variant D): the one red in Muninn.
    static let eyeRed = Color(red: 0.87, green: 0.17, blue: 0.14)
}

enum IconVariant: String, CaseIterable, Identifiable {
    case keeper, scratchboard, boneCut, portrait
    var id: String { rawValue }

    var title: String {
        switch self {
        case .keeper: "D · Keeper: key in the beak, red eye"
        case .scratchboard: "A · Scratchboard"
        case .boneCut: "B · Bone cut"
        case .portrait: "C · Portrait"
        }
    }

    var summary: String {
        switch self {
        case .keeper: "The maintainer's direction: the raven keeps your clipboard and holds its key. Ink raven on a scratched moon, a bone key hanging from the beak, and a red eye. In the menu bar the eye carries the status."
        case .scratchboard: "The brand brief taken literally: an ink raven in front of a scratched, moonlit ground; bone feather scratches and an ember eye. Below 64 px the hatching becomes a few heavy strokes."
        case .boneCut: "The menu bar mark scaled up: a bone raven cut out of ink, with the same cuts and an ember eye. One silhouette across every size, the most legible at 16 px."
        case .portrait: "Head and shoulders, close up, against a scratched bone disc. The most character, and the beak and hackles stay readable at small sizes; it doesn't show the whole bird."
        }
    }
}

/// Deterministic jitter so the scratches look hand-made but render the same every time.
struct ScratchRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) % 10_000) / 10_000
    }
}

struct AppIconView: View {
    let variant: IconVariant
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { ctx, size in
            let detailed = size.width * displayScale >= 64
            drawAppIcon(&ctx, size: size, variant: variant, detailed: detailed)
        }
    }
}

func drawAppIcon(_ ctx: inout GraphicsContext, size: CGSize, variant: IconVariant, detailed: Bool) {
    // macOS icon grid: the rounded square is 824/1024 of the canvas.
    let side = min(size.width, size.height)
    let inset = side * 100 / 1024
    let tile = CGRect(x: (size.width - side) / 2 + inset, y: (size.height - side) / 2 + inset,
                      width: side - inset * 2, height: side - inset * 2)
    let shape = Path(roundedRect: tile, cornerRadius: tile.width * 0.225, style: .continuous)
    let u = tile.width / 100 // one unit of the 100-unit icon grid

    var shadow = ctx
    shadow.addFilter(.shadow(color: .black.opacity(0.35), radius: u * 1.2, y: u * 0.8))
    shadow.fill(shape, with: .color(Palette.ink))

    var c = ctx
    c.clip(to: shape)
    c.fill(shape, with: .color(Palette.ink))

    switch variant {
    case .keeper:
        drawKeeper(&c, tile: tile, detailed: detailed)
    case .scratchboard:
        drawScratchboard(&c, tile: tile, detailed: detailed)
    case .boneCut:
        let figure = tile.insetBy(dx: tile.width * 0.13, dy: tile.height * 0.13)
        drawRavenMark(&c, in: figure, pose: .recording, color: Palette.bone,
                      build: .init(legs: true, legWidth: detailed ? 3 : 5), cutScale: detailed ? 0.75 : 1.2)
        let t = unitTransform(figure)
        let eye = RavenGeometry.eye(.recording).applying(t)
        let r = 2.2 * t.a * (detailed ? 1 : 1.3)
        c.fill(Path(ellipseIn: CGRect(x: eye.x - r, y: eye.y - r, width: r * 2, height: r * 2)), with: .color(Palette.ember))
    case .portrait:
        drawPortrait(&c, tile: tile, detailed: detailed)
    }
}

private func hatch(_ ctx: inout GraphicsContext, in rect: CGRect, center: CGPoint, radius: CGFloat,
                   count: Int, width: CGFloat, seed: UInt64) {
    var rng = ScratchRandom(seed: seed)
    let angle = -58.0 * Double.pi / 180
    let dir = CGPoint(x: cos(angle), y: sin(angle))
    let normal = CGPoint(x: -dir.y, y: dir.x)
    for i in 0..<count {
        let offset = (CGFloat(i) / CGFloat(max(count - 1, 1)) - 0.5) * radius * 2 + (rng.next() - 0.5) * radius * 0.04
        let span = sqrt(max(radius * radius - offset * offset, 0))
        guard span > 0 else { continue }
        let startT = -span * (0.75 + rng.next() * 0.25)
        let endT = span * (0.75 + rng.next() * 0.25)
        let base = CGPoint(x: center.x + normal.x * offset, y: center.y + normal.y * offset)
        var line = Path()
        line.move(to: CGPoint(x: base.x + dir.x * startT, y: base.y + dir.y * startT))
        line.addLine(to: CGPoint(x: base.x + dir.x * endT, y: base.y + dir.y * endT))
        let falloff = 1 - abs(offset) / radius
        ctx.stroke(line, with: .color(Palette.bone.opacity(0.35 + 0.5 * falloff * rng.next())),
                   style: StrokeStyle(lineWidth: width * (0.6 + rng.next() * 0.8), lineCap: .round))
    }
}

private func drawScratchboard(_ c: inout GraphicsContext, tile: CGRect, detailed: Bool) {
    let u = tile.width / 100
    let figure = tile.insetBy(dx: tile.width * 0.12, dy: tile.height * 0.12).offsetBy(dx: tile.width * 0.02, dy: 0)
    let t = unitTransform(figure)
    let glowCenter = CGPoint(x: 52, y: 44).applying(t)
    if detailed {
        hatch(&c, in: tile, center: glowCenter, radius: tile.width * 0.44, count: 70, width: u * 0.55, seed: 7)
    } else {
        // Small sizes: the scratched glow becomes one solid moon.
        let r = tile.width * 0.40
        c.fill(Path(ellipseIn: CGRect(x: glowCenter.x - r, y: glowCenter.y - r, width: r * 2, height: r * 2)),
               with: .color(Palette.bone.opacity(0.8)))
    }
    let build = RavenGeometry.Build(legs: true, legWidth: detailed ? 3 : 5)
    let parts = RavenGeometry.parts(.recording, build).map { $0.applying(t) }
    // A thin dark halo keeps the silhouette crisp against the hatching.
    for part in parts {
        c.stroke(part, with: .color(Palette.ink), style: StrokeStyle(lineWidth: u * (detailed ? 2.2 : 4), lineJoin: .round))
    }
    for part in parts {
        c.fill(part, with: .color(Palette.inkDeep))
    }
    // Scratched feathers, clipped to the body.
    var inside = c
    inside.clip(to: RavenGeometry.body().applying(t))
    let strokes: [(CGPoint, CGPoint, CGPoint)] = detailed ? [
        (CGPoint(x: 50, y: 33), CGPoint(x: 66, y: 38), CGPoint(x: 90, y: 72)),
        (CGPoint(x: 50, y: 40), CGPoint(x: 64, y: 45), CGPoint(x: 85, y: 73)),
        (CGPoint(x: 49, y: 47), CGPoint(x: 62, y: 52), CGPoint(x: 80, y: 74)),
        (CGPoint(x: 47, y: 25), CGPoint(x: 62, y: 28), CGPoint(x: 74, y: 46)),
        (CGPoint(x: 40, y: 50), CGPoint(x: 46, y: 60), CGPoint(x: 62, y: 70)),
    ] : [
        (CGPoint(x: 50, y: 37), CGPoint(x: 66, y: 42), CGPoint(x: 88, y: 72)),
    ]
    for (a, ctrl, b) in strokes {
        var p = Path()
        p.move(to: a.applying(t))
        p.addQuadCurve(to: b.applying(t), control: ctrl.applying(t))
        inside.stroke(p, with: .color(Palette.bone.opacity(detailed ? 0.75 : 0.8)),
                      style: StrokeStyle(lineWidth: u * (detailed ? 0.9 : 2.6), lineCap: .round))
    }
    let eye = RavenGeometry.eye(.recording).applying(t)
    let r = 2.4 * t.a * (detailed ? 1 : 1.5)
    c.fill(Path(ellipseIn: CGRect(x: eye.x - r, y: eye.y - r, width: r * 2, height: r * 2)), with: .color(Palette.ember))
}

private func drawPortrait(_ c: inout GraphicsContext, tile: CGRect, detailed: Bool) {
    let u = tile.width / 100
    // Head, beak, throat and shoulders fill the tile.
    let region = CGRect(x: 4, y: 4, width: 64, height: 64)
    let t = unitTransform(tile.offsetBy(dx: tile.width * 0.08, dy: tile.height * 0.10), region: region)
    let moonCenter = CGPoint(x: 44, y: 30).applying(t)
    let moonRadius = 25 * t.a
    if detailed {
        c.fill(Path(ellipseIn: CGRect(x: moonCenter.x - moonRadius, y: moonCenter.y - moonRadius,
                                      width: moonRadius * 2, height: moonRadius * 2)),
               with: .color(Palette.bone.opacity(0.10)))
        hatch(&c, in: tile, center: moonCenter, radius: moonRadius, count: 48, width: u * 0.7, seed: 11)
    } else {
        c.fill(Path(ellipseIn: CGRect(x: moonCenter.x - moonRadius, y: moonCenter.y - moonRadius,
                                      width: moonRadius * 2, height: moonRadius * 2)),
               with: .color(Palette.bone.opacity(0.85)))
    }
    let parts = RavenGeometry.parts(.recording).map { $0.applying(t) }
    for part in parts {
        c.stroke(part, with: .color(Palette.ink), style: StrokeStyle(lineWidth: u * 2.5, lineJoin: .round))
    }
    for part in parts {
        c.fill(part, with: .color(Palette.inkDeep))
    }
    if detailed {
        var inside = c
        inside.clip(to: RavenGeometry.head(center: RavenGeometry.headCenter(.recording), angle: 4).applying(t))
        for (a, ctrl, b) in [
            (CGPoint(x: 29, y: 18), CGPoint(x: 36, y: 14), CGPoint(x: 44, y: 17)),
            (CGPoint(x: 20, y: 24), CGPoint(x: 26, y: 22), CGPoint(x: 31, y: 22)),
        ] {
            var p = Path()
            p.move(to: a.applying(t))
            p.addQuadCurve(to: b.applying(t), control: ctrl.applying(t))
            inside.stroke(p, with: .color(Palette.bone.opacity(0.7)), style: StrokeStyle(lineWidth: u * 0.9, lineCap: .round))
        }
        var neck = c
        neck.clip(to: RavenGeometry.body().applying(t))
        for i in 0..<4 {
            var p = Path()
            let y = 40 + CGFloat(i) * 5
            p.move(to: CGPoint(x: 34 + CGFloat(i), y: y).applying(t))
            p.addQuadCurve(to: CGPoint(x: 52, y: y + 8).applying(t), control: CGPoint(x: 42, y: y + 1).applying(t))
            neck.stroke(p, with: .color(Palette.bone.opacity(0.55)), style: StrokeStyle(lineWidth: u * 0.8, lineCap: .round))
        }
    }
    let eye = RavenGeometry.eye(.recording).applying(t)
    let r = 2.3 * t.a
    c.fill(Path(ellipseIn: CGRect(x: eye.x - r, y: eye.y - r, width: r * 2, height: r * 2)), with: .color(Palette.ember))
}

// MARK: - D · Keeper: the raven with a key, whose eye shows status

enum KeyRaven {
    /// A key hanging from the beak: bow (ring), shaft, two teeth.
    static let bowCenter = CGPoint(x: 12, y: 33)
    static let bowRadius: CGFloat = 6.2
    static let bowHole: CGFloat = 2.6

    static func bow() -> Path {
        Path(ellipseIn: CGRect(x: bowCenter.x - bowRadius, y: bowCenter.y - bowRadius,
                               width: bowRadius * 2, height: bowRadius * 2))
    }

    static func shaftAndTeeth() -> Path {
        var p = Path()
        p.addRect(CGRect(x: 9.8, y: 37, width: 4.6, height: 26))
        p.addRect(CGRect(x: 3.5, y: 53, width: 7, height: 4))
        p.addRect(CGRect(x: 3.5, y: 59, width: 7, height: 4))
        return p
    }

    static var eyeCenter: CGPoint { RavenGeometry.eye(.recording) }
    static let eyeRadius: CGFloat = 4.6

    /// The menu bar region: the key reaches further left than the bird.
    static let markRegion = CGRect(x: 0, y: 2, width: 100, height: 86)
}

/// How the eye shows each state. Shape changes as well as colour, so the
/// state doesn't depend on seeing red.
enum KeyEye {
    case open(Color)          // recording: a red eye
    case closed               // paused: a shut slit
    case empty                // no clipboard access: an empty socket
    case wide(Color)          // needs attention: a larger amber eye

    static func forPose(_ pose: RavenPose) -> KeyEye {
        switch pose {
        case .recording: .open(Palette.eyeRed)
        case .paused: .closed
        case .noAccess: .empty
        case .attention: .wide(Color(red: 0.96, green: 0.62, blue: 0.10))
        }
    }

    var title: String {
        switch self {
        case .open: "red eye open"
        case .closed: "eye shut"
        case .empty: "empty eye"
        case .wide: "wide amber eye"
        }
    }
}

/// The keeper as a two-tone mark: body and key in `body`, the eye per state.
func drawKeyRavenMark(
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

struct KeyRavenMark: View {
    let eye: KeyEye
    var ink: Color = .primary
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { ctx, size in
            drawKeyRavenMark(&ctx, in: CGRect(origin: .zero, size: size), eye: eye, body: ink, pixelScale: displayScale)
        }
    }
}

private func drawKeeper(_ c: inout GraphicsContext, tile: CGRect, detailed: Bool) {
    let u = tile.width / 100
    let figure = tile.insetBy(dx: tile.width * 0.11, dy: tile.height * 0.11).offsetBy(dx: tile.width * 0.01, dy: 0)
    let t = unitTransform(figure)
    let glowCenter = CGPoint(x: 50, y: 44).applying(t)
    if detailed {
        hatch(&c, in: tile, center: glowCenter, radius: tile.width * 0.44, count: 70, width: u * 0.55, seed: 3)
    } else {
        let r = tile.width * 0.40
        c.fill(Path(ellipseIn: CGRect(x: glowCenter.x - r, y: glowCenter.y - r, width: r * 2, height: r * 2)),
               with: .color(Palette.bone.opacity(0.8)))
    }
    let build = RavenGeometry.Build(legs: true, legWidth: detailed ? 3 : 5)
    let parts = RavenGeometry.parts(.recording, build).map { $0.applying(t) }
    for part in parts {
        c.stroke(part, with: .color(Palette.ink), style: StrokeStyle(lineWidth: u * (detailed ? 2.2 : 4), lineJoin: .round))
    }
    for part in parts { c.fill(part, with: .color(Palette.inkDeep)) }

    // Feather scratches.
    if detailed {
        var inside = c
        inside.clip(to: RavenGeometry.body().applying(t))
        for (a, ctrl, b) in [
            (CGPoint(x: 50, y: 33), CGPoint(x: 66, y: 38), CGPoint(x: 90, y: 72)),
            (CGPoint(x: 50, y: 40), CGPoint(x: 64, y: 45), CGPoint(x: 85, y: 73)),
            (CGPoint(x: 49, y: 47), CGPoint(x: 62, y: 52), CGPoint(x: 80, y: 74)),
            (CGPoint(x: 47, y: 26), CGPoint(x: 62, y: 29), CGPoint(x: 74, y: 46)),
        ] {
            var p = Path()
            p.move(to: a.applying(t))
            p.addQuadCurve(to: b.applying(t), control: ctrl.applying(t))
            inside.stroke(p, with: .color(Palette.bone.opacity(0.7)), style: StrokeStyle(lineWidth: u * 0.9, lineCap: .round))
        }
    }

    // The key, in bone, with an ink edge so it separates from the moon.
    let bow = KeyRaven.bow().applying(t)
    let shaft = KeyRaven.shaftAndTeeth().applying(t)
    for p in [bow, shaft] {
        c.stroke(p, with: .color(Palette.ink), style: StrokeStyle(lineWidth: u * (detailed ? 1.6 : 3), lineJoin: .round))
    }
    c.fill(bow, with: .color(Palette.bone))
    c.fill(shaft, with: .color(Palette.bone))
    let hole = KeyRaven.bowCenter.applying(t)
    let hr = KeyRaven.bowHole * t.a * (detailed ? 1 : 1.2)
    c.fill(Path(ellipseIn: CGRect(x: hole.x - hr, y: hole.y - hr, width: hr * 2, height: hr * 2)), with: .color(Palette.inkDeep))

    // The red eye, a little larger than A's: it's the status light.
    let eye = KeyRaven.eyeCenter.applying(t)
    let r = 3.3 * t.a * (detailed ? 1 : 1.4)
    c.fill(Path(ellipseIn: CGRect(x: eye.x - r, y: eye.y - r, width: r * 2, height: r * 2)), with: .color(Palette.eyeRed))
}
