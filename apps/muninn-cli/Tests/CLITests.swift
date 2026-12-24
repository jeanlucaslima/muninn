import Testing
import Foundation
import MuninnCore
import MuninnIPC

// Runs the real `muninn` binary against a mock helper on a temporary socket
// (MUNINN_SOCKET_PATH, read only in DEBUG builds). No real helper or data.

struct CLIResult {
    let stdout: String
    let stderr: String
    let exitCode: Int32
}

/// The `muninn` built alongside these tests. The test bundle sits in the same
/// products directory whatever the scratch path (scripts/check.sh uses
/// .build/check), so look there first instead of trusting .build/debug, which
/// may be missing or hold an older binary.
func cliPath() -> String {
    let fm = FileManager.default
    // This code's own image is inside MuninnCLITests.xctest; `muninn` is its sibling.
    var info = Dl_info()
    if dladdr(#dsohandle, &info) != 0, let name = info.dli_fname {
        var url = URL(fileURLWithPath: String(cString: name))
        while url.pathComponents.count > 1, url.pathExtension != "xctest" {
            url.deleteLastPathComponent()
        }
        if url.pathExtension == "xctest" {
            let candidate = url.deletingLastPathComponent().appendingPathComponent("muninn").path
            if fm.isExecutableFile(atPath: candidate) { return candidate }
        }
    }
    let candidate = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("muninn").path
    return fm.fileExists(atPath: candidate) ? candidate : ".build/debug/muninn"
}

/// Runs the CLI without blocking a Swift Concurrency thread: the mock
/// helper's handler needs those threads to answer while the CLI waits.
func runCLI(_ arguments: [String], socketPath: String? = nil, timeout: Duration = .seconds(10)) async -> CLIResult {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: cliPath())
    process.arguments = arguments
    var env = ProcessInfo.processInfo.environment
    // Never fall through to a real helper: default to a socket nobody listens on.
    env["MUNINN_SOCKET_PATH"] = socketPath ?? "/tmp/mn-none-\(UUID().uuidString.prefix(8)).sock"
    process.environment = env

    let stdoutPipe = Pipe()
    let stderrPipe = Pipe()
    process.standardOutput = stdoutPipe
    process.standardError = stderrPipe

    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
        process.terminationHandler = { _ in continuation.resume() }
        do {
            try process.run()
        } catch {
            // Nothing will ever write to the pipes: close them so the reads
            // below return, and fail loudly instead of hanging.
            process.terminationHandler = nil
            try? stdoutPipe.fileHandleForWriting.close()
            try? stderrPipe.fileHandleForWriting.close()
            Issue.record("couldn't launch \(cliPath()): \(error)")
            continuation.resume()
        }
        let watchdog = Task {
            try? await Task.sleep(for: timeout)
            if process.isRunning { process.terminate() }
        }
        _ = watchdog
    }

    return CLIResult(
        stdout: String(decoding: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self),
        stderr: String(decoding: stderrPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self),
        // A process that never launched has no status (asking would raise).
        exitCode: process.processIdentifier == 0 ? -1 : process.terminationStatus
    )
}

struct Envelope<P: Decodable>: Decodable { let params: P }

/// Records the requests a mock helper received.
actor RequestLog {
    private(set) var requests: [Data] = []
    func append(_ data: Data) { requests.append(data) }
    func last<P: Decodable>(as type: P.Type) throws -> P? {
        guard let data = requests.last else { return nil }
        return try MuninnJSON.decoder().decode(Envelope<P>.self, from: data).params
    }
    var methods: [String] {
        requests.compactMap { try? MuninnJSON.decoder().decode(IPCRequestHeader.self, from: $0).method }
    }
}

/// A mock helper that answers each method with a canned response.
final class MockHelper {
    let socketPath = "/tmp/mn-cli-\(UUID().uuidString.prefix(8)).sock"
    let log = RequestLog()
    private let server: IPCServer

