import Foundation

public enum Category: String, CaseIterable, Codable, Sendable, Identifiable {
    case appCaches, developer, packageManagers, projects, leftovers, logs, downloads

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appCaches: "App caches"
        case .developer: "Xcode & simulators"
        case .packageManagers: "Package caches"
        case .projects: "Old project builds"
        case .leftovers: "Leftovers of deleted apps"
        case .logs: "Logs"
        case .downloads: "Installers & backups"
        }
    }
}

public enum Risk: String, Codable, Sendable {
    /// Rebuilt or re-downloaded automatically. Pre-selected.
    case safe
    /// Probably fine, but a person should look first.
    case review
}

public enum Disposition: String, Codable, Sendable {
    /// Gone at once; frees space now.
    case delete
    /// Recoverable from the Trash; space frees once Trash is emptied.
    case trash
}

public struct CleanItem: Identifiable, Hashable, Codable, Sendable {
    public var id: String { path }
    public let path: String
    public let name: String
    public let category: Category
    public var risk: Risk
    public let bytes: Int64
    /// Newest modification time found anywhere inside the item at scan time.
    public let lastTouched: Date
    public let reason: String
    /// True when deleting outright is fine because the data rebuilds itself.
    public let disposable: Bool
    /// Name of a running app that owns this item, if any.
    public var inUseBy: String?

    public var url: URL { URL(fileURLWithPath: path) }

    public var disposition: Disposition {
        disposable && risk == .safe ? .delete : .trash
    }

    /// Whether the item starts ticked in a review list.
    public var recommended: Bool {
        inUseBy == nil && risk == .safe
    }

    public var daysSinceTouched: Int {
        max(0, Calendar.current.dateComponents([.day], from: lastTouched, to: Date()).day ?? 0)
    }
}

public func formatBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}
