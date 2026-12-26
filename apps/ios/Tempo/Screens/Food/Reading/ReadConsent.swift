#if FOOD_AI
import SwiftUI

/// Says who reads photos and descriptions, and waits for a clear yes. Shown until there is one.
struct ReadConsentPanel: View {
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ConsentFact("Your photo, or what you write, goes to Claude, made by Anthropic. It works out the calories or reads the scale.")
            ConsentFact("Tempo's server does not keep it, and Anthropic does not train on it. The photo stays on this phone.")
            ConsentFact("The number is an estimate, not medical advice.")
            VStack(spacing: 10) {
                TButton("OK, go ahead", fill: true) {
                    answer(true)
                }
                .accessibilityIdentifier("reads-yes")
                TButton("Not now, I'll type it", kind: .ghost, fill: true) {
                    answer(false)
                }
                .accessibilityIdentifier("reads-no")
            }
            .padding(.top, 8)
        }
    }
}

/// One thing to know before saying yes, with a tick.
struct ConsentFact: View {
    let text: String
    @Environment(\.palette) private var palette

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Icon("check", size: 18)
                .foregroundStyle(palette.accent)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
            Text(text)
                .type(.body)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Takes the yes back, or gives it, at any time.
struct ReadConsentToggle: View {
    @AppStorage(ReadConsent.key) private var allowed = false

    var body: some View {
        SettingToggle(
            title: "Claude reads my photos and notes",
            note: allowed ? "Only when you ask, one at a time." : "Off. Nothing about your food leaves this phone.", isOn: $allowed
        )
        .accessibilityIdentifier("reads-toggle")
    }
}
#endif