    convenience init(_ responses: [IPCMethod: Data]) throws {
        try self.init { method, _ in responses[method] }
    }

    /// Answers each request from `respond`; nil means "unmocked".
    init(_ respond: @escaping @Sendable (IPCMethod, Data) async -> Data?) throws {
        let log = self.log
        server = IPCServer(socketPath: socketPath) { data in
            await log.append(data)
            let method = (try? MuninnJSON.decoder().decode(IPCRequestHeader.self, from: data)).flatMap { IPCMethod(rawValue: $0.method) }
            if let method, let response = await respond(method, data) { return response }
            return encode(IPCResponse<NoParams>.failure(IPCFailure(.unsupported, "unmocked")))
        }
        try server.start()
    }

    deinit { server.stop() }

    func run(_ arguments: [String]) async -> CLIResult {
        await runCLI(arguments, socketPath: socketPath)
    }
}

func encode<T: Codable & Sendable>(_ response: IPCResponse<T>) -> Data {
    try! MuninnJSON.encoder().encode(response)
}

func ok<T: Codable & Sendable>(_ value: T) -> Data { encode(IPCResponse.success(value)) }
func failure(_ code: IPCErrorCode, _ message: String) -> Data { encode(IPCResponse<NoParams>.failure(IPCFailure(code, message))) }

let at = Date(timeIntervalSince1970: 1_800_000_000)

func item(_ id: Int64, _ preview: String?, kind: ItemKind = .text, pinned: Bool = false, bytes: Int64? = nil) -> ItemSummary {
    ItemSummary(id: id, kind: kind, preview: preview, byteSize: bytes ?? preview.map { Int64($0.utf8.count) },
                firstCapturedAt: at, lastCapturedAt: at, captureCount: 1, isPinned: pinned,
                isProtected: false, sourceBundleID: nil, sourceAppName: "Notes")
}

func json(_ text: String) throws -> [String: Any] {
    try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
}

// MARK: - Arguments and transport

@Suite("CLI arguments")
struct ArgumentTests {
    @Test func helpAndVersion() async {
        #expect(await runCLI([]).stdout.contains("Usage:"))
        #expect(await runCLI(["help"]).exitCode == 0)
        let version = await runCLI(["--version"])
        #expect(version.exitCode == 0)
        #expect(version.stdout.hasPrefix("muninn 2."))
    }

    @Test(arguments: [
        ["teleport"], ["get"], ["get", "abc"], ["get", "0"], ["copy"], ["pin", "1", "2"],
        ["list", "--limit", "0"], ["list", "--limit"], ["list", "--limit", "5", "--all"],
        ["list", "--bogus"], ["search"], ["search", "--type", "spreadsheet"],
        ["search", "--since", "yesterday-ish"], ["status", "extra"],
        ["paste"], ["paste", "3", "--as", "spreadsheet"], ["paste", "3", "--as"],
        ["doctor", "now"], ["debug"], ["debug", "receive"],
    ])
    func usageErrorsExit1WithNothingOnStdout(arguments: [String]) async {
        let result = await runCLI(arguments)
        #expect(result.exitCode == 1, "\(arguments)")
        #expect(result.stdout.isEmpty)
        #expect(result.stderr.contains("muninn:"))
    }

    @Test func usageErrorInJSONModeIsAnErrorObjectOnStderr() async throws {
        let result = await runCLI(["get", "--json"])
        #expect(result.exitCode == 1)
        #expect(result.stdout.isEmpty)
        let error = try json(result.stderr)["error"] as? [String: Any]
        #expect(error?["code"] as? String == "usage")
    }

    @Test func unreachableHelperExits3() async throws {
        let result = await runCLI(["status"])
        #expect(result.exitCode == 3)
        #expect(result.stdout.isEmpty)
        #expect(result.stderr.contains("can't reach"))

        let jsonResult = await runCLI(["status", "--json"])
        #expect(jsonResult.exitCode == 3)
        #expect(try (json(jsonResult.stderr)["error"] as? [String: Any])?["code"] as? String == "helper_unreachable")
    }
}

