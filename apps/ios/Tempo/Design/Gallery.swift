#if DEBUG
import SwiftUI
import TempoCore

/// Every part of the design system on one page, per theme. Debug builds only: launch with `-gallery sunset`.
struct Gallery: View {
    /// Launch with `-galleryAt 2` to open further down, for screenshots.
    private let page = UserDefaults.standard.integer(forKey: "galleryAt")
    @State var theme: String
    @State private var on = true
    @State private var days = 3
    @State private var name = "Sam"
    @State private var query = ""
    @State private var kit = "Full gym"
    @State private var showSheet = false

    var body: some View {
        let palette = Palette.named(theme)
        ZStack(alignment: .bottom) {
            Page {
                if page == 0 {
                    hero(palette)
                } else if page == 1 {
                    controls(palette)
                } else {
                    charts(palette)
                }
            }
            Dock(selected: .home) { _ in }
        }
        .overlay(alignment: .top) {
            ToastView(toast: Toast(title: "Added to your library", note: "It shows up in swaps too", actionTitle: "Undo")) {}
                .padding(.top, 4)
                .opacity(query.isEmpty ? 0 : 1)
        }
        .themed(palette, calm: false, largeText: false)
        .sheet(isPresented: $showSheet) {
            SheetBody("Your week goal", note: "Resets every Monday. A missed week never wipes your record.") {
                FieldLabel("Sessions per week")
                DaysPicker(days: $days)
                TButton("Save", fill: true) { showSheet = false }.padding(.top, 28)
            }
            .themed(palette, calm: false, largeText: false)
        }
    }

    @ViewBuilder private func hero(_ palette: Palette) -> some View {
        ScreenHeader(title: "Morning, Maya", note: "Wednesday 11 November", avatar: "avatar_woman", name: "Maya") {}
        FieldCard {
            VStack(alignment: .leading, spacing: 12) {
                Heading("Upper A", .poster)
                Text("From your plan. 4 exercises, about 45 minutes")
                    .type(.small)
                    .frame(maxWidth: 150, alignment: .leading)
                Spacer()
                TButton("Start workout", icon: "arrow", kind: .onField) {}
            }
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 368, alignment: .leading)
            .background(alignment: .bottomTrailing) {
                Art(name: "pullup_woman", onAccent: true).frame(height: 400).offset(x: 40, y: 40)
            }
        }
        SectionHead("This week", trailing: "See all")
        HStack(spacing: 14) {
            GoalPills(done: 2, goal: 3)
            VStack(alignment: .leading, spacing: 4) {
                Heading("2 of 3 this week", .number)
                Text("Trained in 11 of the last 12 weeks.").type(.small).foregroundStyle(palette.muted)
            }
        }
        WeekStrip(trained: [true, false, true, false, false, false, false], today: 2).padding(.top, 20)
    }

    @ViewBuilder private func controls(_ palette: Palette) -> some View {
        SectionHead("Set rows")
        HStack(spacing: 8) {
            StepCell(value: "82.5", unit: "kg", label: "Weight", minus: {}, plus: {}, edit: {})
            StepCell(value: "5", unit: "reps", label: "Reps", minus: {}, plus: {}, edit: {})
        }
        SectionHead("Controls")
        ThemePicker(selected: $theme)
        FieldLabel("Where do you train?")
        ChipFlow(options: ["Full gym", "Home dumbbells", "Bands", "Seated setup", "No equipment"].map { ($0, $0) }) { $0 == kit } pick: { kit = $0 }
        FieldLabel("Days a week")
        DaysPicker(days: $days)
        FieldLabel("Name")
        TField("Your name", text: $name)
        SearchField("Search exercises", text: $query).padding(.top, 14)
        SettingToggle(title: "Calm motion", note: "Fewer animations", isOn: $on)
        HStack {
            TButton("Sheet", kind: .soft) { showSheet = true }
            TButton("Draw again", kind: .ghost) {}
        }
        SectionHead("Rows")
        ForEach(["pushups", "barbell-deadlift", "plank"], id: \.self) { slug in
            Row(tile: .thumb(slug), title: slug.capitalized, note: "Last time 12 kg x 12")
        }
        Row(tile: .icon("calendar"), title: "Weekly receipts", note: "Every Sunday since March")
    }

    @ViewBuilder private func charts(_ palette: Palette) -> some View {
        SectionHead("Weekly volume", trailing: "kg, last 12 weeks")
        BarChart(bars: (0..<12).map { Bar(id: $0, value: $0 == 4 ? 0 : Double(9000 + $0 * 900), label: $0 == 11 ? "Now" : "\(11 - $0)w") }, highlight: 11, target: 15000) { String(format: "%.1fk", $0 / 1000) }
        LineChart(points: (0..<12).map { .init(x: Double($0), y: 70 + Double($0 * $0) / 10) }, dots: (0..<12).map { .init(x: Double($0), y: 70 + Double($0 * $0) / 10 + Double($0 % 3) - 1) }, lastLabel: "82.5")
            .padding(.top, 30)
        HStack(spacing: 24) {
            ForEach(["star", "check", "camera", "meal", "scale"], id: \.self) { Medal(icon: $0, size: 48) }
        }
        .padding(.top, 30)
        FlowLayout(spacing: 14) {
            ForEach(["home", "book", "dumbbell", "chart", "trophy", "flame", "search", "lock", "bolt", "sun", "compass", "weight", "target", "sparkle", "user", "users", "swap", "pause", "edit", "download", "trash", "clock", "list", "body", "wand", "bell", "heart", "chat", "cloud", "mic", "link", "google", "repeat", "gear", "more"], id: \.self) { Icon($0) }
        }
        .padding(.top, 30)
    }
}
#endif
