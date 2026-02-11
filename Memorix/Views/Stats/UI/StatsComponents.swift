import SwiftUI

struct StatsSection<Content: View>: View //OBJECTIVE ST-1.1
{
    let title: String
    let subtitle: String?
    let spacing: CGFloat
    @ViewBuilder var content: Content

    init(title: String, subtitle: String? = nil, spacing: CGFloat = 12, @ViewBuilder content: () -> Content)
    {
        self.title = title
        self.subtitle = subtitle
        self.spacing = spacing
        self.content = content()
    }

    var body: some View
    {
        VStack(alignment: .leading, spacing: spacing)
        {
            VStack(alignment: .leading, spacing: 4)
            {
                Text(title).font(.title2.weight(.semibold)).foregroundColor(AppColours.primaryText)
                if let subtitleText = subtitle {
                    Text(subtitleText).font(.subheadline).foregroundColor(AppColours.textOpacity70)
                }
            }
            content
        }
        .padding(16)
        .appleGlassBackground(cornerRadius: 18, material: .ultraThinMaterial)
    }
}


struct StatsHeader: View
{
    let title: String
    let subtitle: String

    var body: some View
    {
        VStack(alignment: .leading, spacing: 6)
        {
            Text(title).font(.largeTitle.weight(.bold)).foregroundColor(AppColours.primaryText)
            Text(subtitle).font(.title3).foregroundColor(AppColours.textOpacity70)
        }
    }
}

struct StatsUnavailableView: View
{
    let message: String

    var body: some View
    {
        StatsEmptyStateView(title: "Unable to load analytics", message: message, icon: "exclamationmark.triangle", actionTitle: nil, action: nil)
    }
}

extension View
{
    func appleGlassBackground(cornerRadius: CGFloat, material: Material = .ultraThinMaterial, borderColor: Color = AppColours.borderColor, borderWidth: CGFloat = 1) -> some View
    {
        self.background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(material)
        }
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).stroke(borderColor, lineWidth: borderWidth)
        )
    }
}
