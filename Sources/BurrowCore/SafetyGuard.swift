import Foundation

public enum SafetyError: Error, LocalizedError, Equatable {
    case notAllowed(String)
    case protected(String)
    case missing
    case changedSinceScan
    case inUse(String)

    public var errorDescription: String? {
        switch self {
        case .notAllowed(let p): "Outside the places Burrow may clean: \(p)"
        case .protected(let p): "Protected location: \(p)"
        case .missing: "Already gone"
        case .changedSinceScan: "Changed since the scan, so it may be in use"
        case .inUse(let app): "\(app) is running"
        }
    }
}

/// Last line of defence. Every removal passes through here, whatever the scanner said.
public struct SafetyGuard: Sendable {
    public static let projectArtifactNames: Set<String> = [
        "node_modules", ".build", "target", "Pods", ".venv", "venv", ".next", ".gradle",
    ]

    let home: String

    public init(home: String = NSHomeDirectory()) {
        self.home = home
    }

    var allowedRoots: [String] {
        [
            "Library/Caches", "Library/Logs", "Library/Developer", "Library/Application Support",
            "Library/Preferences", "Library/Containers", "Library/Saved Application State",
            "Library/HTTPStorages", "Library/WebKit", "Library/pnpm",
            ".npm", ".cache", ".gradle", ".cargo/registry", "go/pkg/mod/cache", "Downloads",
        ].map { home + "/" + $0 }
    }

    var protectedRoots: [String] {
        [
            "Documents", "Desktop", "Pictures", "Movies", "Music", ".ssh", ".gnupg", ".aws",
            "Library/Keychains", "Library/Mobile Documents", "Library/Messages", "Library/Mail",
            "Library/Application Support/AddressBook", "Library/Application Support/CloudDocs",
            "Library/Application Support/com.apple.TCC", "Library/Group Containers",
            "Library/Cookies", "Library/Calendars", "Library/Safari",
        ].map { home + "/" + $0 }
    }

    private func isInside(_ path: String, _ root: String) -> Bool {
        path.hasPrefix(root + "/")
    }

    /// Throws unless `item` may be removed.
    public func validate(_ item: CleanItem) throws {
        let url = item.url.standardizedFileURL
        let name = url.lastPathComponent
        // Resolve symlinks in the parent only; the item itself may be a link we remove as a link.
        let parent = url.deletingLastPathComponent().resolvingSymlinksInPath().path
        let path = parent + "/" + name

        guard path.hasPrefix(home + "/"), !path.contains("/../") else {
            throw SafetyError.notAllowed(path)
        }

        if item.category == .projects {
            guard SafetyGuard.projectArtifactNames.contains(name) else {
                throw SafetyError.notAllowed(path)
            }
            // Projects may live in Documents, but never inside Library or hidden home folders.
            if isInside(path, home + "/Library") { throw SafetyError.protected(path) }
            return
        }

        for p in protectedRoots where path == p || isInside(path, p) {
            throw SafetyError.protected(path)
        }
        guard allowedRoots.contains(where: { isInside(path, $0) }) else {
            throw SafetyError.notAllowed(path)
        }
    }
}
