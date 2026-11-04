import BurrowCore
import Foundation

let usage = """
    burrow: find and remove what your Mac no longer needs.

    Usage:
      burrow scan   [--json] [--no-projects]
      burrow clean  [--apply] [--review] [--trash]

    clean never deletes unless you pass --apply. Without --review it only
    touches items marked safe.
    """

var args = Array(CommandLine.arguments.dropFirst())
let first = args.first
guard let command = first, ["scan", "clean"].contains(command) else {
    print(usage)
    exit(first == nil || first == "--help" ? 0 : 2)
}
args.removeFirst()
let flags = Set(args)

func err(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

var options = ScanOptions()
options.includeProjects = !flags.contains("--no-projects")

err("Scanning…")
let items = await Scanner(options: options).scan(progress: nil)

func tag(_ i: CleanItem) -> String {
    if let app = i.inUseBy { return "in use (\(app))" }
    return i.risk == .safe ? "safe" : "review"
}

if command == "scan" {
    if flags.contains("--json") {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        print(String(data: try enc.encode(items), encoding: .utf8) ?? "[]")
    } else {
        for c in Category.allCases {
            let group = items.filter { $0.category == c }
            guard !group.isEmpty else { continue }
            print("\n\(c.title)  \(formatBytes(group.reduce(0) { $0 + $1.bytes }))")
            for i in group.prefix(8) {
                print("  \(formatBytes(i.bytes).padding(toLength: 9, withPad: " ", startingAt: 0))"
                    + "\(tag(i).padding(toLength: 10, withPad: " ", startingAt: 0)) \(i.name)")
            }
            if group.count > 8 { print("  … \(group.count - 8) more") }
        }
        let safe = items.filter { $0.recommended }.reduce(0) { $0 + $1.bytes }
        print("\nTotal \(formatBytes(items.reduce(0) { $0 + $1.bytes })). Ready to clean: \(formatBytes(safe)).")
    }
    exit(0)
}

// clean
let apply = flags.contains("--apply")
let chosen = items.filter { flags.contains("--review") ? $0.inUseBy == nil : $0.recommended }
let report = Cleaner(dryRun: !apply, trashEverything: flags.contains("--trash")).clean(chosen)

print(apply ? "Cleaned." : "Dry run. Nothing was changed. Add --apply to clean.")
print("  Freed now:  \(formatBytes(report.freedBytes))")
print("  In Trash:   \(formatBytes(report.trashedBytes))  (empty Trash to reclaim)")
print("  Items:      \(report.removed.count) removed, \(report.skipped.count) skipped")
for s in report.skipped { print("  skipped \(s.item.name): \(s.why)") }
