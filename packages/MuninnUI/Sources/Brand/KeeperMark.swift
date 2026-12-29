import CoreGraphics
import Foundation

/// The menu bar keeper (docs/brand.md): the raven of the app icon and banner as
/// a one-colour silhouette with the key in its beak. The eye is a hole: open
/// while Muninn is recording, a slit when it isn't.
///
/// The outline is traced from `docs/assets/banner-4k.png`. At one pixel per
/// point it's too fine to survive, so that size is a hand-placed pixel grid.
public enum KeeperMark {
    /// The size the pixel grid is drawn for.
    public static let points = 18

    /// The mark as black with alpha, `scale` pixels per point.
    public static func bitmap(eyeOpen: Bool, scale: Int) -> CGImage? {
        let side = points * scale
        guard scale > 0, let ctx = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // y down, like the outline and the grid.
        ctx.translateBy(x: 0, y: CGFloat(side))
        ctx.scaleBy(x: 1, y: -1)
        if scale == 1 {
            for (y, row) in grid(eyeOpen: eyeOpen).enumerated() {
                for (x, cell) in row.enumerated() {
                    guard let level = cell.hexDigitValue else { continue }
                    ctx.setFillColor(red: 0, green: 0, blue: 0, alpha: CGFloat(level) / 15)
                    ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        } else {
            ctx.scaleBy(x: CGFloat(side) / 100, y: CGFloat(side) / 100)
            ctx.addPath(silhouette)
            ctx.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
            ctx.fillPath(using: .evenOdd)
            ctx.setBlendMode(.clear)
            if eyeOpen { ctx.fillEllipse(in: openEye) } else { ctx.fill(shutEye) }
        }
        return ctx.makeImage()
    }

    // MARK: - Outline, in a 100 × 100 box, y down

    static let openEye = CGRect(x: 67.5, y: 21.8, width: 11.5, height: 11.5)
    /// On whole pixels at @2x (7 × 2), so the slit stays crisp.
    static let shutEye = CGRect(x: 23 / 0.36, y: 9 / 0.36, width: 7 / 0.36, height: 2 / 0.36)

    /// Raven and key, then the hole in the key's bow (even-odd fill).
    static var silhouette: CGPath {
        let path = CGMutablePath()
        for contour in contours {
            let corners = stride(from: 0, to: contour.count - 1, by: 2).map { CGPoint(x: contour[$0], y: contour[$0 + 1]) }
            path.addLines(between: corners)
            path.closeSubpath()
        }
        return path
    }

    // MARK: - Pixel grid for one pixel per point

    /// Each cell is a hex alpha level; a dot is empty.
    static func grid(eyeOpen: Bool) -> [String] {
        [
            "..................",
            "............36a9..",
            "...........6ffff6.",
            ".........4afffffb.",
            "....1acdffffffffe.",
            eyeOpen ? "..3affffffff..fff." : "..3afffffffffffff.",
            eyeOpen ? ".5ffffffffff..fff." : ".5fffffffff....ff.",
            "3efffffffffffffff.",
            "2358fffcfffffffff.",
            "....f.f.5efffffff.",
            "....cfc..4effffff.",
            ".....f...afffffff.",
            ".....f..affffffff.",
            ".f.f.f.4fffffffff.",
            "..ffff.bfffffffff.",
            ".f.f.f.ffffffffff.",
            ".......ffffffffff.",
            "..................",
        ]
    }

    /// x, y pairs.
    private static let contours: [[Double]] = [
        [
            94.4, 94.3,  21.5, 94.2,  21.5, 93.9,  22, 93,  23, 91.7,  23.5, 91.4,  24, 90.3,  26.5, 87.5,
            28.6, 84.5,  33.4, 79.2,  34.3, 78.9,  35.3, 77.7,  37.9, 75.7,  41.1, 73.7,  42.5, 73.1,  43.3, 72.1,
            45.3, 70.8,  46.5, 69.1,  49.6, 65.8,  54.3, 61.2,  56.7, 59.5,  56.7, 58.8,  55.8, 56.3,  55.6, 55.9,
            55.3, 55.9,  54.8, 56.6,  54.7, 58.5,  54.5, 58.7,  54, 58.5,  54, 57.9,  53.8, 57.7,  53.2, 57.6,
            52.9, 57.3,  52.6, 57.3,  52.4, 57.6,  51.8, 57.5,  51.7, 57.3,  52.2, 56.1,  52.2, 55.4,  51.1, 55.3,
            51.1, 54.1,  50.8, 54.3,  50.4, 55,  49.8, 54.9,  50.1, 54,  49.2, 52.5,  49.8, 52.4,  50, 51.9,
            49.9, 51.4,  49.6, 51.4,  49, 51.9,  48.2, 53,  48, 52.8,  47.4, 53,  47.2, 52.6,  47.3, 51.7,
            47.1, 51.4,  46.5, 51.2,  45.4, 51.7,  45, 51.5,  45.5, 50.3,  45.3, 49.7,  44.9, 49.6,  44.7, 49.9,
            44.7, 50.2,  44.3, 51,  43.7, 51.5,  43, 50.9,  43.9, 50,  44.3, 49.4,  44.2, 49.2,  43.7, 49.1,
            42.9, 50,  42.2, 49.7,  42.1, 49.2,  41.2, 49,  41.3, 47.2,  39.8, 47.2,  39.8, 48.7,  38.9, 49.6,
            39.3, 51.5,  39.1, 53.2,  38.3, 55.3,  36.7, 56.8,  34.9, 57.8,  32.6, 57.8,  31.7, 57.5,  31.3, 57.7,
            31.4, 59,  30.6, 60.1,  30.6, 61.6,  30.1, 62.3,  29.1, 62.7,  28.2, 65.5,  26, 74,  26.2, 75.3,
            25.8, 76.3,  25.9, 77.5,  25.5, 78.5,  24.7, 79.4,  21.6, 90,  19.7, 91.9,  19.1, 92.1,  17.8, 91.5,
            17.1, 90.7,  16.7, 89.7,  16.9, 88.8,  16.7, 88.2,  14.6, 87.6,  13.9, 86.8,  13.2, 87.1,  12.6, 87.1,
            10.5, 86.5,  10, 86.3,  9.7, 85.8,  9.8, 84.9,  10.3, 83,  11, 82.5,  11.7, 82.6,  12.1, 81.8,
            12.6, 81.3,  12.4, 79.9,  11.8, 79.4,  11.7, 78.6,  12.1, 77.1,  12.6, 76.4,  13.2, 76.2,  15.1, 76.7,
            15.9, 77.1,  16.4, 77.8,  17.5, 77.4,  18.8, 78.1,  19.5, 78.1,  19.9, 77.6,  19.5, 76.4,  19.8, 75.1,
            20.5, 74.4,  20.7, 73.7,  21.4, 73.1,  22.2, 73.1,  23, 71.8,  23.5, 69.4,  23, 68.4,  24.8, 62.3,
            24.9, 61.4,  24.4, 59.9,  25.2, 58.5,  25, 57.3,  25.7, 56.2,  23.5, 55.4,  22.2, 54.1,  21.4, 52.5,
            21.3, 50.5,  21.3, 49.9,  22, 48.2,  22.4, 47.6,  23.8, 46.5,  18.7, 46.6,  11.2, 45.9,  6, 45.1,
            4.8, 45.5,  3.6, 46.7,  3.2, 46.7,  2.9, 46.4,  2.8, 46,  3.8, 42.4,  5.2, 41.4,  5.8, 40,
            7, 39.7,  7.6, 39.1,  8.6, 37.6,  8.8, 36,  10.3, 34.7,  14.2, 32.2,  17.3, 30.5,  20.8, 29,
            26.4, 27.2,  29.7, 24,  30.1, 23.3,  35.7, 23.5,  44, 22.8,  49.2, 21.9,  51.3, 22,  52.2, 21.6,
            54.3, 19.6,  55.6, 19.6,  57.7, 18.5,  59.5, 18.2,  61.2, 17.3,  62.5, 16.2,  62.9, 15.4,  63.9, 14.5,
            64.9, 13.2,  66.6, 11.6,  69.3, 9.5,  69.6, 9.5,  70.6, 10,  71.7, 10,  73.5, 9.5,  75.2, 8.5,
            76, 8.4,  77.4, 7.9,  78.8, 7.7,  80.1, 7,  81.2, 7.1,  84.5, 6.8,  85.5, 7.2,  87.4, 8.6,
            88.6, 9.9,  90.1, 12,  91.5, 14.6,  93.1, 19.2,  94.3, 25.3,  94.5, 28,
        ],
        [
            34.7, 54.4,  35.6, 53.3,  35.9, 52.3,  35.8, 51.5,  35.4, 50.5,  34.3, 49.6,  32.7, 50.4,  30.8, 50.5,
            29.9, 50.1,  28.1, 48.1,  27.3, 48.1,  25.8, 48.6,  24.7, 50,  24.6, 51.5,  25, 52.2,  26.2, 51.1,
            27.3, 51.1,  28.3, 51.8,  29, 53,  30.3, 53.6,  31.1, 52.7,  32, 52.2,  32.8, 52.3,  33.4, 52.6,
            34, 53.2,  34.4, 54.3,
        ],
    ]
}
