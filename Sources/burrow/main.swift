import BurrowCore
import Foundation

let usage = """
    burrow: find and remove what your Mac no longer needs.

    Usage:
      burrow scan   [--json] [--no-projects]
      burrow clean  [--apply] [--review] [--trash]
      burrow ai     [status | off [--keep id,id] [--apply]]

    clean never deletes unless you pass --apply. Without --review it only
    touches items marked safe.

    ai status lists Apple Intelligence features and the size of their models.
    ai off shows what it would remove. With --apply it deletes the models and
    opens a profile for you to approve in System Settings, which locks the
    features off and stops the models downloading again.
    """

var args = Array(CommandLine.arguments.dropFirst())
let first = args.first
guard let command = first, ["scan", "clean", "ai"].contains(command) else {
    print(usage)
    exit(first == nil || first == "--help" ? 0 : 2)
}
args.removeFirst()
let flags = Set(args)

func err(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

if command == "ai" {
    let sub = args.first ?? "status"
    let keep = Set(flags.contains("--keep") ? (args.drop { $0 != "--keep" }.dropFirst().first ?? "").split(separator: ",").map(String.init) : [])
    let unknown = keep.subtracting(AppleIntelligence.featureIDs)
    guard unknown.isEmpty else {
        err("Unknown feature: \(unknown.sorted().joined(separator: ", ")). Known: \(AppleIntelligence.featureIDs.joined(separator: ", "))")
        exit(2)
    }
    guard AppleIntelligence.isAvailable else {
        err("Apple's asset service is not available on this Mac, so there is nothing to remove.")
        exit(1)
    }
    switch sub {
    case "status":
        for f in AppleIntelligence.features() {
            let size = f.modelBytes.map { $0 > 0 ? formatBytes($0) : "" } ?? "?"
            print("  \(f.state.rawValue.padding(toLength: 10, withPad: " ", startingAt: 0))\(f.title.padding(toLength: 40, withPad: " ", startingAt: 0))\(size)")
        }
        print("\nModels on disk: \(formatBytes(AppleIntelligence.totalModelBytes()))")
        print("Profile: \(AppleIntelligence.profileInstalled ? "installed, features locked off" : "not installed")")
    case "off":
        let plan = AppleIntelligence.removableModels(keeping: keep)
        print("Would remove \(plan.names.count) model sets, \(formatBytes(plan.bytes)):")
        plan.names.forEach { print("  \($0)") }
        if !flags.contains("--apply") {
            print("\nDry run. Nothing was changed. Add --apply to delete the models and open the profile.")
            exit(0)
        }
        do {
            let refused = try AppleIntelligence.removeModels(keeping: keep)
            refused.forEach { print("  left alone \($0.set): \($0.reason)") }
            try AppleIntelligence.presentProfile(keeping: keep)
            print("Models removed. Approve the profile in System Settings > Privacy & Security > Profiles to lock the features off.")
        } catch {
            err("Failed: \(error)")
            exit(1)
        }
    default:
        print(usage)
        exit(2)
    }
    exit(0)
}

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
