import SwiftUI
import TempoCore

/// Preview, live workout and summary, as one cover over the tabs.
struct TrainFlow: View {
    let stage: TrainStage
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm

    var body: some View {
        ZStack {
            palette.bg
                .ignoresSafeArea()
            switch stage {
            case .preview:
                PreviewScreen()
                    .transition(.opacity)
            case .workout:
                if let workout = app.workout {
                    WorkoutScreen(model: workout)
                        .transition(.opacity)
                }
            case .summary(let summary):
                SummaryScreen(model: summary)
                    .transition(.opacity)
            }
        }
        .animation(Motion.pick(Motion.base, calm: calm), value: stage)
        .accessibilityAddTraits(.isModal)
    }
}
