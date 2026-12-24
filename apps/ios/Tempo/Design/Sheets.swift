import SwiftUI

/// The content of a bottom sheet. It is as tall as what is in it, up to nearly the full screen, then scrolls.
struct SheetBody<Content: View>: View {
    let title: String?
    var note: String?
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette
    @State private var height: CGFloat = 320

    init(_ title: String?, note: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    Heading(title, .title)
                        .accessibilityAddTraits(.isHeader)
                }
                if let note {
                    Text(note)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                        .padding(.top, 10)
                }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 34)
            .padding(.bottom, 20)
            .contentShape(.rect)
            .onTapGesture(perform: Keyboard.dismiss)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                height = newHeight
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.immediately)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Metrics.radiusCard)
        .presentationBackground(palette.surface)
    }
}
