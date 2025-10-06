import SwiftUI

struct AccountView: View
{
    // Shows the account placeholder view
    var body: some View
    {
        VStack(spacing: 16)
        {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Account")
                .font(.title2.weight(.semibold))

            Text("This screen is under construction.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .overlay(alignment: .topTrailing)
        {
            UnifiedSearchBar(
                username: UserSession.currentUsername,
                placeholder: "Search decks, cards…"
            )
            { hit in
                #if DEBUG
                let s = String(format: "%.2f", hit.score)
                print(
                    "[AccountView] Selected search hit: \(hit.name) [\(hit.type)] score=\(s) (id=\(hit.id))"
                )
                #endif
            }
            .frame(maxWidth: 360)
            .padding(.top, 16)
            .padding(.horizontal, 16)
        }
    }
}

#Preview
{
    AccountView()
}
