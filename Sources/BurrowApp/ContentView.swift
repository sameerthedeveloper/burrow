import AppKit
import BurrowCore
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var confirming = false

    var body: some View {
        @Bindable var model = model
        HStack(spacing: 0) {
            ZStack {
                switch model.phase {
                case .results, .cleaning, .done:
                    StrataColumn(
                        before: model.beforeLayers, after: model.layers, focus: $model.focusID,
                        progress: model.shrink, reveal: model.reveal)
                case .scanning: EmptyStrata(scanning: true)
                case .idle: EmptyStrata()
                }
            }
            .frame(width: 210)
            .background(Theme.panel)

            Rectangle().fill(Theme.rule).frame(width: 1)

            ZStack {
                switch model.phase {
                case .idle: IdleView().transition(.opacity)
                case .scanning(let msg): ScanningView(message: msg).transition(.opacity)
                case .results: ResultsView(confirming: $confirming).transition(.opacity)
                case .cleaning: ScanningView(message: "Removing").transition(.opacity)
                case .done(let report): DoneView(report: report).transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.35), value: phaseKey)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.ground)
        .foregroundStyle(Theme.ink)
        .onChange(of: phaseKey) { _, now in
            guard now == "results" else { return }
            if reduceMotion { model.reveal = 1 } else {
                withAnimation(.timingCurve(0.3, 0.1, 0.2, 1, duration: 1.6)) { model.reveal = 1 }
            }
        }
        .confirmationDialog(
            "Remove \(model.selectedItems.count) items?", isPresented: $confirming, titleVisibility: .visible
        ) {
            Button("Remove \(formatBytes(model.selectedBytes))", role: .destructive) {
                Task { await model.clean() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            let trash = model.trashBytes
            Text(
                trash == 0
                    ? "They are deleted now and cannot be restored."
                    : "\(formatBytes(model.selectedBytes - trash)) is deleted now. \(formatBytes(trash)) goes to the Trash, where you can still restore it.")
        }
    }

    /// Identity of the phase, so transitions fire on a change of phase and not on every message.
    private var phaseKey: String {
        switch model.phase {
        case .idle: "idle"
        case .scanning: "scanning"
        case .results: "results"
        case .cleaning: "cleaning"
        case .done: "done"
        }
    }
}

struct IdleView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("Find what your Mac\nno longer needs.")
                .font(Theme.serif(44))
                .lineSpacing(2)
            Text("Burrow looks through caches, build folders and leftovers of apps you deleted. You review everything before anything is removed.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: 440, alignment: .leading)
            HStack(spacing: 14) {
                Button {
                    Task { await model.scan() }
                } label: {
                    Text("Scan this Mac").font(.system(size: 15, weight: .semibold)).padding(.horizontal, 10).padding(.vertical, 4)
                }
                .glassButton(prominent: true, tint: Theme.moss)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)

                Button("Allow Full Disk Access") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
                }
                .glassButton().controlSize(.large)
                .help("Lets Burrow see protected folders such as iPhone backups")
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 56)
    }
}

struct ScanningView: View {
    let message: String
    var body: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large)
            Text(message)
                .font(.system(size: 14)).foregroundStyle(Theme.inkSoft)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: message)
        }
    }
}

struct ResultsView: View {
    @Environment(AppModel.self) private var model
    @Binding var confirming: Bool

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(model.visible) { item in
                    VStack(spacing: 0) {
                        ItemRow(item: item)
                        Rectangle().fill(Theme.rule.opacity(0.6)).frame(height: 1).padding(.leading, 52)
                    }
                    .transition(.opacity.combined(with: .offset(y: 6)))
                }
            }
            .animation(.smooth(duration: 0.28), value: model.focus)
        }
        // The list scrolls underneath the glass.
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
    }

    private var header: some View {
        GlassGroup {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.focus?.title ?? "Everything found")
                        .font(Theme.serif(26))
                        .contentTransition(.interpolate)
                    Text("\(model.visible.count) items, \(formatBytes(model.visible.reduce(0) { $0 + $1.bytes }))")
                        .font(.system(size: 13)).foregroundStyle(Theme.inkSoft)
                        .contentTransition(.numericText())
                }
                .animation(.smooth(duration: 0.28), value: model.focus)
                Spacer()
                Button("Select recommended") { model.selectRecommended() }
                    .glassButton().controlSize(.small)
                Button("Clear") { model.clearSelection() }
                    .glassButton().controlSize(.small)
            }
            .padding(.horizontal, 20).padding(.vertical, 14)
            .glassSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
    }

    private var actionBar: some View {
        GlassGroup {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(model.selectedItems.count) selected, \(formatBytes(model.selectedBytes))")
                        .font(.system(size: 13, weight: .medium))
                        .contentTransition(.numericText())
                    if model.trashBytes > 0 {
                        Text("\(formatBytes(model.trashBytes)) goes to the Trash so you can restore it.")
                            .font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
                            .transition(.opacity)
                    }
                }
                .animation(.snappy(duration: 0.25), value: model.checked)
                Spacer()
                Button {
                    confirming = true
                } label: {
                    Text("Remove \(formatBytes(model.selectedBytes))")
                        .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 6)
                        .contentTransition(.numericText())
                }
                .glassButton(prominent: true, tint: Theme.ember)
                .controlSize(.large)
                .disabled(model.selectedItems.isEmpty)
                .animation(.snappy(duration: 0.25), value: model.checked)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .glassSurface(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 14)
    }
}