// MARK: - Commands

@Suite("CLI list and search")
struct ListSearchTests {
    @Test func listPrintsATableAndNoticesTruncation() async throws {
        let helper = try MockHelper([.list: ok(ItemPage(items: [item(2, "second  item\nwith lines", pinned: true), item(1, "first")], total: 5, hasMore: true))])
        let result = await helper.run(["list"])
        #expect(result.exitCode == 0)
        let lines = result.stdout.split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines[0].hasPrefix("#2"))
        #expect(lines[0].contains("second item with lines"))
        #expect(lines[0].contains("📌"))
        #expect(result.stderr.contains("showing 2 of 5"))
    }

    @Test func previewsAreCutAtWidthAndMarked() async throws {
        let helper = try MockHelper([.list: ok(ItemPage(items: [item(1, String(repeating: "x", count: 300))], total: 1, hasMore: false))])
        let result = await helper.run(["list", "--width", "60"])
        let line = try #require(result.stdout.split(separator: "\n").first)
        #expect(line.count <= 60)
        #expect(line.hasSuffix("…"))
        #expect(result.stderr.isEmpty)
    }

    @Test func listJSONCarriesSchemaVersionTotalAndHasMore() async throws {
        let helper = try MockHelper([.list: ok(ItemPage(items: [item(1, "a")], total: 1, hasMore: false))])
        let result = await helper.run(["list", "--json", "--limit", "7"])
        #expect(result.exitCode == 0)
        #expect(result.stderr.isEmpty)
        let output = try json(result.stdout)
        #expect(output["schemaVersion"] as? Int == MuninnProtocol.cliSchemaVersion)
        #expect(output["total"] as? Int == 1)
        #expect(output["hasMore"] as? Bool == false)
        let first = try #require((output["items"] as? [[String: Any]])?.first)
        #expect(first["lastCapturedAt"] as? String == "2027-01-15T08:00:00.000Z")
        #expect(try await helper.log.last(as: SearchRequest.self)?.limit == 7)
    }

    @Test func listAllSendsNoLimit() async throws {
        let helper = try MockHelper([.list: ok(ItemPage(items: [], total: 0, hasMore: false))])
        let result = await helper.run(["list", "--all"])
        #expect(result.exitCode == 0)
        #expect(result.stdout.isEmpty)
        #expect(result.stderr.contains("No items"))
        let request = try await helper.log.last(as: SearchRequest.self)
        #expect(request != nil)
        #expect(request?.limit == nil)
    }

    @Test func searchSendsQueryAndFilters() async throws {
        let helper = try MockHelper([.search: ok(ItemPage(items: [item(3, "deploy log")], total: 1, hasMore: false))])
        let result = await helper.run(["search", "deploy", "log", "--app", "Terminal", "--type", "text",
                                 "--pinned", "--since", "2026-11-01T00:00:00Z", "--until", "2d"])
        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("deploy log"))
        let request = try #require(try await helper.log.last(as: SearchRequest.self))
        #expect(request.query == "deploy log")
        #expect(request.app == "Terminal")
        #expect(request.type == "text")
        #expect(request.pinned == true)
        #expect(request.since == MuninnJSON.parseISO8601("2026-11-01T00:00:00Z"))
        let until = try #require(request.until)
        #expect(abs(until.timeIntervalSinceNow + 2 * 86400) < 60)
    }

    @Test func filterOnlySearchIsAllowed() async throws {
        let helper = try MockHelper([.search: ok(ItemPage(items: [], total: 0, hasMore: false))])
        #expect(await helper.run(["search", "--type", "image"]).exitCode == 0)
        #expect(try await helper.log.last(as: SearchRequest.self)?.query == nil)
    }

    @Test func nonTextItemsAreDescribed() async throws {
        let helper = try MockHelper([.list: ok(ItemPage(items: [
            item(1, nil, kind: .image, bytes: 2048), item(2, "report.pdf (+2 more)", kind: .file),
        ], total: 2, hasMore: false))])
        let out = await helper.run(["list"]).stdout
        #expect(out.contains("[image 2 KB]"))
        #expect(out.contains("[file] report.pdf (+2 more)"))
    }
}

