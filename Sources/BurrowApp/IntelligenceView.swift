import BurrowCore
import SwiftUI

/// Apple Intelligence: what is on, what its models cost in disk space, and a way to remove both.
struct IntelligenceView: View {
    @Environment(AppModel.self) private var model
    @State private var confirming = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        HStack(spacing: 0) {
            ZStack {
                if model.aiLayerList.isEmpty {
                    EmptyStrata()
                    Text("No models on disk")
                        .font(.system(size: 13)).foregroundStyle(Theme.inkSoft)
                } else {
                    StrataColumn(
                        before: model.aiBeforeSets, after: model.aiLayerList, focus: $model.aiFocus,
                        progress: model.aiShrink, reveal: model.aiReveal)
                }
            }
            .frame(width: 210)
            .background(Theme.panel)
            Rectangle().fill(Theme.rule).frame(width: 1)
            VStack(spacing: 0) {
                if model.ai.available { content } else { unavailable }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.ground)
        .foregroundStyle(Theme.ink)
        .task {
            await model.refreshAI()
            if model.aiReveal < 1 {
                if reduceMotion { model.aiReveal = 1 } else {
                    withAnimation(.timingCurve(0.3, 0.1, 0.2, 1, duration: 1.6)) { model.aiReveal = 1 }
                }
            }
        }
        .confirmationDialog(
            "Delete \(formatBytes(model.ai.removable)) of Apple Intelligence models?",
            isPresented: $confirming, titleVisibility: .visible
        ) {
            Button("Delete and turn off", role: .destructive) { Task { await model.turnOffAI() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The models are deleted now, not sent to the Trash. macOS downloads them again only if you turn Apple Intelligence back on. A profile then opens for you to approve in System Settings.")
        }
    }

    // MARK: Right

    private var content: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(visibleFeatures) { f in
                    featureRow(f)
                    Rectangle().fill(Theme.rule.opacity(0.6)).frame(height: 1).padding(.leading, 24)
                }
            }
        }
        // The feature list scrolls underneath the glass.
        .safeAreaInset(edge: .top, spacing: 0) { summary }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
    }

    private var summary: some View {
        GlassGroup {
            VStack(alignment: .leading, spacing: 6) {
                Text("Apple Intelligence").font(Theme.serif(26))
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(formatBytes(model.ai.bytes))
                        .font(Theme.serif(56)).monospacedDigit()
                        .contentTransition(.numericText())
                    Text("of models on disk").font(.system(size: 15)).foregroundStyle(Theme.inkSoft)
                }
                .animation(.smooth(duration: 0.5), value: model.ai.bytes)
                Text(model.aiFocus.map { "Showing what uses \($0). Click the layer again to see everything." }
                    ?? "Deleting the models frees the space. Locking the features off keeps macOS from downloading them again. Tick Keep on for anything you still use.")
                    .font(.system(size: 14)).foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: 520, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.vertical, 16)
            .glassSurface(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
    }

    private var visibleFeatures: [AppleIntelligence.FeatureStatus] {
        guard let focus = model.aiFocus else { return model.ai.features }
        return model.ai.features.filter { $0.setTitles.contains(focus) }
    }

    private func featureRow(_ f: AppleIntelligence.FeatureStatus) -> some View {
        let kept = model.aiKeep.contains(f.id)
        let off = f.state == .off || f.state == .lockedOff
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(f.title).font(.system(size: 14, weight: .medium))
                Text(stateLabel(f.state))
                    .font(.system(size: 12))
                    .foregroundStyle(off ? Theme.moss : Theme.inkSoft)
            }
            Spacer()
            if let b = f.modelBytes, b > 0 {
                Text(formatBytes(b)).font(Theme.serif(15)).monospacedDigit().foregroundStyle(Theme.inkSoft)
                    .help("Models this feature uses. Several features share the same models.")
            }
            Toggle("Keep on", isOn: Binding(get: { kept }, set: { _ in model.toggleKeep(f.id) }))
                .toggleStyle(.checkbox)
                .disabled(off)
        }
        .padding(.horizontal, 24).padding(.vertical, 11)
    }

    private func stateLabel(_ s: AppleIntelligence.FeatureStatus.State) -> String {
        switch s {
        case .on: "On"
        case .off: "Off"
        case .lockedOff: "Locked off"
        case .unknown: "Unknown"
        }
    }

    private var actionBar: some View {
        GlassGroup {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                if let m = model.aiMessage {
                    Text(m).font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
                        .frame(maxWidth: 480, alignment: .leading)
                } else if model.ai.profile {
                    Text("Features are locked off by a profile.").font(.system(size: 12)).foregroundStyle(Theme.moss)
                } else {
                    Text("\(formatBytes(model.ai.removable)) will be deleted.")
                        .font(.system(size: 13, weight: .medium))
                }
            }
            Spacer()
            Button {
                confirming = true
            } label: {
                HStack(spacing: 6) {
                    if model.aiBusy { ProgressView().controlSize(.small) }
                    Text(model.ai.removable > 0 ? "Delete \(formatBytes(model.ai.removable)) and turn off" : "Turn off")
                        .font(.system(size: 14, weight: .semibold))
                }
                .padding(.horizontal, 6)
            }
            .glassButton(prominent: true, tint: Theme.ember)
            .controlSize(.large)
            .disabled(model.aiBusy || (model.ai.removable == 0 && model.ai.profile))
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .glassSurface(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 14)
    }

    private var unavailable: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Apple Intelligence tools are not available here.").font(Theme.serif(24))
            Text("This Mac does not expose Apple's asset service, so there is nothing to remove.")
                .font(.system(size: 14)).foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
