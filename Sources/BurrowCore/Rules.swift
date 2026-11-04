import Foundation

/// A place that holds reclaimable data. Rules are data, so adding one is one entry.
struct Rule {
    enum Scope {
        /// The path itself is the item.
        case whole
        /// Each child of the path is its own item.
        case children
    }

    let category: Category
    let risk: Risk
    let scope: Scope
    let roots: [String]
    let reason: String
    var disposable = false
    /// Skip anything touched more recently than this many days ago.
    var minAgeDays = 0
    /// Optional filter on the child's file name.
    var accepts: (@Sendable (String) -> Bool)? = nil
}

enum RuleCatalog {
    static let installerExtensions: Set<String> = ["dmg", "pkg", "iso", "xip"]

    static let all: [Rule] = [
        Rule(
            category: .appCaches, risk: .safe, scope: .children,
            roots: ["~/Library/Caches"],
            reason: "App cache. The app rebuilds it on next launch.",
            disposable: true),
        Rule(
            category: .logs, risk: .safe, scope: .children,
            roots: ["~/Library/Logs"],
            reason: "Old log files. Nothing reads them unless you are debugging.",
            disposable: true, minAgeDays: 14),
        Rule(
            category: .developer, risk: .safe, scope: .children,
            roots: ["~/Library/Developer/Xcode/DerivedData"],
            reason: "Xcode build output. Xcode rebuilds it when you build.",
            disposable: true),
        Rule(
            category: .developer, risk: .safe, scope: .whole,
            roots: ["~/Library/Developer/CoreSimulator/Caches"],
            reason: "Simulator cache. Rebuilt when a simulator boots.",
            disposable: true),
        Rule(
            category: .developer, risk: .review, scope: .children,
            roots: ["~/Library/Developer/Xcode/iOS DeviceSupport"],
            reason: "Debug symbols for an iOS version. Downloaded again when a device of that version connects.",
            minAgeDays: 60),
        Rule(
            category: .packageManagers, risk: .safe, scope: .whole,
            roots: [
                "~/.npm/_cacache", "~/.gradle/caches", "~/.cargo/registry/cache",
                "~/go/pkg/mod/cache", "~/Library/pnpm/store",
            ],
            reason: "Downloaded packages. The package manager fetches them again when needed.",
            disposable: true),
        Rule(
            category: .packageManagers, risk: .safe, scope: .children,
            roots: ["~/.cache"],
            reason: "Tool cache. Rebuilt on demand.",
            disposable: true),
        Rule(
            category: .downloads, risk: .review, scope: .children,
            roots: ["~/Downloads"],
            reason: "Installer you most likely already used.",
            minAgeDays: 30,
            accepts: { installerExtensions.contains(($0 as NSString).pathExtension.lowercased()) }),
        Rule(
            category: .downloads, risk: .review, scope: .children,
            roots: ["~/Library/Application Support/MobileSync/Backup"],
            reason: "Old iPhone or iPad backup. Delete only if the device has a newer one.",
            minAgeDays: 90),
    ]

    /// Cache folders worth a friendlier home than "App caches".
    static let packageCacheNames: Set<String> = [
        "Homebrew", "Yarn", "pip", "go-build", "CocoaPods", "node-gyp", "typescript",
        "org.swift.swiftpm", "pypoetry", "pnpm",
    ]

    /// Caches that are slow or costly to fetch again, so a person should decide.
    static let expensiveCacheNames: [String: String] = [
        "huggingface": "Downloaded AI models. Re-downloading can take hours.",
        "torch": "Downloaded model weights. Re-downloading is slow.",
        "ms-playwright": "Test browsers. Playwright re-downloads them (about 1 GB).",
    ]

    static let projectRoots = [
        "~/Developer", "~/Projects", "~/Code", "~/src", "~/dev", "~/Documents/GitHub",
        "~/Documents/Developer", "~/Documents/Projects",
    ]

    /// Artifact folder name → manifest file that proves it belongs to a project, and how to restore it.
    static let projectArtifacts: [String: (manifest: String, restore: String)] = [
        "node_modules": ("package.json", "Run npm install to restore."),
        ".next": ("package.json", "Rebuilt by next build."),
        ".build": ("Package.swift", "Rebuilt by swift build."),
        "target": ("Cargo.toml", "Rebuilt by cargo build."),
        "Pods": ("Podfile", "Run pod install to restore."),
        ".venv": ("pyvenv.cfg", "Recreate with python -m venv."),
        "venv": ("pyvenv.cfg", "Recreate with python -m venv."),
    ]
}
