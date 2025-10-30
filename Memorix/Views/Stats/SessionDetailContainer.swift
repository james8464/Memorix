import SwiftUI

struct SessionDetailContainer<Content: View>: View {
    let title: String
    @Binding var isPresented: Bool
    let content: Content

    // wraps detail content in a consistent glass panel with a close button
    init(title: String, isPresented: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title
        self._isPresented = isPresented
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppColors.background
                .edgesIgnoringSafeArea(.all)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    content
                }
                .padding(.vertical, 20)
            }

            Button(action: {
                isPresented = false
            }) {
                Image(systemName: "xmark")
                    .foregroundColor(AppColors.textOpacity85)
                    .font(.title2)
                    .padding(12)
            }
            .buttonStyle(.plain)
            .padding([.top, .trailing], 12)
        }
    }
}


