import Foundation
import MuninnCore

/// Made-up clipboard history. Nothing here comes from a real database.
enum SyntheticData {
    static func item(
        _ id: Int64, _ kind: ItemKind, _ preview: String?, bytes: Int64? = nil,
        ago: TimeInterval, app: String?, pinned: Bool = false, count: Int = 1
    ) -> ItemSummary {
        let at = Date().addingTimeInterval(-ago)
        return ItemSummary(
            id: id, kind: kind, preview: preview,
            // As the store does: text sizes come from the text; file references have none.
            byteSize: bytes ?? (kind == .text ? preview.map { Int64($0.utf8.count) } : nil),
            firstCapturedAt: at, lastCapturedAt: at, captureCount: count,
            isPinned: pinned, isProtected: false,
            sourceBundleID: nil, sourceAppName: app)
    }

    static let minute: TimeInterval = 60
    static let hour: TimeInterval = 3600
    static let day: TimeInterval = 86400

    /// A realistic mix, newest first.
    static var history: [ItemSummary] {
        [
            item(1, .text, "https://docs.example.com/webhooks/stripe#verifying-signatures", ago: 3, app: "Safari"),
            item(2, .text, "func handle(_ event: WebhookEvent) async throws {\n    try await store.save(event)\n}", ago: 2 * minute, app: "Xcode"),
            item(3, .image, nil, bytes: 1_843_200, ago: 6 * minute, app: "Screenshot"),
            item(4, .richText, "Quarterly notes — revenue up 12%, hiring paused until March", bytes: 4_812, ago: 18 * minute, app: "Pages"),
            item(5, .text, "ssh deploy@staging.example.net -p 2222", ago: 50 * minute, app: "Terminal", pinned: true, count: 14),
            item(6, .html, "Muninn: a clipboard history for the Mac that remembers everything", bytes: 12_340, ago: 1 * hour, app: "Safari"),
            item(7, .file, "invoice-2026-11.pdf", bytes: nil, ago: 2 * hour, app: "Finder"),
            item(8, .pdf, nil, bytes: 220_416, ago: 4 * hour, app: "Preview"),
            item(9, .text, "Odin's two ravens, Huginn and Muninn, fly over the world every day and come back at night to tell him everything they've seen and heard. Muninn is memory.", ago: 7 * hour, app: "Notes"),
            item(10, .text, "Grüße aus São Paulo — 東京で会いましょう ☕️", ago: 1 * day + hour, app: "Messages"),
            item(11, .text, "+1 (555) 010-4477", ago: 3 * day, app: "Contacts", pinned: true),
            item(12, .image, nil, bytes: 96_200, ago: 16 * day, app: nil),
            item(13, .text, "   \n\t  ", ago: 20 * day, app: "TextEdit"),
        ]
    }

    /// One item of every kind, including the ones with no text preview.
    static var everyKind: [ItemSummary] {
        [
            item(21, .text, "Plain text from a note", ago: 10, app: "Notes"),
            item(22, .richText, "Rich text with bold and links", bytes: 3_210, ago: 2 * minute, app: "Pages"),
            item(23, .richText, nil, bytes: 3_210, ago: 3 * minute, app: "Pages"),
            item(24, .html, "Web content with a text preview", bytes: 18_900, ago: 5 * minute, app: "Safari"),
            item(25, .html, nil, bytes: 18_900, ago: 6 * minute, app: "Safari"),
            item(26, .image, nil, bytes: 2_412_544, ago: 9 * minute, app: "Screenshot"),
            item(27, .pdf, nil, bytes: 512_000, ago: 12 * minute, app: "Preview"),
            item(28, .file, "design-notes.md", ago: 15 * minute, app: "Finder"),
            item(29, .file, nil, ago: 16 * minute, app: "Finder"),
            item(30, .other, nil, bytes: 640, ago: 20 * minute, app: "Figma"),
            item(31, .text, String(repeating: "A very long single line of copied text ", count: 8), ago: 30 * minute, app: "Terminal"),
        ]
    }
}
