#if FOOD_AI
import SwiftUI
import TempoCore

/// Where a machine photo has got to, under its exercise. Nothing changes until "Use these".
struct MachineCard: View {
    let slug: String
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm

    var body: some View {
        let read = app.machines.reads[slug]
        VStack(alignment: .leading, spacing: 12) {
            switch read {
            case nil:
                EmptyView()
            case .reading:
                HStack(spacing: 12) {
                    ProgressView()
                        .tint(palette.accent)
                    Text("Reading your machine. Carry on, it shows up here.")
                        .type(.small)
                        .foregroundStyle(palette.text2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("machine-reading")
            case .found(let machine, let sure):
                words(machine.line, sure ? "The dial will stop on these weights only." : "Some numbers were hard to read, so check them first.")
                buttons {
                    if sure {
                        TButton("Use these", small: true) {
                            use(machine)
                        }
                        .accessibilityIdentifier("machine-use")
                    }
                    TButton(sure ? "Change" : "Check them", kind: sure ? .soft : .accent, small: true) {
                        app.sheet = .machine(slug)
                    }
                    .accessibilityIdentifier("machine-change")
                }
            case .nothing(let why):
                words("No weights found", why)
                buttons {
                    TButton("Another photo", small: true) {
                        app.sheet = .machine(slug)
                    }
                }
            case .failed(let problem):
                words("The photo was not read", problem.words)
                buttons {
                    if problem.canRetry {
                        TButton("Try again", small: true) {
                            app.retryMachine(slug)
                        }
                    }
                    TButton("Set by hand", kind: .soft, small: true) {
                        app.sheet = .machine(slug)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(read == nil ? 0 : 16)
        .background(palette.surface, in: .rect(cornerRadius: Metrics.radius))
        .padding(.top, read == nil ? 0 : 6)
        .animation(Motion.pick(Motion.base, calm: calm), value: read)
    }

    private func words(_ title: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .type(.bodyStrong)
            Text(note)
                .type(.small)
                .foregroundStyle(palette.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private func buttons(@ViewBuilder _ content: () -> some View) -> some View {
        FlowLayout(spacing: 8) {
            content()
            TButton("Not now", kind: .ghost, small: true) {
                app.machines.putAway(slug)
            }
            .accessibilityIdentifier("machine-dismiss")
        }
    }

    private func use(_ machine: Machine) {
        app.setMachine(machine, for: slug)
        app.machines.putAway(slug)
        app.hideToast()
        Haptics.done()
    }
}
#endif
