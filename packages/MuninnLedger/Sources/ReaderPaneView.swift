import SwiftUI
import MuninnCore

/// The reader (§4): the selection shown as itself, never an inspector. Images
/// and PDFs show kind/size/app/time only — decoding is gated (§7), so this
/// slice never decodes.
struct ReaderPaneView: View {
    let selected: LedgerEntry?
    /// The selected clip with its whole text; nil while that is being read.
    let entry: LedgerEntry?
    /// Why the whole text couldn't be read; `entry` then holds only its start.
    let error: String?

    var body: some View {
        ZStack {
            Ledger.surface
            if let entry {
                content(entry)
            } else if selected != nil {
                Text("Reading…")
                    .font(.system(size: 13))
                    .foregroundStyle(Ledger.boneFaint)
            } else {
                Text("Select an entry")
                    .font(.system(size: 13))
                    .foregroundStyle(Ledger.boneFaint)
            }
        }
    }

    private func content(_ entry: LedgerEntry) -> some View {
        let kind = ReaderKind.of(entry)
        return VStack(alignment: .leading, spacing: 0) {
            ReaderHeader(entry: entry, kind: kind)
            Rectangle().fill(Ledger.border).frame(height: 1)
            if let error {
                Text("Only the start of this clip is shown. \(error)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Ledger.ember)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
            }
            ReaderBody(entry: entry, kind: kind)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

private struct ReaderHeader: View {
    let entry: LedgerEntry
    let kind: ReaderKind

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Suppressed when it would only repeat the body (short text/code), so
            // the reader never shows the same text as title and body.
            if let title = entry.readerTitle(kind: kind) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Ledger.bone)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(provenance)
                .font(.system(size: 11.5))
                .foregroundStyle(Ledger.boneDim)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The provenance line in ledger voice (§4): *Copied from Xcode, 14:02. Seen ×3.*
    private var provenance: String {
        var s = "Copied from \(entry.app ?? "an unknown app") · \(LedgerText.stamp(entry.capturedAt))"
        if entry.seenCount > 1 { s += " · seen ×\(entry.seenCount)" }
        return s
    }
}

private struct ReaderBody: View {
    let entry: LedgerEntry
    let kind: ReaderKind

    var body: some View {
        switch kind {
        case .text:
            ScrollView {
                Text(entry.text ?? "")
                    .font(.system(size: 14))
                    .lineSpacing(5)
                    .foregroundStyle(Ledger.bone)
                    .textSelection(.enabled)
                    .frame(maxWidth: 560, alignment: .leading)
                    .padding(20)
            }
        case .code:
            CodeView(text: entry.text ?? "")
        case .link:
            LinkView(url: entry.url ?? "")
        case .file:
            MetaView(lines: fileMeta, systemImage: "doc")
        case .image:
            OpaqueMatView(kind: entry.kind, label: "Image", meta: mediaMeta(ext: "PNG"))
        case .pdf:
            OpaqueMatView(kind: entry.kind, label: "PDF", meta: mediaMeta(ext: "PDF"))
        case .opaque:
            MetaView(lines: ["Nothing to show for this clip."], systemImage: "square.dashed")
        }
    }

    private var fileMeta: [String] {
        var lines: [String] = []
        if let name = entry.fileName { lines.append(name) }
        lines.append("File reference")
        return lines
    }

    private func mediaMeta(ext: String) -> [String] {
        var parts = [ext]
        if let bytes = entry.byteSize {
            parts.append(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
        }
        if let app = entry.app { parts.append(app) }
        parts.append(LedgerText.stamp(entry.capturedAt))
        return [parts.joined(separator: " · ")]
    }
}

/// Code in SF Mono with a line-number gutter (§4).
private struct CodeView: View {
    let text: String
    private var lines: [String] { text.components(separatedBy: "\n") }

    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .trailing, spacing: 3) {
                    ForEach(Array(lines.indices), id: \.self) { i in
                        Text("\(i + 1)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(Ledger.boneFaint)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(lines.indices), id: \.self) { i in
                        Text(lines[i].isEmpty ? " " : lines[i])
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(Ledger.bone)
                            .textSelection(.enabled)
                    }
                }
            }
            .padding(20)
        }
    }
}

/// A link as its full URL (§4). The host is the reader's header title, so it is
/// not repeated here — the body carries the full address.
private struct LinkView: View {
    let url: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "link")
                .font(.system(size: 13))
                .foregroundStyle(Ledger.boneDim)
            Text(url)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(Ledger.bone)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }
}

private struct MetaView: View {
    let lines: [String]
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 22))
                .foregroundStyle(Ledger.boneDim)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 13))
                    .foregroundStyle(Ledger.bone)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }
}

/// Images and PDFs on a neutral mat, kind/size/app/time only — never decoded.
private struct OpaqueMatView: View {
    let kind: ItemKind
    let label: String
    let meta: [String]

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Ledger.ink)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Ledger.border, lineWidth: 1))
                VStack(spacing: 8) {
                    Image(systemName: label == "PDF" ? "doc.richtext" : "photo")
                        .font(.system(size: 30))
                        .foregroundStyle(Ledger.boneFaint)
                    Text(label)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Ledger.boneDim)
                }
            }
            .frame(height: 180)

            ForEach(Array(meta.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 12))
                    .foregroundStyle(Ledger.boneDim)
                    .multilineTextAlignment(.center)
            }
            Text("Not decoded — gated until the sandboxed worker (design §7).")
                .font(.system(size: 11))
                .foregroundStyle(Ledger.boneFaint)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(20)
    }
}