@Suite("CLI item commands")
struct ItemCommandTests {
    let detail = ItemDetail(
        summary: item(5, "line one"),
        representations: [RepresentationInfo(id: 1, uti: "public.utf8-plain-text", role: .primary, byteSize: 17, omitted: nil, assetID: nil, url: nil)],
        text: "line one\nline two")

    @Test func getPrintsExactContentWithNoAddedNewline() async throws {
        let helper = try MockHelper([.get: ok(detail)])
        let result = await helper.run(["get", "5"])
        #expect(result.exitCode == 0)
        #expect(result.stdout == "line one\nline two")
    }

    @Test func getJSONIsTheFullDetail() async throws {
        let helper = try MockHelper([.get: ok(detail)])
        let output = try json(await helper.run(["get", "5", "--json"]).stdout)
        #expect(output["text"] as? String == "line one\nline two")
        #expect(output["schemaVersion"] as? Int == 1)
        #expect((output["representations"] as? [[String: Any]])?.first?["uti"] as? String == "public.utf8-plain-text")
    }

    @Test func getOfANonTextItemListsRepresentations() async throws {
        let image = ItemDetail(summary: item(6, nil, kind: .image, bytes: 10),
                               representations: [RepresentationInfo(id: 1, uti: "public.png", role: .primary, byteSize: nil, omitted: .size, assetID: nil, url: nil)],
                               text: nil)
        let helper = try MockHelper([.get: ok(image)])
        let out = await helper.run(["get", "6"]).stdout
        #expect(out.contains("[image"))
        #expect(out.contains("public.png  primary  omitted: size"))
    }

    @Test func notFoundExits2WithStderrOnly() async throws {
        let helper = try MockHelper([.get: failure(.notFound, "item 9 not found")])
        let human = await helper.run(["get", "9"])
        #expect(human.exitCode == 2)
        #expect(human.stdout.isEmpty)
        #expect(human.stderr == "muninn: item 9 not found\n")

        let machine = await helper.run(["get", "9", "--json"])
        #expect(machine.exitCode == 2)
        #expect(machine.stdout.isEmpty)
        let error = try json(machine.stderr)["error"] as? [String: Any]
        #expect(error?["code"] as? String == "not_found")
    }

    @Test(arguments: [
        (["copy", "4"], IPCMethod.copy, "copied #4"),
        (["pin", "4"], .pin, "pinned #4"),
        (["unpin", "4"], .unpin, "unpinned #4"),
        (["delete", "4"], .delete, "deleted #4"),
    ])
    func itemCommands(arguments: [String], method: IPCMethod, expected: String) async throws {
        let helper = try MockHelper([method: ok(ItemRef(id: 4))])
        let result = await helper.run(arguments)
        #expect(result.exitCode == 0)
        #expect(result.stdout == expected + "\n")
        #expect(await helper.log.methods == [method.rawValue])
        #expect(try await helper.log.last(as: ItemIDParams.self) == ItemIDParams(id: 4))

        let jsonOut = try json(await helper.run(arguments + ["--json"]).stdout)
        #expect(jsonOut["id"] as? Int == 4)
    }

    @Test func historyListsEvents() async throws {
        let events = [CaptureEventInfo(id: 1, capturedAt: at, source: SourceApp(bundleID: "com.apple.Safari", name: "Safari", confidence: .high), changeCount: 3, availableTypes: ["public.html"])]
        let helper = try MockHelper([.history: ok(HistoryInfo(id: 5, events: events))])
        let result = await helper.run(["history", "5"])
        #expect(result.stdout.contains("Safari (high)"))
        let output = try json(await helper.run(["history", "5", "--json"]).stdout)
        #expect((output["events"] as? [[String: Any]])?.count == 1)
    }
}

