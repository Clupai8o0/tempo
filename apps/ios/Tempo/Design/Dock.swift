import SwiftUI

enum Tab: String, CaseIterable, Hashable {
    case home, library, train, progress, you

    var title: String {
        switch self {
        case .home:
            return "Home"
        case .library:
            return "Library"
        case .train:
            return "Train"
        case .progress:
            return "Progress"
        case .you:
            return "You"
        }
    }

    var icon: String {
        switch self {
        case .home:
            return "home"
        case .library:
            return "book"
        case .train:
            return "dumbbell"
        case .progress:
            return "chart"
        case .you:
            return "trophy"
        }
    }
}

/// The five-place bar at the bottom. Train is an action, not a place: it opens the session.
struct Dock: View {
    let selected: Tab
    /// True while a workout is open, so Train reads as "go back to it".
    var training = false
    let pick: (Tab) -> Void
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    if tab == .train {
                        Haptics.tap()
                    } else {
                        Haptics.tick()
                    }
                    pick(tab)
                } label: {
                    if tab == .train {
                        Icon(training ? "play" : tab.icon, size: 22)
                            .foregroundStyle(palette.onAccent)
                            .frame(width: 52, height: 52)
                            .background(palette.accent, in: .circle)
                            .frame(maxWidth: .infinity)
                    } else {
                        place(tab)
                    }
                }
                .buttonStyle(.press(tab == .train ? 0.94 : 0.97))
                .accessibilityLabel(tab == .train ? (training ? "Back to your workout" : "Train") : tab.title)
                .accessibilityAddTraits(tab == selected ? .isSelected : [])
                .accessibilityIdentifier("tab-\(tab.rawValue)")
            }
        }
        .padding(6)
        .frame(height: Metrics.dock)
        .background(palette.surface, in: .capsule)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .background {
            palette.bg
                .ignoresSafeArea(edges: .bottom)
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.32)], startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                }
        }
        .animation(Motion.pick(Motion.slow, calm: calm), value: selected)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private func place(_ tab: Tab) -> some View {
        VStack(spacing: 3) {
            Icon(tab.icon, size: 22)
            Text(tab.title)
                .font(.custom(FontName.sansMedium, size: 11, relativeTo: .caption2))
        }
        .foregroundStyle(tab == selected ? palette.text : palette.muted)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if tab == selected {
                Capsule()
                    .fill(palette.surface3)
                    .matchedGeometryEffect(id: "pill", in: pill)
            }
        }
    }
}
