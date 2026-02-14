import SwiftUI

enum AppStyle {
    static let background = Color(.systemBackground)
    static let cardBackground = Color(.secondarySystemBackground)
    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
    static let accent = Color(red: 0.20, green: 0.45, blue: 0.95)
    static let warning = Color(red: 0.95, green: 0.35, blue: 0.25)
    static let dialInner = Color(.secondarySystemBackground)
    static let dialOuter = Color(.tertiarySystemBackground)

    static let cornerRadius: CGFloat = 18
    static let shadow = Color.black.opacity(0.08)
}

struct Card<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding()
            .background(AppStyle.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppStyle.cornerRadius, style: .continuous))
            .shadow(color: AppStyle.shadow, radius: 10, x: 0, y: 6)
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundColor(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundColor(AppStyle.primaryText)
    }
}
