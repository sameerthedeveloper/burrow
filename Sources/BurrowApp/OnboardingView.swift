import AppKit
import SwiftUI

/// Shown on first launch: what Burrow does, what it will not touch, and the one permission it can use.
struct OnboardingView: View {
    /// `true` when the person asked to scan straight away.
    let done: (_ scan: Bool) -> Void
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Step {
        let title: String
        let points: [(symbol: String, text: String)]
    }

    private let steps = [
        Step(
            title: "You see it before it goes.",
            points: [
                ("checklist", "Every scan ends in a list. Items that rebuild themselves are ticked."),
                ("hand.raised", "Anything that could matter says Check first and starts unticked."),
                ("trash", "Rebuildable caches are deleted at once. Everything else goes to the Trash."),
            ]),
        Step(
            title: "Your files stay put.",
            points: [
                ("lock", "Pictures, Keychains, Mail and SSH keys are off limits."),
                ("folder", "In Documents, only build folders such as node_modules can go, never your source."),
                ("play.circle", "Caches of running apps are left alone."),
            ]),
        Step(
            title: "One thing before you dig.",
            points: [
                ("externaldrive", "Full Disk Access lets Burrow see protected folders such as iPhone backups."),
                ("checkmark.circle", "It is optional. The rest of the scan works without it."),
                ("brain", "The Apple Intelligence tab can remove its models if you do not use them."),
            ]),
    ]

    var body: some View {
        HStack(spacing: 0) {
            strata.frame(width: 260)
            VStack(alignment: .leading, spacing: 22) {
                Spacer()
                Text(steps[step].title).font(Theme.serif(36))
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(steps[step].points, id: \.text) { point in
                        Label {
                            Text(point.text).font(.system(size: 14.5)).fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: point.symbol).foregroundStyle(Theme.moss).frame(width: 22)
                        }
                    }
                }
                .frame(maxWidth: 440, alignment: .leading)
                if step == steps.count - 1 {
                    Button("Allow Full Disk Access") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
                    }
                    .glassButton().controlSize(.large)
                }
                Spacer()
                controls
            }
            .id(step)
            // The old page leaves at once, so two headlines are never on top of each other.
            .transition(.asymmetric(
                insertion: .opacity.combined(with: .offset(x: 24)),
                removal: .opacity.animation(.linear(duration: 0.05))))
            .padding(.horizontal, 48).padding(.vertical, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.ground)
        .foregroundStyle(Theme.ink)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            HStack(spacing: 7) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule().fill(i == step ? Theme.moss : Theme.rule).frame(width: i == step ? 22 : 7, height: 7)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step + 1) of \(steps.count)")
            Spacer()
            if step > 0 {
                Button("Back") { go(step - 1) }.glassButton().controlSize(.large)
            }
            if step < steps.count - 1 {
                Button("Continue") { go(step + 1) }
                    .glassButton(prominent: true, tint: Theme.moss).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Not now") { done(false) }.glassButton().controlSize(.large)
                Button("Scan this Mac") { done(true) }
                    .glassButton(prominent: true, tint: Theme.moss).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    /// The icon's ground. The mole's hole sinks a layer with each step.
    private var strata: some View {
        GeometryReader { geo in
            let h = geo.size.height / 5
            ZStack(alignment: .top) {
                SoilBank()
                ZStack {
                    Ellipse().fill(Color(hex: 0x140D09))
                    HStack(spacing: 22) {
                        ForEach(0..<2, id: \.self) { _ in
                            Ellipse().fill(Color(hex: 0xF6F7F3)).frame(width: 14, height: 17)
                                .overlay(Circle().fill(Color(hex: 0x1B120C)).frame(width: 7))
                        }
                    }
                }
                .frame(width: 132, height: 86)
                .offset(y: h * Double(step + 1) + h / 2 - 43)
            }
        }
        .accessibilityHidden(true)
    }

    private func go(_ next: Int) {
        if reduceMotion { step = next } else { withAnimation(.smooth(duration: 0.4)) { step = next } }
    }
}
