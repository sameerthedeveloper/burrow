import AppKit
import BurrowCore
import Foundation
import Observation
import SwiftUI

typealias LayerTotal = (category: BurrowCore.Category, bytes: Int64)

@MainActor @Observable
final class AppModel {
    enum Phase {
        case idle
        case scanning(String)
        case results
        case cleaning
        case done(CleanReport)
    }

    var phase: Phase = .idle
    var items: [CleanItem] = []
    var checked: Set<String> = []
    var focus: BurrowCore.Category?
    /// 0…1, how much of the cross-section has been dug out.
    var reveal: Double = 0
    /// 0…1, how far the removed layers have shrunk away after a clean.
    var shrink: Double = 0
    /// Layer sizes as they were when the scan finished; `totals` is what remains.
    var beforeTotals: [LayerTotal] = []

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    var totals: [LayerTotal] {
        BurrowCore.Category.allCases.compactMap { c in
            let sum = items.filter { $0.category == c }.reduce(Int64(0)) { $0 + $1.bytes }
            return sum > 0 ? (c, sum) : nil
        }
    }

    var visible: [CleanItem] {
        focus.map { f in items.filter { $0.category == f } } ?? items
    }

    var selectedItems: [CleanItem] { items.filter { checked.contains($0.id) } }
    var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.bytes } }
    var trashBytes: Int64 {
        selectedItems.filter { $0.disposition == .trash }.reduce(0) { $0 + $1.bytes }
    }

    func scan() async {
        phase = .scanning("Looking through your Library and project folders")
        reveal = 0
        shrink = 0
        let found = await Scanner().scan { [weak self] msg in
            Task { @MainActor in self?.phase = .scanning(msg) }
        }
        items = found
        checked = Set(found.filter(\.recommended).map(\.id))
        focus = nil
        beforeTotals = totals
        phase = .results
    }

    func clean() async {
        let chosen = selectedItems
        phase = .cleaning
        let report = await Task.detached(priority: .userInitiated) {
            Cleaner(dryRun: false).clean(chosen)
        }.value
        let gone = Set(report.removed.map(\.id))
        items.removeAll { gone.contains($0.id) }
        checked.subtract(gone)
        focus = nil
        phase = .done(report)
        if reduceMotion { shrink = 1 } else {
            withAnimation(.easeInOut(duration: 1.7)) { shrink = 1 }
        }
    }

    func toggle(_ item: CleanItem) {
        withAnimation(.snappy(duration: 0.2)) {
            if checked.contains(item.id) { checked.remove(item.id) } else { checked.insert(item.id) }
        }
    }

    func selectRecommended() { withAnimation(.snappy) { checked = Set(items.filter(\.recommended).map(\.id)) } }
    func clearSelection() { withAnimation(.snappy) { checked = [] } }
    func setFocus(_ c: BurrowCore.Category?) { withAnimation(.smooth(duration: 0.28)) { focus = c } }
}
