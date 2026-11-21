import AppKit
import SwiftUI

/// The template image a status item would use, with pixel-exact 1x and 2x reps.
@MainActor
func ravenTemplateImage(_ pose: RavenPose, points: CGFloat = 18) -> NSImage {
    let image = NSImage(size: NSSize(width: points, height: points))
    for scale in [1.0, 2.0] {
        let renderer = ImageRenderer(content: RavenMark(pose: pose, color: .black).frame(width: points, height: points))
        renderer.scale = scale
        if let cg = renderer.cgImage {
            let rep = NSBitmapImageRep(cgImage: cg)
            rep.size = NSSize(width: points, height: points)
            image.addRepresentation(rep)
        }
    }
    image.isTemplate = true
    image.accessibilityDescription = pose.accessibilityLabel
    return image
}

@MainActor
func ravenBitmap(_ pose: RavenPose, scale: CGFloat, points: CGFloat = 18) -> CGImage? {
    let renderer = ImageRenderer(content: RavenMark(pose: pose, color: .black).frame(width: points, height: points))
    renderer.scale = scale
    return renderer.cgImage
}

@MainActor
func keyRavenImage(_ pose: RavenPose, ink: Color, points: CGFloat = 18) -> NSImage {
    let image = NSImage(size: NSSize(width: points, height: points))
    for scale in [1.0, 2.0] {
        let renderer = ImageRenderer(content: KeyRavenMark(eye: KeyEye.forPose(pose), ink: ink).frame(width: points, height: points))
        renderer.scale = scale
        if let cg = renderer.cgImage {
            let rep = NSBitmapImageRep(cgImage: cg)
            rep.size = NSSize(width: points, height: points)
            image.addRepresentation(rep)
        }
    }
    return image
}

/// The keeper can't be a template image (template images are one colour, and
/// its eye is red), so the button gets the variant for the menu bar's
/// current appearance and swaps it when that changes.
@MainActor
final class AppearanceSwappingButtonImage {
    let light: NSImage
    let dark: NSImage
    init(light: NSImage, dark: NSImage) { self.light = light; self.dark = dark }

    func image(for appearance: NSAppearance) -> NSImage {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
    }
}

/// Puts the menu bar states in the real menu bar.
@MainActor
final class LiveStatusItems: ObservableObject {
    @Published var isShowing = false {
        didSet { isShowing ? show() : hide() }
    }
    @Published var isShowingKeeper = false {
        didSet { isShowingKeeper ? showKeeper() : hideKeeper() }
    }
    private var items: [NSStatusItem] = []
    private var keeperItems: [(NSStatusItem, AppearanceSwappingButtonImage)] = []
    private var appearanceObservations: [NSKeyValueObservation] = []

    private func show() {
        hide()
        for pose in RavenPose.allCases.reversed() {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = ravenTemplateImage(pose)
            item.button?.toolTip = pose.accessibilityLabel
            items.append(item)
        }
    }

    private func hide() {
        for item in items { NSStatusBar.system.removeStatusItem(item) }
        items.removeAll()
    }

    private func showKeeper() {
        hideKeeper()
        for pose in RavenPose.allCases.reversed() {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let images = AppearanceSwappingButtonImage(
                light: keyRavenImage(pose, ink: .black.opacity(0.85)),
                dark: keyRavenImage(pose, ink: .white))
            if let button = item.button {
                button.image = images.image(for: button.effectiveAppearance)
                button.toolTip = pose.accessibilityLabel
                button.setAccessibilityLabel(pose.accessibilityLabel)
                appearanceObservations.append(button.observe(\.effectiveAppearance) { button, _ in
                    MainActor.assumeIsolated {
                        button.image = images.image(for: button.effectiveAppearance)
                    }
                })
            }
            keeperItems.append((item, images))
        }
    }

    private func hideKeeper() {
        appearanceObservations.removeAll()
        for (item, _) in keeperItems { NSStatusBar.system.removeStatusItem(item) }
        keeperItems.removeAll()
    }
}

