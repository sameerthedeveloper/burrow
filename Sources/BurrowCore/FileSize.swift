import Foundation

struct Measurement {
    var bytes: Int64
    var newest: Date
}

/// Allocated size of a file or directory tree, plus the newest mtime inside it.
/// Symlinks are never followed.
func measure(_ url: URL) -> Measurement {
    let keys: Set<URLResourceKey> = [
        .totalFileAllocatedSizeKey, .isRegularFileKey, .contentModificationDateKey,
    ]
    var total: Int64 = 0
    var newest = Date.distantPast

    func take(_ u: URL) {
        guard let v = try? u.resourceValues(forKeys: keys) else { return }
        if let m = v.contentModificationDate, m > newest { newest = m }
        if v.isRegularFile == true { total += Int64(v.totalFileAllocatedSize ?? 0) }
    }

    take(url)
    let fm = FileManager.default
    if let e = fm.enumerator(
        at: url, includingPropertiesForKeys: Array(keys), options: [],
        errorHandler: { _, _ in true })
    {
        for case let u as URL in e { take(u) }
    }
    return Measurement(bytes: total, newest: newest == .distantPast ? Date() : newest)
}

extension String {
    var expandingHome: String {
        (self as NSString).expandingTildeInPath
    }
}

func children(of path: String) -> [URL] {
    let url = URL(fileURLWithPath: path.expandingHome)
    return (try? FileManager.default.contentsOfDirectory(
        at: url, includingPropertiesForKeys: nil, options: [])) ?? []
}
