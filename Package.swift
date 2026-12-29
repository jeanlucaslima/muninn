// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Muninn",
    platforms: [.macOS("27.0")], // D5
    products: [
        .executable(name: "muninnd", targets: ["muninnd"]),
        .executable(name: "muninn", targets: ["muninn-cli"]),
        .executable(name: "muninn-menubar", targets: ["muninn-menubar"]),
        // The Ledger as an app of its own, inside Muninn.app (D43).
        .executable(name: "muninn-ledger-app", targets: ["muninn-ledger-app"]),
        // Design gallery: synthetic data only, never bundled (scripts/build-app.sh
        // builds the four products above). Its UI is compiled in debug builds only.
        .executable(name: "muninn-gallery", targets: ["muninn-gallery"]),
        // Keeper's Ledger slice: a windowed timeline on synthetic data, debug-only,
        // never bundled. Prototype of docs/designs/keepers-ledger.md.
        .executable(name: "muninn-ledger", targets: ["muninn-ledger"]),
        // Plan board: writes docs/plan/board.html from docs/plan/steps.json. A
        // maintainer's tool, never bundled.
        .executable(name: "muninn-board", targets: ["muninn-board"]),
    ],
    targets: [
        // System module for SQLite
        .systemLibrary(
            name: "CSQLite",
            path: "packages/CSQLite"
        ),

        // Libraries
        .target(
            name: "MuninnCore",
            path: "packages/MuninnCore/Sources"
        ),
        .target(
            name: "MuninnStore",
            dependencies: ["MuninnCore", "CSQLite"],
            path: "packages/MuninnStore/Sources"
        ),
        .target(
            name: "MuninnSearch",
            dependencies: ["MuninnCore", "MuninnStore"],
            path: "packages/MuninnSearch/Sources"
        ),
        .target(
            name: "MuninnClipboard",
            dependencies: ["MuninnCore"],
            path: "packages/MuninnClipboard/Sources"
        ),
        .target(
            name: "MuninnIPC",
            dependencies: ["MuninnCore"],
            path: "packages/MuninnIPC/Sources"
        ),
        .target(
            name: "MuninnUI",
            dependencies: ["MuninnCore"],
            path: "packages/MuninnUI/Sources"
        ),
        .target(
            name: "MuninnLedger",
            dependencies: ["MuninnCore"],
            path: "packages/MuninnLedger/Sources"
        ),
        // Reads a copy of a database for the debug muninn-ledger. Muninn.app must
        // never depend on it: only the helper opens the store (scripts/check.sh).
        .target(
            name: "MuninnLedgerStore",
            dependencies: ["MuninnCore", "MuninnStore", "MuninnLedger"],
            path: "packages/MuninnLedgerStore/Sources"
        ),
        // The plan board's model and page (docs/plan/README.md). Foundation only.
        .target(
            name: "MuninnBoard",
            path: "packages/MuninnBoard/Sources"
        ),

        // Executables
        .executableTarget(
            name: "muninnd",
            dependencies: ["MuninnCore", "MuninnStore", "MuninnSearch", "MuninnClipboard", "MuninnIPC"],
            path: "apps/muninnd/Sources"
        ),
        .executableTarget(
            name: "muninn-cli",
            dependencies: ["MuninnCore", "MuninnIPC"],
            path: "apps/muninn-cli/Sources"
        ),

        .executableTarget(
            name: "muninn-menubar",
            dependencies: ["MuninnCore", "MuninnIPC", "MuninnUI"],
            path: "apps/muninn-menubar/Sources"
        ),
        .executableTarget(
            name: "muninn-ledger-app",
            dependencies: ["MuninnCore", "MuninnIPC", "MuninnUI", "MuninnLedger"],
            path: "apps/muninn-ledger-app/Sources"
        ),
        .executableTarget(
            name: "muninn-gallery",
            dependencies: ["MuninnCore", "MuninnUI"],
            path: "apps/muninn-gallery/Sources"
        ),

        .executableTarget(
            name: "muninn-ledger",
            dependencies: ["MuninnCore", "MuninnLedger", "MuninnLedgerStore"],
            path: "apps/muninn-ledger/Sources"
        ),
        .executableTarget(
            name: "muninn-board",
            dependencies: ["MuninnBoard"],
            path: "apps/muninn-board/Sources"
        ),

        // Tests
        .testTarget(
            name: "MuninnStoreTests",
            dependencies: ["MuninnStore", "MuninnCore"],
            path: "packages/MuninnStore/Tests"
        ),
        .testTarget(
            name: "MuninnSearchTests",
            dependencies: ["MuninnSearch", "MuninnStore", "MuninnCore"],
            path: "packages/MuninnSearch/Tests"
        ),
        .testTarget(
            name: "MuninnClipboardTests",
            dependencies: ["MuninnClipboard", "MuninnCore"],
            path: "packages/MuninnClipboard/Tests"
        ),
        .testTarget(
            name: "MuninndTests",
            dependencies: ["muninnd", "MuninnCore", "MuninnStore", "MuninnSearch"],
            path: "apps/muninnd/Tests"
        ),
        .testTarget(
            name: "MuninnIPCTests",
            dependencies: ["MuninnIPC", "MuninnCore"],
            path: "packages/MuninnIPC/Tests"
        ),
        .testTarget(
            name: "MuninnUITests",
            dependencies: ["MuninnUI", "MuninnCore"],
            path: "packages/MuninnUI/Tests"
        ),
        .testTarget(
            name: "MuninnLedgerTests",
            dependencies: ["MuninnLedger", "MuninnCore"],
            path: "packages/MuninnLedger/Tests"
        ),
        .testTarget(
            name: "MuninnLedgerStoreTests",
            dependencies: ["MuninnLedgerStore", "MuninnLedger", "MuninnStore", "MuninnCore"],
            path: "packages/MuninnLedgerStore/Tests"
        ),
        .testTarget(
            name: "MuninnMenubarTests",
            dependencies: ["muninn-menubar", "MuninnCore", "MuninnStore", "MuninnUI"],
            path: "apps/muninn-menubar/Tests"
        ),
        .testTarget(
            name: "MuninnLedgerAppTests",
            dependencies: ["muninn-ledger-app", "MuninnCore", "MuninnLedger"],
            path: "apps/muninn-ledger-app/Tests"
        ),
        .testTarget(
            name: "MuninnBoardTests",
            dependencies: ["MuninnBoard"],
            path: "packages/MuninnBoard/Tests"
        ),
        .testTarget(
            name: "MuninnCLITests",
            dependencies: ["MuninnCore", "MuninnIPC"],
            path: "apps/muninn-cli/Tests"
        ),
    ]
)
