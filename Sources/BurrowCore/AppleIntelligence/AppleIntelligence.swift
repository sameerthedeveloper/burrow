import Foundation

/// Public face of the Apple Intelligence tools: see what is on, how much space its
/// models take, remove the models, and lock the features off with a profile.
public enum AppleIntelligence {
    public struct FeatureStatus: Identifiable, Sendable {
        public enum State: String, Sendable { case on, off, lockedOff, unknown }
        public let id: String
        public let title: String
        public let state: State
        /// Bytes of model files only this feature (and others off with it) would free.
        public let modelBytes: Int64?
        /// Titles of the model sets this feature needs, as `modelSets()` names them.
        public let setTitles: [String]
    }

    /// Whether this Mac exposes Apple's asset service at all.
    public static var isAvailable: Bool { Models.available() }

    public static var profileInstalled: Bool { Profile.installed().ai }

    public static func features() -> [FeatureStatus] {
        Catalog.availableFeatures.map { f in
            let state: FeatureStatus.State
            switch Settings.state(f) {
            case .lockedOff: state = .lockedOff
            case .off: state = .off
            case .on: state = .on
            case .unknown: state = .unknown
            }
            return FeatureStatus(
                id: f.id, title: f.title, state: state, modelBytes: Models.total(f.modelSets),
                setTitles: f.modelSets.compactMap { Catalog.modelSet($0)?.title })
        }
    }

    /// Model sets on disk that turning everything off (except `kept`) would remove.
    public static func removableModels(keeping kept: Set<String> = []) -> (names: [String], bytes: Int64) {
        let names = Catalog.setsToRemove(keeping: kept).filter { Models.present($0) }
        return (names, Models.total(names) ?? 0)
    }

    /// Each model set this Mac has, with its size on disk, largest first.
    public static func modelSets() -> [(title: String, bytes: Int64)] {
        Catalog.availableModelSets
            .map { (title: $0.title, bytes: Models.bytes($0.name) ?? 0) }
            .sorted { $0.bytes > $1.bytes }
    }

    /// Bytes of all Apple Intelligence models currently on disk.
    public static func totalModelBytes() -> Int64 {
        Models.total(Catalog.availableModelSets.map(\.name)) ?? 0
    }

    /// Deletes the models. Returns the sets macOS refused, with the reason.
    public static func removeModels(keeping kept: Set<String> = []) throws -> [(set: String, reason: String)] {
        let names = removableModels(keeping: kept).names
        guard !names.isEmpty else { return [] }
        return try Models.remove(names).map { (set: $0.0, reason: $0.1) }
    }

    /// Writes the lock-off profile and opens it, so System Settings asks for approval.
    public static func presentProfile(keeping kept: Set<String> = []) throws {
        try Profile.present(keeping: kept)
    }

    public static var featureIDs: [String] { Catalog.availableFeatures.map(\.id) }
}
