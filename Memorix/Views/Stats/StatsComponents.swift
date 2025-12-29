// humanised

import SwiftUI

struct StatsSection<Content: View>: View
{
    let title: String
    let subtitle: String?
    let spacing: CGFloat
    @ViewBuilder var content: Content

    init(
        title: String,
        subtitle: String? = nil,
        spacing: CGFloat = 12,
        @ViewBuilder content: () -> Content
    )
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
                Text(title)
                    .font(.title2.weight(.semibold))
                    .foregroundColor(AppColors.primaryText)
                if let _subtitle = subtitle
                {
                    Text(_subtitle)
                        .font(.subheadline)
                        .foregroundColor(AppColors.textOpacity70)
                }
            }

            content
        }
        .padding(16)
        .appleGlassBackground(cornerRadius: 18, material: .ultraThinMaterial)
    }
}

// consistent header for the overall stats screen
struct StatsHeader: View
{
    let title: String
    let subtitle: String

    var body: some View
    {
        VStack(alignment: .leading, spacing: 6)
        {
            Text(title)
                .font(.largeTitle.weight(.bold))
                .foregroundColor(AppColors.primaryText)
            Text(subtitle)
                .font(.title3)
                .foregroundColor(AppColors.textOpacity70)
        }
    }
}

// glass helper aligned with Apple's Liquid Glass guidance
extension View
{
    func appleGlassBackground(
        cornerRadius: CGFloat,
        material: Material = .ultraThinMaterial,
        borderColor: Color = AppColors.borderColor,
        borderWidth: CGFloat = 1
    ) -> some View
    {
        self
            .background
            {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(material)
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: borderWidth)
            )
    }
}
