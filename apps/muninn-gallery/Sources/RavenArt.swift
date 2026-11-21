import SwiftUI
import MuninnUI

// Icon explorations for the scratched raven (docs/brand.md). The shared
// geometry and the keeper's menu bar mark live in MuninnUI (Brand/RavenArt.swift).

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

private func drawKeeper(_ c: inout GraphicsContext, tile: CGRect, detailed: Bool) {
    guard detailed else {
        drawKeeperSmall(&c, tile: tile)
        return
    }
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
    // (Small sizes use drawKeeperSmall.)
    let eye = KeyRaven.eyeCenter.applying(t)
    let r = 3.3 * t.a * (detailed ? 1 : 1.4)
    c.fill(Path(ellipseIn: CGRect(x: eye.x - r, y: eye.y - r, width: r * 2, height: r * 2)), with: .color(Palette.eyeRed))
}

/// Below 64 px: crop in on what identifies the keeper (head, beak, key, red
/// eye) instead of shrinking the whole bird, on a solid moon, with heavier shapes.
private func drawKeeperSmall(_ c: inout GraphicsContext, tile: CGRect) {
    let u = tile.width / 100
    let region = CGRect(x: 0, y: 6, width: 62, height: 62)
    let t = unitTransform(tile.insetBy(dx: tile.width * 0.04, dy: tile.height * 0.04)
        .offsetBy(dx: tile.width * 0.05, dy: tile.height * 0.05), region: region)
    // The moon sits behind the head so the beak reads as a silhouette.
    let moonCenter = CGPoint(x: 30, y: 27).applying(t)
    let r = 25 * t.a
    c.fill(Path(ellipseIn: CGRect(x: moonCenter.x - r, y: moonCenter.y - r, width: r * 2, height: r * 2)),
           with: .color(Palette.bone.opacity(0.9)))
    let parts = RavenGeometry.parts(.recording, .init(legs: false)).map { $0.applying(t) }
    for part in parts { c.fill(part, with: .color(Palette.inkDeep)) }
    // A chunkier key so it survives at 16 px.
    var key = Path()
    key.addEllipse(in: CGRect(x: 5, y: 26, width: 15, height: 15))
    key.addRect(CGRect(x: 9.5, y: 38, width: 6, height: 24))
    key.addRect(CGRect(x: 2, y: 52, width: 8, height: 5))
    let keyPath = key.applying(t)
    c.stroke(keyPath, with: .color(Palette.ink), style: StrokeStyle(lineWidth: u * 3, lineJoin: .round))
    c.fill(keyPath, with: .color(Palette.bone))
    let hole = CGPoint(x: 12.5, y: 33.5).applying(t)
    let hr = 3.2 * t.a
    c.fill(Path(ellipseIn: CGRect(x: hole.x - hr, y: hole.y - hr, width: hr * 2, height: hr * 2)), with: .color(Palette.inkDeep))
    let eye = KeyRaven.eyeCenter.applying(t)
    let er = 4.2 * t.a
    c.fill(Path(ellipseIn: CGRect(x: eye.x - er, y: eye.y - er, width: er * 2, height: er * 2)), with: .color(Palette.eyeRed))
}
