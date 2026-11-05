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

    enum Section { case cleaner, intelligence }
    var section: Section = .cleaner

    struct AIState {
        var features: [AppleIntelligence.FeatureStatus] = []
        var sets: [(title: String, bytes: Int64)] = []
        var bytes: Int64 = 0
        var removable: Int64 = 0
        var profile = false
        var available = true
    }
    var ai = AIState()
    /// Features the person wants to leave on.
    var aiKeep: Set<String> = []
    var aiBusy = false
    var aiMessage: String?
    /// Sidebar: layer focus, how far it is dug open, and the shrink after a delete.
    var aiFocus: String?
    var aiReveal: Double = 0
    var aiShrink: Double = 0
    var aiBeforeSets: [StrataLayer] = []

    private static let aiPalette: [(Color, Bool, Pattern)] = [
        (Color(hex: 0xC49A3A), true, .dots), (Color(hex: 0x5D6B78), false, .diagonal),
        (Color(hex: 0x6B8F5E), false, .cross), (Color(hex: 0xA5533A), false, .bigDots),
        (Color(hex: 0x5A4636), false, .lines),
    ]

    func aiLayers(_ sets: [(title: String, bytes: Int64)]) -> [StrataLayer] {
        sets.filter { $0.bytes > 0 }.enumerated().map { i, s in
            let p = Self.aiPalette[i % Self.aiPalette.count]
            return StrataLayer(id: s.title, title: s.title, bytes: s.bytes, color: p.0, darkText: p.1, pattern: p.2)
        }
    }
    var aiLayerList: [StrataLayer] { aiLayers(ai.sets) }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    var totals: [LayerTotal] {
        BurrowCore.Category.allCases.compactMap { c in
            let sum = items.filter { $0.category == c }.reduce(Int64(0)) { $0 + $1.bytes }
            return sum > 0 ? (c, sum) : nil
        }
        .sorted { $0.bytes > $1.bytes }
    }

    func strataLayers(_ totals: [LayerTotal]) -> [StrataLayer] {
        totals.map {
            StrataLayer(
                id: $0.category.rawValue, title: $0.category.title, bytes: $0.bytes,
                color: $0.category.layerColor, darkText: $0.category.layerTextIsDark,
                pattern: $0.category.pattern)
        }
    }

    var layers: [StrataLayer] { strataLayers(totals) }
    var beforeLayers: [StrataLayer] { strataLayers(beforeTotals) }

    /// The focused layer as a plain id, for the shared sidebar.
    var focusID: String? {
        get { focus?.rawValue }
        set { focus = newValue.flatMap(BurrowCore.Category.init(rawValue:)) }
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

    // MARK: Apple Intelligence

    func refreshAI() async {
        let keep = aiKeep
        ai = await Task.detached {
            guard AppleIntelligence.isAvailable else { return AIState(available: false) }
            return AIState(
                features: AppleIntelligence.features(), sets: AppleIntelligence.modelSets(),
                bytes: AppleIntelligence.totalModelBytes(),
                removable: AppleIntelligence.removableModels(keeping: keep).bytes,
                profile: AppleIntelligence.profileInstalled)
        }.value
        if !aiBusy { aiBeforeSets = aiLayerList }
    }

    func toggleKeep(_ id: String) {
        withAnimation(.snappy(duration: 0.2)) {
            if aiKeep.contains(id) { aiKeep.remove(id) } else { aiKeep.insert(id) }
        }
        Task { await refreshAI() }
    }

    func turnOffAI() async {
        aiBusy = true
        aiMessage = nil
        let snapshot = aiLayerList
        let keep = aiKeep
        let before = ai.removable
        let outcome: String = await Task.detached {
            do {
                let refused = try AppleIntelligence.removeModels(keeping: keep)
                try AppleIntelligence.presentProfile(keeping: keep)
                if let r = refused.first {
                    return "macOS kept some models: \(r.reason)"
                }
                return "Deleted \(formatBytes(before)) of models. Approve the profile that just opened in System Settings, under Privacy & Security, Profiles, to lock the features off."
            } catch {
                return "Could not finish: \(error)"
            }
        }.value
        aiMessage = outcome
        await refreshAI()
        aiBeforeSets = snapshot
        aiShrink = 0
        aiBusy = false
        if reduceMotion { aiShrink = 1 } else {
            withAnimation(.easeInOut(duration: 1.7)) { aiShrink = 1 }
        }
    }
}
