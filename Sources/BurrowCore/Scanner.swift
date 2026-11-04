import AppKit
import Foundation

public struct ScanOptions: Sendable {
    public var includeProjects = true
    public var projectRoots = RuleCatalog.projectRoots
    /// A project untouched this long counts as stale; its build folders are offered.
    public var staleProjectDays = 45
    /// Leftovers must be at least this old before they are offered.
    public var leftoverDays = 60
    public var minBytes: Int64 = 1_000_000

    public init() {}
}

private struct Candidate {
    var url: URL
    var name: String
    var category: Category
    var risk: Risk
    var reason: String
    var disposable: Bool
    var minAgeDays: Int
}

public final class Scanner: @unchecked Sendable {
    private let options: ScanOptions
    private let fm = FileManager.default

    public init(options: ScanOptions = ScanOptions()) {
        self.options = options
    }

    /// Finds reclaimable items, largest first. Nothing is modified.
    public func scan(progress: (@Sendable (String) -> Void)? = nil) async -> [CleanItem] {
        progress?("Listing locations")
        var candidates = ruleCandidates()
        candidates += leftoverCandidates()
        if options.includeProjects { candidates += projectCandidates() }
        candidates = Self.dropNested(candidates)

        let running = Self.runningApps()
        progress?("Measuring \(candidates.count) items")

        let items = await withTaskGroup(of: CleanItem?.self) { group -> [CleanItem] in
            var result: [CleanItem] = []
            var iterator = candidates.makeIterator()
            var inFlight = 0
            let limit = 8

            func launch() {
                guard let c = iterator.next() else { return }
                inFlight += 1
                group.addTask { [options] in
                    let m = measure(c.url)
                    guard m.bytes >= options.minBytes else { return nil }
                    let age = Calendar.current.dateComponents([.day], from: m.newest, to: Date()).day ?? 0
                    guard age >= c.minAgeDays else { return nil }
                    var item = CleanItem(
                        path: c.url.path, name: c.name, category: c.category, risk: c.risk,
                        bytes: m.bytes, lastTouched: m.newest, reason: c.reason,
                        disposable: c.disposable)
                    if let app = Self.owner(of: c.url.lastPathComponent, in: running) {
                        item.inUseBy = app
                    }
                    return item
                }
            }
            for _ in 0..<limit { launch() }
            while let next = await group.next() {
                inFlight -= 1
                if let next { result.append(next) }
                launch()
                if result.count % 10 == 0 { progress?("Measured \(result.count) items") }
            }
            return result
        }
        return items.sorted { $0.bytes > $1.bytes }
    }

    // MARK: Rule-based

    private func ruleCandidates() -> [Candidate] {
        var out: [Candidate] = []
        for rule in RuleCatalog.all {
            for root in rule.roots {
                let rootURL = URL(fileURLWithPath: root.expandingHome)
                guard fm.fileExists(atPath: rootURL.path) else { continue }
                switch rule.scope {
                case .whole:
                    out.append(candidate(rootURL, rule))
                case .children:
                    for child in children(of: root) {
                        let n = child.lastPathComponent
                        if n.hasPrefix(".DS_Store") || n == "CloudKit" { continue }
                        if let accepts = rule.accepts, !accepts(n) { continue }
                        out.append(candidate(child, rule))
                    }
                }
            }
        }
        return out
    }

    private func candidate(_ url: URL, _ rule: Rule) -> Candidate {
        // "caches" alone says nothing; lead with the tool that owns it.
        let generic: Set<String> = ["_cacache", "caches", "cache", "store"]
        let label = generic.contains(url.lastPathComponent)
            ? url.deletingLastPathComponent().lastPathComponent.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                + " " + url.lastPathComponent.trimmingCharacters(in: CharacterSet(charactersIn: "_"))
            : url.lastPathComponent
        var c = Candidate(
            url: url, name: label, category: rule.category, risk: rule.risk,
            reason: rule.reason, disposable: rule.disposable, minAgeDays: rule.minAgeDays)
        let n = url.lastPathComponent
        // Refine generic cache folders by what they actually are.
        if rule.category == .appCaches {
            if RuleCatalog.packageCacheNames.contains(n) {
                c.category = .packageManagers
                c.reason = "Downloaded packages. Fetched again when needed."
            } else if n.hasPrefix("com.apple.") {
                c.risk = .review
                c.disposable = false
                c.reason = "System app cache. Usually safe, but macOS may be using it."
            }
        }
        if url.deletingLastPathComponent().lastPathComponent == ".cache",
            let why = RuleCatalog.expensiveCacheNames[n]
        {
            c.risk = .review
            c.disposable = false
            c.reason = why
        }
        return c
    }

    // MARK: Leftovers of apps that are no longer installed

    private static let leftoverFolders: [(path: String, strip: String)] = [
        ("~/Library/Application Support", ""),
        ("~/Library/Caches", ""),
        ("~/Library/Preferences", ".plist"),
        ("~/Library/Containers", ""),
        ("~/Library/Saved Application State", ".savedState"),
        ("~/Library/HTTPStorages", ""),
        ("~/Library/WebKit", ""),
    ]