struct AppIconSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            ForEach(IconVariant.allCases) { variant in
                VStack(alignment: .leading, spacing: 10) {
                    Text(variant.title).font(.headline)
                    Text(variant.summary).font(.callout).foregroundStyle(.secondary)
                        .frame(maxWidth: 720, alignment: .leading)
                    HStack(spacing: 16) {
                        ForEach([Look.light, Look.dark]) { look in
                            HStack(alignment: .bottom, spacing: 18) {
                                AppIconView(variant: variant).frame(width: 192, height: 192)
                                ForEach([128, 64, 32, 16], id: \.self) { pt in
                                    VStack(spacing: 6) {
                                        AppIconView(variant: variant).frame(width: CGFloat(pt), height: CGFloat(pt))
                                        Text("\(pt) pt").font(.caption2).foregroundStyle(look == .light ? .black.opacity(0.55) : .white.opacity(0.6))
                                    }
                                }
                            }
                            .padding(18)
                            .background(look == .light ? Color(white: 0.91) : Color(white: 0.13),
                                        in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }
        }
    }
}

/// A slice of menu bar with neighbouring system icons, so the raven is judged in context.
struct MenuBarStrip: View {
    let look: Look
    var highlighted: RavenPose? = nil

    private var ink: Color { look == .light ? .black : .white }
    private var bar: Color { look == .light ? Color(white: 0.95) : Color(white: 0.17) }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(["cloud", "music.note"], id: \.self) { name in
                Image(systemName: name).font(.system(size: 14)).frame(width: 30, height: 24)
            }
            Image(systemName: "doc.on.clipboard").font(.system(size: 14)).frame(width: 30, height: 24)
                .overlay(alignment: .bottom) { Text("now").font(.system(size: 6)).offset(y: 6) }
            ForEach(RavenPose.allCases) { pose in
                RavenMark(pose: pose, color: ink)
                    .frame(width: 18, height: 18)
                    .frame(width: 30, height: 24)
                    .background {
                        if highlighted == pose {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(look == .light ? Color.black.opacity(0.11) : Color.white.opacity(0.22))
                                .frame(width: 28, height: 22)
                        }
                    }
                    .accessibilityLabel(pose.accessibilityLabel)
            }
            ForEach(["wifi", "battery.75percent", "magnifyingglass", "switch.2"], id: \.self) { name in
                Image(systemName: name).font(.system(size: 14)).frame(width: 30, height: 24)
            }
            Text("Sat 21 Nov  16:20").font(.system(size: 13)).padding(.horizontal, 8)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 8)
        .background(bar)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct PixelPreview: View {
    let pose: RavenPose
    let scale: CGFloat
    let look: Look

    var body: some View {
        let magnify: CGFloat = scale == 1 ? 6 : 3
        ZStack {
            Rectangle().fill(look == .light ? Color(white: 0.95) : Color(white: 0.17))
            if let cg = ravenBitmap(pose, scale: scale) {
                Image(decorative: cg, scale: 1)
                    .renderingMode(.template)
                    .interpolation(.none)
                    .resizable()
                    .foregroundStyle(look == .light ? Color.black : Color.white)
            }
        }
        .frame(width: 18 * scale * magnify, height: 18 * scale * magnify)
        .overlay(alignment: .bottomTrailing) {
            Text(scale == 1 ? "@1x · 18 px" : "@2x · 36 px")
                .font(.system(size: 9)).padding(3)
                .foregroundStyle(look == .light ? Color.black.opacity(0.5) : Color.white.opacity(0.6))
        }
    }
}

/// The keeper in the menu bar: one pose, the eye carries the state.
struct KeeperMenuBarStrip: View {
    let look: Look
    var highlighted: RavenPose? = nil
    private var ink: Color { look == .light ? .black.opacity(0.85) : .white }
    private var bar: Color { look == .light ? Color(white: 0.95) : Color(white: 0.17) }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(["cloud", "music.note"], id: \.self) { name in
                Image(systemName: name).font(.system(size: 14)).frame(width: 30, height: 24)
            }
            ForEach(RavenPose.allCases) { pose in
                KeyRavenMark(eye: KeyEye.forPose(pose), ink: ink)
                    .frame(width: 18, height: 18)
                    .frame(width: 30, height: 24)
                    .background {
                        if highlighted == pose {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(look == .light ? Color.black.opacity(0.11) : Color.white.opacity(0.22))
                                .frame(width: 28, height: 22)
                        }
                    }
                    .accessibilityLabel(pose.accessibilityLabel)
            }
            ForEach(["wifi", "battery.75percent", "magnifyingglass", "switch.2"], id: \.self) { name in
                Image(systemName: name).font(.system(size: 14)).frame(width: 30, height: 24)
            }
            Text("Sat 21 Nov  16:20").font(.system(size: 13)).padding(.horizontal, 8)
        }
        .foregroundStyle(look == .light ? Color.black : Color.white)
        .padding(.horizontal, 8)
        .background(bar)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct KeeperPixelPreview: View {
    let pose: RavenPose
    let scale: CGFloat
    let look: Look

    var body: some View {
        let magnify: CGFloat = scale == 1 ? 6 : 3
        let renderer = ImageRenderer(content: KeyRavenMark(eye: KeyEye.forPose(pose), ink: look == .light ? .black.opacity(0.85) : .white).frame(width: 18, height: 18))
        renderer.scale = scale
        return ZStack {
            Rectangle().fill(look == .light ? Color(white: 0.95) : Color(white: 0.17))
            if let cg = renderer.cgImage {
                Image(decorative: cg, scale: 1).interpolation(.none).resizable()
            }
        }
        .frame(width: 18 * scale * magnify, height: 18 * scale * magnify)
    }
}

struct KeeperMenuBarSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("D · Keeper in the menu bar: the same pose in every state; the eye shows the state by colour and shape (open red, shut, empty, wide amber), so it doesn't rely on seeing red. Because the eye is coloured this isn't a template image: Muninn draws a light-bar and a dark-bar version and swaps them.")
                .font(.callout).foregroundStyle(.secondary).frame(maxWidth: 900, alignment: .leading)
            KeeperMenuBarStrip(look: .light, highlighted: .recording)
            KeeperMenuBarStrip(look: .dark, highlighted: .paused)
            HStack(alignment: .top, spacing: 18) {
                ForEach(RavenPose.allCases) { pose in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pose.title).font(.headline)
                        Text(KeyEye.forPose(pose).title).font(.caption).foregroundStyle(.secondary)
                        KeeperPixelPreview(pose: pose, scale: 1, look: .light)
                        KeeperPixelPreview(pose: pose, scale: 2, look: .dark)
                    }
                }
            }
        }
    }
}