@Suite("CLI helper state")
struct HelperStateTests {
    @Test func statusShowsCounters() async throws {
        var counters = CaptureCounters()
        counters.missedChanges = 4
        let status = StatusInfo(protocolVersion: 2, itemCount: 12, isPaused: false, uptimeSeconds: 60,
                                dataDirectory: "/tmp/x", isDevBuild: true, counters: counters,
                                lastCaptureAt: nil, databaseBytes: 2048, helperMemoryBytes: 10 << 20)
        let helper = try MockHelper([.status: ok(status)])
        let out = await helper.run(["status"]).stdout
        #expect(out.contains("items:     12"))
        #expect(out.contains("missed 4"))
        #expect(out.contains("(dev build)"))
        #expect(out.contains("nothing captured yet"))
        #expect(out.contains("2 KB"))
        #expect(out.contains("protocol \(MuninnProtocol.version)"))
        let output = try json(await helper.run(["status", "--json"]).stdout)
        #expect((output["counters"] as? [String: Any])?["missedChanges"] as? Int == 4)
    }

    @Test func pauseAndResume() async throws {
        let helper = try MockHelper([.pause: ok(PausedState(isPaused: true)), .resume: ok(PausedState(isPaused: false))])
        #expect(await helper.run(["pause"]).stdout == "capture paused\n")
        #expect(await helper.run(["resume"]).stdout == "capture resumed\n")
    }

    @Test(arguments: [(IPCErrorCode.internal, Int32(7)), (.incompatible, 8), (.busy, 9), (.invalidRequest, 1)])
    func helperErrorsMapToExitCodes(code: IPCErrorCode, exit: Int32) async throws {
        let helper = try MockHelper([.status: failure(code, "boom")])
        let result = await helper.run(["status"])
        #expect(result.exitCode == exit)
        #expect(result.stdout.isEmpty)
        #expect(result.stderr.contains("boom"))
    }

    @Test func garbledResponseIsIncompatible() async throws {
        let helper = try MockHelper([.status: Data("{\"version\":1}".utf8)])
        #expect(await helper.run(["status"]).exitCode == 8)
    }
}

// MARK: - paste, doctor, debug send, limits

@Suite("CLI paste")
struct PasteTests {
    @Test func pasteWritesExactBytesAcrossChunks() async throws {
        // Bytes that aren't valid UTF-8 must come through untouched.
        let bytes = Data([0xFF, 0x00, 0x0A, 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])
        let parts = [bytes.prefix(4), bytes.dropFirst(4).prefix(4), bytes.dropFirst(8)].map { Data($0) }
        let helper = try MockHelper { method, data in
            guard method == .payload,
                  let request = try? MuninnJSON.decoder().decode(Envelope<PayloadRequest>.self, from: data).params,
                  parts.indices.contains(request.chunk) else { return nil }
            return ok(PayloadChunk(id: request.id, representationID: 77, uti: "public.png", byteSize: Int64(bytes.count),
                                   chunk: request.chunk, chunkCount: parts.count, data: parts[request.chunk]))
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cliPath())
        process.arguments = ["paste", "8", "--as", "image"]
        var env = ProcessInfo.processInfo.environment
        env["MUNINN_SOCKET_PATH"] = helper.socketPath
        process.environment = env
        let out = Pipe()
        process.standardOutput = out
        process.standardError = Pipe()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            process.terminationHandler = { _ in continuation.resume() }
            try? process.run()
        }
        #expect(process.terminationStatus == 0)
        #expect(out.fileHandleForReading.readDataToEndOfFile() == bytes)

