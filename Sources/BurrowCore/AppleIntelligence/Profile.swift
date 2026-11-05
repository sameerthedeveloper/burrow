// Adapted from RemoveMacAI (https://github.com/omlahore/RemoveMacAI, MIT), which builds on pared
// (https://github.com/4evy/pared, MIT). See THIRD-PARTY-NOTICES.md.

import AppKit
import CryptoKit
import Foundation

/// The configuration profile that locks Apple Intelligence off and stops removed
/// models downloading again. Removing the profile in System Settings undoes it.
enum Profile {
    static let identifier = "dev.sameer.burrow.ai"
    static let file = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Downloads/Burrow-AppleIntelligence.mobileconfig")

    // Point the asset service at a closed local port for each removed set, so a
    // download fails instead of refilling the disk (technique from pared).
    static let downloadDomain = "com.apple.MobileAsset"
    static let downloadKeyPrefix = "DownloadServerBaseURLOverride-"
    static let blockedURL = "https://127.0.0.1:9/burrow-blocked/"

    static func downloadKey(_ set: ModelSet) -> String { downloadKeyPrefix + set.assetType }

    /// Apple Intelligence off, except the kept feature ids.
    static func data(keeping kept: Set<String>) throws -> Data {
        var restrictions = payload(
            type: "com.apple.applicationaccess", suffix: "restrictions", name: "Restrictions")
        var forced: [String: [String: Any]] = [:]

        for feature in Catalog.availableFeatures where !kept.contains(feature.id) {
            for key in feature.restrictions { restrictions[key] = false }
            for pref in feature.preferences { forced[pref.domain, default: [:]][pref.key] = pref.off }
        }
        for name in Catalog.setsToRemove(keeping: kept) {
            guard let set = Catalog.modelSet(name) else { continue }
            forced[downloadDomain, default: [:]][downloadKey(set)] = blockedURL
        }

        // A marker of our own, so status can tell the profile is in force.
        forced[identifier] = [
            "installed": true,
            "kept": kept.sorted().joined(separator: ","),
            "features": Catalog.availableFeatures.map(\.id).sorted().joined(separator: ","),
        ]
        let preferences = forced.keys.sorted().map { domain -> [String: Any] in
            var p = payload(
                type: "com.apple.ManagedClient.preferences", suffix: "preferences." + domain,
                name: "Forced settings: \(domain)")
            p["PayloadContent"] = [domain: ["Forced": [["mcx_preference_settings": forced[domain]!]]]]
            return p
        }

        var profile: [String: Any] = [
            "PayloadType": "Configuration",
            "PayloadVersion": 1,
            "PayloadIdentifier": identifier,
            "PayloadUUID": uuid(identifier),
            "PayloadDisplayName": "Burrow: Apple Intelligence off",
            "PayloadDescription":
                "Turns off Apple Intelligence and stops removed models downloading again. Remove this profile to undo.",
            "PayloadOrganization": "Burrow",
            "PayloadScope": "System",
            "PayloadRemovalDisallowed": false,
        ]
        let hasRestrictions = restrictions.keys.contains { $0.hasPrefix("allow") }
        profile["PayloadContent"] = (hasRestrictions ? [restrictions] : []) + preferences
        return try PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
    }

    private static func payload(type: String, suffix: String, name: String) -> [String: Any] {
        let id = identifier + "." + suffix
        return [
            "PayloadType": type, "PayloadVersion": 1, "PayloadIdentifier": id,
            "PayloadUUID": uuid(id), "PayloadDisplayName": name,
        ]
    }

    /// A stable UUID per payload (version 5 style, from its identifier), so
    /// installing a new version replaces the old one.
    static func uuid(_ name: String) -> String {
        var bytes = Array(Insecure.SHA1.hash(data: Data(name.utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15])).uuidString
    }

    struct Installed {
        var on = false
        var kept: Set<String> = []
        /// The features the profile was made for.
        var features: Set<String>?

        /// Made on an older macOS that lacked some of this one's features.
        var stale: Bool {
            guard let features else { return false }
            return !Set(Catalog.availableFeatures.map(\.id)).isSubset(of: features)
        }

        /// The profile is in force and covers every feature this macOS has.
        var ai: Bool { on && !stale }
    }

    /// Whether our profile is in force, and what it holds.
    static func installed() -> Installed {
        let domain = identifier as CFString
        CFPreferencesAppSynchronize(domain)
        guard CFPreferencesAppValueIsForced("installed" as CFString, domain) else { return Installed() }
        func list(_ key: String) -> Set<String> {
            let s = CFPreferencesCopyAppValue(key as CFString, domain) as? String ?? ""
            return Set(s.split(separator: ",").map(String.init))
        }
        let features = CFPreferencesCopyAppValue("features" as CFString, domain) == nil ? nil : list("features")
        return Installed(on: true, kept: list("kept"), features: features)
    }

    /// Writes the profile and opens it, so System Settings shows it for approval.
    static func present(keeping kept: Set<String>) throws {
        try data(keeping: kept).write(to: file)
        NSWorkspace.shared.open(file)
    }
}
