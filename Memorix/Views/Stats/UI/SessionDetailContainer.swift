import SwiftUI

struct SessionDetailContainer<Content: View>: View //OBJECTIVE ST-1.2
{
    let title: String
    @Binding var isPresented: Bool
    let content: Content

    init(title: String, isPresented: Binding<Bool>, @ViewBuilder content: () -> Content)
    {
        self.title = title; self._isPresented = isPresented; self.content = content()
    }

    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColours.background.edgesIgnoringSafeArea(.all)

            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColours.popupBackground)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColours.borderColor, lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            ScrollView(showsIndicators: false)
            {
                VStack(alignment: .leading, spacing: 20)
                {
                    content
                }
                .padding(.vertical, 20)
            }

            Button { isPresented = false }
            label:
            {
                Image(systemName: "xmark")
                    .foregroundColor(AppColours.textOpacity85)
                    .font(.title2)
                    .padding(12)
            }
            .buttonStyle(.plain)
            .padding([.top, .trailing], 12)
        }
    }
}