        let requests = try await helper.log.requests.map { try MuninnJSON.decoder().decode(Envelope<PayloadRequest>.self, from: $0).params }
        #expect(requests == [
            PayloadRequest(id: 8, as: "image"),
            PayloadRequest(id: 8, representationID: 77, chunk: 1),
            PayloadRequest(id: 8, representationID: 77, chunk: 2),
        ])
    }

    @Test func pasteErrorsGoToStderrWithStableExitCodes() async throws {
        let helper = try MockHelper([.payload: failure(.unsupported, "item 3's representation wasn't stored (omitted: size)")])
        let result = await helper.run(["paste", "3"])
        #expect(result.exitCode == 1)
        #expect(result.stdout.isEmpty)
        #expect(result.stderr.contains("omitted: size"))

        let missing = try MockHelper([.payload: failure(.notFound, "item 3 has no image representation")])
        #expect(await missing.run(["paste", "3", "--as", "image"]).exitCode == 2)
    }

    @Test func aChunkFromAnotherRepresentationIsAnInternalError() async throws {
        let helper = try MockHelper { method, data in
            guard method == .payload,
                  let request = try? MuninnJSON.decoder().decode(Envelope<PayloadRequest>.self, from: data).params else { return nil }
            return ok(PayloadChunk(id: 1, representationID: request.chunk == 0 ? 5 : 6, uti: "public.png", byteSize: 2,
                                   chunk: request.chunk, chunkCount: 2, data: Data([1])))
        }
        let result = await helper.run(["paste", "1"])
        #expect(result.exitCode == 7)
        #expect(result.stderr.contains("wrong chunk"))
    }
}

@Suite("CLI doctor")
struct DoctorTests {
    func diagnostics(paused: Bool = false, storeErrors: Int = 0, check: [String] = ["ok"]) -> DiagnosticsInfo {
        var counters = CaptureCounters()
        counters.storeErrors = storeErrors
        return DiagnosticsInfo(protocolVersion: MuninnProtocol.version, isDevBuild: true, databaseCheck: check,
                               searchIndexError: nil, staleIndexItems: 0, isPaused: paused, lastCaptureAt: at,
                               counters: counters, databaseBytes: 4096, freeDiskBytes: 1 << 30, helperMemoryBytes: 20 << 20)
    }

    func statuses(_ stdout: String) throws -> [String: String] {
        let checks = try #require(try json(stdout)["checks"] as? [[String: Any]])
        return Dictionary(uniqueKeysWithValues: checks.map { ($0["id"] as? String ?? "", $0["status"] as? String ?? "") })
    }

    @Test func healthyHelperPassesAndUnbuiltChecksAreSkippedNotFaked() async throws {
        let helper = try MockHelper([.hello: ok(HelloInfo(protocolVersion: MuninnProtocol.version)), .diagnostics: ok(diagnostics())])
        let human = await helper.run(["doctor"])
        #expect(human.exitCode == 0)
        #expect(human.stdout.contains("✓ Helper reachable"))
        #expect(human.stdout.contains("– Helper registered with SMAppService"))
        #expect(!human.stdout.contains("✗"))

        let machine = await helper.run(["doctor", "--json"])
        #expect(machine.exitCode == 0)
        #expect(try json(machine.stdout)["healthy"] as? Bool == true)
        let s = try statuses(machine.stdout)
        #expect(s["helper"] == "pass")
        #expect(s["database"] == "pass")
        #expect(s["capture"] == "pass")
        #expect(s["install"] == "skip")
        #expect(s["jobs"] == "skip")
    }

    @Test(arguments: [(true, 0, ["ok"], "capture"), (false, 2, ["ok"], "capture"), (false, 0, ["row 3 missing"], "database")])
    func problemsExit5WithAFix(paused: Bool, storeErrors: Int, check: [String], failing: String) async throws {
        let helper = try MockHelper([.hello: ok(HelloInfo(protocolVersion: MuninnProtocol.version)),
                                     .diagnostics: ok(diagnostics(paused: paused, storeErrors: storeErrors, check: check))])
        let result = await helper.run(["doctor"])
        #expect(result.exitCode == 5)
        #expect(result.stdout.contains("✗"))
        #expect(result.stdout.contains("fix:"))
        #expect(try statuses(await helper.run(["doctor", "--json"]).stdout)[failing] == "fail")
    }

