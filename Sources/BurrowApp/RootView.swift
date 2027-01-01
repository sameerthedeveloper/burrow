import BurrowCore
import SwiftUI

/// A bar across the top that holds the glass tab switcher, then the current page.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("onboarded") private var onboarded = false
    /// The intro plays once per launch.
    @State private var intro = true

    var body: some View {
        @Bindable var model = model
        ZStack {
            // Out of reach while covered, so Return cannot press a hidden button.
            main.disabled(intro || !onboarded).accessibilityHidden(intro || !onboarded)
            if !onboarded {
                OnboardingView { scan in
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) { onboarded = true }
                    if scan {
                        model.section = .cleaner
                        Task { await model.scan() }
                    }
                }
                .disabled(intro)
                .accessibilityHidden(intro)
                .transition(.opacity)
            }
            if intro && !reduceMotion {
                IntroView { intro = false }
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .onAppear { if reduceMotion { intro = false } }
    }

    private var main: some View {
        @Bindable var model = model
        return VStack(spacing: 0) {
            ZStack {
                TopBand()
                GlassSwitcher(selection: $model.section)
            }
            .frame(height: 56)
            Rectangle().fill(Theme.rule).frame(height: 1)
            ZStack {
                switch model.section {
                case .cleaner: ContentView().transition(.opacity)
                case .intelligence: IntelligenceView().transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.3), value: model.section)
        }
        .background(Theme.ground)
        .ignoresSafeArea(.container, edges: .top)
    }
}

/// Thin strata seams behind the switcher, so the glass has something to bend.
struct TopBand: View {
    var body: some View {
        Canvas { ctx, size in
            let colors: [UInt32] = [0x6B8F5E, 0xCDB98A, 0xC49A3A, 0xA5533A, 0x5D6B78]
            let step = size.width / CGFloat(colors.count)
            for (i, hex) in colors.enumerated() {
                var p = Path()
                p.move(to: CGPoint(x: CGFloat(i) * step - 30, y: 0))
                p.addLine(to: CGPoint(x: CGFloat(i + 1) * step + 30, y: 0))
                p.addLine(to: CGPoint(x: CGFloat(i + 1) * step + 30, y: size.height))
                p.addLine(to: CGPoint(x: CGFloat(i) * step - 30, y: size.height))
                p.closeSubpath()
                ctx.fill(p, with: .color(Color(hex: hex).opacity(0.38)))
            }
        }
        .blur(radius: 14)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The tab switcher. On macOS 26 and later it is liquid glass: a glass pill whose
/// selected segment is a second, tinted piece of glass that flows to the new tab.
/// Earlier systems get a frosted pill.
struct GlassSwitcher: View {
    @Binding var selection: AppModel.Section
    @Namespace private var glass

    private let tabs: [(AppModel.Section, String, String)] = [
        (.cleaner, "Clean", "sparkles"),
        (.intelligence, "Apple Intelligence", "brain"),
    ]

    var body: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 6) {
                row
                    .padding(4)
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
        } else {
            row
                .padding(4)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
        }
    }

    private var row: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.0) { tab in
                Button {
                    withAnimation(.spring(duration: 0.45, bounce: 0.25)) { selection = tab.0 }
                } label: {
                    Label(tab.1, systemImage: tab.2)
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 18).padding(.vertical, 8)
                        .foregroundStyle(selection == tab.0 ? Theme.ink : Theme.inkSoft)
                        .background { selectedBackground(selection == tab.0) }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab.0 ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private func selectedBackground(_ on: Bool) -> some View {
        if on {
            if #available(macOS 26, *) {
                Color.clear
                    .glassEffect(.regular.tint(Theme.moss.opacity(0.35)).interactive(), in: .capsule)
                    .glassEffectID("selected", in: glass)
            } else {
                Capsule().fill(Theme.moss.opacity(0.28)).matchedGeometryEffect(id: "selected", in: glass)
            }
        }
    }
}
