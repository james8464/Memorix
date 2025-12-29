// humanised

import SwiftUI

struct StatsEmptyStateView: View
{
    let title: String
    let message: String
    let icon: String
    let actionTitle: String?
    let action: (() -> Void)?
    
    var body: some View
    {
        ZStack
        {
            Color.clear
            
            VStack(spacing: 18)
            {
                Image(systemName: icon)
                    .font(.system(size: 72, weight: .regular))
                    .foregroundColor(.orange)
                    .symbolRenderingMode(.hierarchical)
                    .accessibilityHidden(true)
                
                Text(title)
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(AppColors.primaryText)
                    .multilineTextAlignment(.center)
                
                Text(message)
                    .font(.callout)
                    .foregroundColor(AppColors.textOpacity70)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                
                if let _actionTitle = actionTitle, let _action = action
                {
                    Button(_actionTitle, action: _action)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.regular)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minHeight: 520)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}