struct CheckStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 19))
                .foregroundStyle(configuration.isOn ? Theme.moss : Theme.inkSoft)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
    }
}

struct ItemRow: View {
    @Environment(AppModel.self) private var model
    let item: CleanItem
    @State private var hovering = false

    var body: some View {
        let on = model.checked.contains(item.id)
        HStack(alignment: .top, spacing: 14) {
            Toggle(isOn: Binding(get: { on }, set: { _ in model.toggle(item) })) {
                Text(item.name)
            }
            .labelsHidden()
            .toggleStyle(CheckStyle())
            .disabled(item.inUseBy != nil)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(item.name).font(.system(size: 14, weight: .medium)).lineLimit(1)
                    if item.risk == .review {
                        Text("Check first")
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 9).padding(.vertical, 2)
                            .glassSurface(Capsule())
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                Text(item.reason).font(.system(size: 12.5)).foregroundStyle(Theme.inkSoft).lineLimit(2)
                if let app = item.inUseBy {
                    Label("\(app) is running. Quit it to include this.", systemImage: "lock.fill")
                        .font(.system(size: 12)).foregroundStyle(Theme.ember)
                }
                Text(item.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                    .font(.system(size: 11)).foregroundStyle(Theme.inkSoft.opacity(0.8))
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatBytes(item.bytes)).font(Theme.serif(17)).monospacedDigit()
                Text("untouched \(item.daysSinceTouched)d")
                    .font(.system(size: 11)).foregroundStyle(Theme.inkSoft)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background(on ? Theme.moss.opacity(0.08) : (hovering ? Theme.ink.opacity(0.04) : .clear))
        .animation(.easeOut(duration: 0.15), value: on)
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onHover { hovering = $0 }
        .contentShape(Rectangle())
        .onTapGesture { if item.inUseBy == nil { model.toggle(item) } }
        .opacity(item.inUseBy != nil ? 0.6 : 1)
    }
}

/// Text that counts up as `t` runs from 0 to 1.
struct CountUp: View, Animatable {
    var value: Int64
    var t: Double
    var font: Font

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        Text(formatBytes(Int64(Double(value) * t))).font(font).monospacedDigit()
    }
}

struct DoneView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let report: CleanReport
    @State private var t = 0.0
    @State private var showRest = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            CountUp(value: report.freedBytes, t: t, font: Theme.serif(84, .semibold))
            Text("freed")
                .font(Theme.serif(22, .regular)).foregroundStyle(Theme.inkSoft)
            Group {
                if report.trashedBytes > 0 {
                    Text("\(formatBytes(report.trashedBytes)) more is in the Trash. Empty it to reclaim that space.")
                        .font(.system(size: 14)).foregroundStyle(Theme.inkSoft)
                }
                if !report.skipped.isEmpty {
                    DisclosureGroup("\(report.skipped.count) items were left alone") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(report.skipped, id: \.item.id) { s in
                                Text("\(s.item.name): \(s.why)").font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
                            }
                        }.padding(.top, 4)
                    }
                    .frame(maxWidth: 460)
                }
                HStack(spacing: 14) {
                    Button("Scan again") { Task { await model.scan() } }
                        .glassButton(prominent: true, tint: Theme.moss).controlSize(.large)
                    Button("Open Trash") { NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory() + "/.Trash")) }
                        .glassButton().controlSize(.large)
                }
                .padding(.top, 8)
            }
            .opacity(showRest ? 1 : 0)
            .offset(y: showRest ? 0 : 8)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 56)
        .onAppear {
            if reduceMotion { t = 1; showRest = true; return }
            withAnimation(.easeOut(duration: 1.7)) { t = 1 }
            withAnimation(.easeOut(duration: 0.5).delay(1.5)) { showRest = true }
        }
    }
}