    private func leftoverCandidates() -> [Candidate] {
        let installed = installedBundleIDs()
        var out: [Candidate] = []
        for (path, strip) in Self.leftoverFolders {
            for child in children(of: path) {
                var id = child.lastPathComponent
                if !strip.isEmpty {
                    guard id.hasSuffix(strip) else { continue }
                    id = String(id.dropLast(strip.count))
                }
                guard Self.looksLikeBundleID(id), !id.hasPrefix("com.apple.") else { continue }
                if Self.isInstalled(id, in: installed) { continue }
                out.append(
                    Candidate(
                        url: child, name: id, category: .leftovers, risk: .review,
                        reason: "No installed app uses this identifier.", disposable: false,
                        minAgeDays: options.leftoverDays))
            }
        }
        return out
    }

    static func looksLikeBundleID(_ s: String) -> Bool {
        let parts = s.split(separator: ".")
        guard parts.count >= 3, let first = parts.first, first.count <= 4 else { return false }
        return first.allSatisfy { $0.isLowercase || $0.isNumber }
            && s.allSatisfy { $0.isLetter || $0.isNumber || ".-_".contains($0) }
    }

    static func isInstalled(_ id: String, in installed: Set<String>) -> Bool {
        let lower = id.lowercased()
        for app in installed {
            if lower == app || lower.hasPrefix(app + ".") || app.hasPrefix(lower + ".") { return true }
            // Helpers and extensions share the vendor.product prefix.
            let a = app.split(separator: ".").prefix(3).joined(separator: ".")
            let b = lower.split(separator: ".").prefix(3).joined(separator: ".")
            if a == b { return true }
        }
        return false
    }

    private func installedBundleIDs() -> Set<String> {
        var ids = Set<String>()
        let dirs = ["/Applications", "/Applications/Utilities", "/System/Applications",
                    "/System/Applications/Utilities", "~/Applications"]
        func visit(_ dir: String, depth: Int) {
            for url in children(of: dir) {
                if url.pathExtension == "app" {
                    let plist = url.appendingPathComponent("Contents/Info.plist")
                    if let d = NSDictionary(contentsOf: plist),
                        let id = d["CFBundleIdentifier"] as? String
                    {
                        ids.insert(id.lowercased())
                    }
                } else if depth < 2,
                    (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
                {
                    visit(url.path, depth: depth + 1)
                }
            }
        }
        dirs.forEach { visit($0, depth: 0) }
        return ids
    }

    // MARK: Stale project build folders

    private func projectCandidates() -> [Candidate] {
        var out: [Candidate] = []
        let cutoff = Calendar.current.date(
            byAdding: .day, value: -options.staleProjectDays, to: Date())!

        func visit(_ dir: URL, depth: Int) {
            guard depth <= 4 else { return }
            for url in children(of: dir.path) {
                let name = url.lastPathComponent
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
                guard isDir else { continue }
                if let art = RuleCatalog.projectArtifacts[name] {
                    let project = url.deletingLastPathComponent()
                    let proof = art.manifest == "pyvenv.cfg" ? url : project
                    guard fm.fileExists(atPath: proof.appendingPathComponent(art.manifest).path)
                    else { continue }
                    let active = Self.lastActivity(of: project)
                    if active < cutoff {
                        let days = Calendar.current.dateComponents([.day], from: active, to: Date()).day ?? 0
                        out.append(
                            Candidate(
                                url: url, name: "\(name) · \(project.lastPathComponent)",
                                category: .projects,
                                // A hand-built virtualenv may not be reproducible; a person should look.
                                risk: art.manifest == "pyvenv.cfg" ? .review : .safe,
                                reason: "Project untouched for \(days) days. \(art.restore)",
                                disposable: true, minAgeDays: 0))
                    }
                    continue  // never descend into build output
                }
                if name.hasPrefix(".") || name == "Library" { continue }
                visit(url, depth: depth + 1)
            }
        }
        for root in options.projectRoots {
            let u = URL(fileURLWithPath: root.expandingHome)
            if fm.fileExists(atPath: u.path) { visit(u, depth: 0) }
        }
        return out
    }

    static func lastActivity(of project: URL) -> Date {
        let probes = [
            "", ".git/index", ".git/HEAD", ".git/logs/HEAD", "package.json", "package-lock.json",
            "yarn.lock", "pnpm-lock.yaml", "Package.swift", "Package.resolved", "Cargo.toml",
            "Cargo.lock", "Podfile.lock",
        ]
        var newest = Date.distantPast
        for p in probes {
            let u = p.isEmpty ? project : project.appendingPathComponent(p)
            if let d = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate, d > newest
            {
                newest = d
            }
        }
        return newest
    }

    // MARK: Helpers

    /// Drops any candidate that lives inside another candidate, so nothing counts twice.
    private static func dropNested(_ list: [Candidate]) -> [Candidate] {
        var seen = Set<String>()
        let sorted = list.sorted { $0.url.path.count < $1.url.path.count }
        var kept: [Candidate] = []
        for c in sorted {
            let p = c.url.path
            if seen.contains(where: { p == $0 || p.hasPrefix($0 + "/") }) { continue }
            seen.insert(p)
            kept.append(c)
        }
        return kept
    }

    static func runningApps() -> [(id: String, name: String)] {
        NSWorkspace.shared.runningApplications.compactMap {
            guard let id = $0.bundleIdentifier, let name = $0.localizedName else { return nil }
            return (id.lowercased(), name)
        }
    }

    static func owner(of folderName: String, in running: [(id: String, name: String)]) -> String? {
        let n = folderName.lowercased()
        return running.first { n == $0.id || n.hasPrefix($0.id + ".") || $0.id.hasPrefix(n + ".") }?.name
    }
}