struct MenuBarSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("In context: 18 pt marks among system icons; \"now\" is today's SF Symbol. The highlighted one shows the clicked state.")
                .font(.callout).foregroundStyle(.secondary)
            MenuBarStrip(look: .light, highlighted: .recording)
            MenuBarStrip(look: .dark, highlighted: .paused)
            Text("Pixel grid: the bitmaps a template image would carry, magnified without smoothing. The cuts must stay open at @1x on an external display.")
                .font(.callout).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 18) {
                ForEach(RavenPose.allCases) { pose in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pose.title).font(.headline)
                        Text(pose.pose).font(.caption).foregroundStyle(.secondary)
                        PixelPreview(pose: pose, scale: 1, look: .light)
                        PixelPreview(pose: pose, scale: 2, look: .dark)
                        Text("a11y: \"\(pose.accessibilityLabel)\"").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

struct IconLabPage: View {
    @ObservedObject var live: LiveStatusItems

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Scratched raven").font(.largeTitle.bold())
                Text("Exploration drawn in code from docs/brand.md: ink, bone and one ember accent; recognizable before it's detailed. Small sizes use a separate reduced drawing, not a downscale. The terminal ASCII raven (muninn.md) isn't part of this.")
                    .foregroundStyle(.secondary).frame(maxWidth: 760, alignment: .leading)

                Text("App icon").font(.title2.bold())
                AppIconSheet()

                Text("Menu bar icon").font(.title2.bold())
                Toggle("Show D · Keeper's four states in the real menu bar", isOn: $live.isShowingKeeper)
                KeeperMenuBarSheet()
                Divider()
                Text("Earlier exploration: the state shown by pose").font(.headline)
                Toggle("Show the four poses in the real menu bar (template images)", isOn: $live.isShowing)
                MenuBarSheet()
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
