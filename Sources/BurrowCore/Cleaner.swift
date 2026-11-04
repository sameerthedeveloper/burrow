import Foundation

public struct CleanReport: Sendable {
    public struct Skip: Sendable {
        public let item: CleanItem
        public let why: String
    }
    /// Bytes removed outright. Trashed items are listed separately because the space is not free yet.
    public var freedBytes: Int64 = 0
    public var trashedBytes: Int64 = 0
    public var removed: [CleanItem] = []
    public var skipped: [Skip] = []
    public var dryRun: Bool
}

public final class Cleaner: @unchecked Sendable {
    private let guardrail: SafetyGuard
    private let dryRun: Bool
    private let trashEverything: Bool
    private let fm = FileManager.default

    /// - Parameters:
    ///   - dryRun: report what would happen, touch nothing.
    ///   - trashEverything: send even regenerable items to the Trash instead of deleting.
    public init(dryRun: Bool = true, trashEverything: Bool = false, guardrail: SafetyGuard = SafetyGuard()) {
        self.dryRun = dryRun
        self.trashEverything = trashEverything
        self.guardrail = guardrail
    }

    public func clean(
        _ items: [CleanItem], progress: (@Sendable (CleanItem) -> Void)? = nil
    ) -> CleanReport {
        var report = CleanReport(dryRun: dryRun)
        for item in items {
            progress?(item)
            do {
                try guardrail.validate(item)
                guard fm.fileExists(atPath: item.path) else { throw SafetyError.missing }
                if let app = Scanner.owner(of: item.url.lastPathComponent, in: Scanner.runningApps()) {
                    throw SafetyError.inUse(app)
                }
                // Anything written since the scan means someone is using it.
                if measure(item.url).newest > item.lastTouched.addingTimeInterval(1) {
                    throw SafetyError.changedSinceScan
                }

                let how: Disposition = trashEverything ? .trash : item.disposition
                if !dryRun {
                    switch how {
                    case .delete: try fm.removeItem(at: item.url)
                    case .trash: try fm.trashItem(at: item.url, resultingItemURL: nil)
                    }
                    History.record(item, how)
                }
                report.removed.append(item)
                if how == .delete { report.freedBytes += item.bytes } else { report.trashedBytes += item.bytes }
            } catch {
                report.skipped.append(.init(item: item, why: error.localizedDescription))
            }
        }
        return report
    }
}

enum History {
    struct Entry: Codable {
        let date: Date
        let path: String
        let bytes: Int64
        let how: Disposition
    }

    static func record(_ item: CleanItem, _ how: Disposition) {
        let dir = URL(fileURLWithPath: NSHomeDirectory() + "/Library/Logs/Burrow")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("history.jsonl")
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        guard var line = try? enc.encode(Entry(date: Date(), path: item.path, bytes: item.bytes, how: how))
        else { return }
        line.append(0x0A)
        if let h = try? FileHandle(forWritingTo: file) {
            defer { try? h.close() }
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: line)
        } else {
            try? line.write(to: file)
        }
    }
}
