import SwiftUI
import TempoCore

/// Welcome, or the tabs with training, sheets and messages on top.
struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(LaunchState.self) private var launch
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var app = app
        ZStack {
            app.palette.bg
                .ignoresSafeArea()
            switch app.phase {
            case .loading:
                EmptyView()
            case .firstRun:
                FirstRun()
                    .transition(.opacity)
            case .ready:
                TabsView()
                    .accessibilityHidden(app.train != nil)
                trainFlow
            case .broken:
                BrokenView()
            }
        }
        .overlay(alignment: .top) {
            if let toast = app.toast {
                ToastView(toast: toast) {
                    app.tapToast()
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
                .id(toast.id)
            }
        }
        .sheet(item: $app.sheet) { sheet in
            SheetView(sheet: sheet)
                .environment(app)
                .themed(app.palette, calm: app.comfort.calm, largeText: app.comfort.largeText)
        }
        .themed(app.palette, calm: app.comfort.calm, largeText: app.comfort.largeText)
        .onAppear {
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
            launch.rootAppeared(maxFramesPerSecond: scene?.screen.maximumFramesPerSecond ?? 60)
        }
        .task {
            await app.start()
            launch.contentShown(databaseStatus: app.databaseStatus)
        }
        .task {
            await app.watchDays()
        }
        .onChange(of: scenePhase) { _, phase in
            app.sceneChanged(active: phase == .active)
        }
    }

    private var trainFlow: some View {
        ZStack {
            if let stage = app.train {
                TrainFlow(stage: stage)
                    .transition(.move(edge: .bottom))
                    .zIndex(1)
            }
        }
        .animation(Motion.pick(Motion.drawer, calm: app.comfort.calm), value: app.train == nil)
    }
}

/// The four places behind the dock. A place is built on its first visit and then kept, so going back is instant.
private struct TabsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.calm) private var calm

    var body: some View {
        let deep = app.paths[app.tab]?.isEmpty == false
        ZStack(alignment: .bottom) {
            ForEach([Tab.home, .library, .progress, .you], id: \.self) { tab in
                if app.visited.contains(tab) {
                    TabStack(tab: tab)
                        .opacity(tab == app.tab ? 1 : 0)
                        .allowsHitTesting(tab == app.tab)
                        .accessibilityHidden(tab != app.tab)
                }
            }
            if !deep {
                Dock(selected: app.tab, training: app.workout != nil) { tab in
                    app.pick(tab)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Motion.pick(Motion.slow, calm: calm), value: deep)
        .ignoresSafeArea(.keyboard)
    }
}

private struct TabStack: View {
    let tab: Tab
    @Environment(AppModel.self) private var app

    var body: some View {
        let path = Binding {
            app.paths[tab] ?? []
        } set: { path in
            app.paths[tab] = path
        }
        NavigationStack(path: path) {
            root
                .toolbar(.hidden, for: .navigationBar)
                .background(SwipeBack())
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                        .toolbar(.hidden, for: .navigationBar)
                }
        }
    }

    @ViewBuilder private var root: some View {
        switch tab {
        case .home, .train:
            HomeScreen()
        case .library:
            LibraryScreen()
        case .progress:
            ProgressScreen()
        case .you:
            YouScreen()
        }
    }
}

/// Keeps the swipe from the left edge working with the system bar hidden.
private struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            navigationController?.interactivePopGestureRecognizer?.delegate = self
            navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}

private struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .lift(let slug):
            LiftScreen(slug: slug)
        case .week:
            WeekScreen()
        case .plan(let id):
            PlanScreen(planId: id, weekday: nil)
        case .newPlan(let weekday):
            PlanScreen(planId: nil, weekday: weekday)
        case .receipts:
            ReceiptsScreen()
        case .medals:
            MedalsScreen()
        case .settings:
            SettingsScreen()
        case .profile:
            ProfileScreen()
        case .data:
            DataScreen()
        case .account:
            AccountScreen()
        case .foodDay:
            FoodDayScreen()
        case .foodTarget:
            FoodTargetScreen()
        case .weights:
            WeightsScreen()
        case .pictures:
            PicturesScreen()
        }
    }
}

/// The log could not be opened. Nothing is deleted, so trying again is safe.
private struct BrokenView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Icon("logo", size: 26)
                .foregroundStyle(palette.accent)
            Spacer()
            Heading("Your log did not open.", .poster)
            Text("Nothing was deleted. This can happen when the phone is almost full. Free some space, then try again.")
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 14)
            TButton("Try again", fill: true) {
                Task {
                    await app.start()
                }
            }
            .padding(.top, 28)
        }
        .padding(Metrics.gutter)
    }
}