    @Test func deniedClipboardAccessFailsTheCaptureCheck() async throws {
        let d = DiagnosticsInfo(protocolVersion: MuninnProtocol.version, isDevBuild: true, databaseCheck: ["ok"],
                                searchIndexError: nil, staleIndexItems: 0, isPaused: false, lastCaptureAt: nil,
                                counters: CaptureCounters(), databaseBytes: 1, freeDiskBytes: nil, helperMemoryBytes: nil,
                                clipboardAccess: .denied)
        let helper = try MockHelper([.hello: ok(HelloInfo(protocolVersion: MuninnProtocol.version)), .diagnostics: ok(d)])
        let result = await helper.run(["doctor"])
        #expect(result.exitCode == 5)
        #expect(result.stdout.contains("denies Muninn access"))
        #expect(result.stdout.contains("Privacy & Security"))
    }

    @Test func unreachableHelperIsAFailedCheckNotExit3() async throws {
        let result = await runCLI(["doctor", "--json"])
        #expect(result.exitCode == 5)
        let s = try statuses(result.stdout)
        #expect(s["helper"] == "fail")
        #expect(s["capture"] == "skip")
    }

    @Test func incompatibleHelperFailsTheVersionCheck() async throws {
        let helper = try MockHelper([.hello: failure(.incompatible, "protocol version 2 isn't supported")])
        let result = await helper.run(["doctor", "--json"])
        #expect(result.exitCode == 5)
        #expect(try statuses(result.stdout)["version"] == "fail")
    }
}

@Suite("CLI debug send and limits")
struct DebugAndLimitsTests {
    @Test func debugSendRelaysEachLineAndAddsTheVersion() async throws {
        let helper = try MockHelper { method, _ in method == .hello ? ok(HelloInfo(protocolVersion: 2)) : nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cliPath())
        process.arguments = ["debug", "send"]
        var env = ProcessInfo.processInfo.environment
        env["MUNINN_SOCKET_PATH"] = helper.socketPath
        process.environment = env
        let input = Pipe(), out = Pipe(), err = Pipe()
        process.standardInput = input
        process.standardOutput = out
        process.standardError = err
        // Attached before run(), so a fast exit can't be missed; the stream buffers it.
        let exited = AsyncStream<Void> { continuation in
            process.terminationHandler = { _ in continuation.yield(); continuation.finish() }
        }
        try process.run()
        input.fileHandleForWriting.write(Data("""
            {"method":"hello","params":{}}

            not json
            {"method":"teleport","params":{},"version":2}

            """.utf8))
        try input.fileHandleForWriting.close()
        for await _ in exited { break }

        #expect(process.terminationStatus == 1) // one bad line
        let lines = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines.first?.contains("\"protocolVersion\":2") == true)
        #expect(lines.last?.contains("unmocked") == true)
        #expect(String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).contains("not a JSON object"))
        let versions = await helper.log.requests.compactMap { try? MuninnJSON.decoder().decode(IPCRequestHeader.self, from: $0).version }
        #expect(versions == [MuninnProtocol.version, 2])
    }

    @Test func limitsNeedNoHelper() async throws {
        let human = await runCLI(["status", "--limits"])
        #expect(human.exitCode == 0)
        #expect(human.stdout.contains("maxRequestBytes"))
        #expect(human.stdout.contains("pollInterval"))

        let machine = await runCLI(["status", "--limits", "--json"])
        let limits = try #require(try json(machine.stdout)["limits"] as? [[String: Any]])
        #expect(limits.count == MuninnLimits.catalog.count)
        #expect(limits.first { $0["name"] as? String == "pollInterval" }?["value"] as? Int == 500)
    }

    @Test func noInteractiveIsAcceptedEverywhere() async throws {
        let helper = try MockHelper([.list: ok(ItemPage(items: [], total: 0, hasMore: false))])
        #expect(await helper.run(["list", "--no-interactive"]).exitCode == 0)
    }
}
