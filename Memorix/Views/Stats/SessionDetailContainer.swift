// humanised

import SwiftUI

struct SessionDetailContainer<Content: View>: View
{
    let title: String
    @Binding var isPresented: Bool
    let content: Content

    init(title: String, isPresented: Binding<Bool>, @ViewBuilder content: () -> Content)
    {
        self.title = title
        self._isPresented = isPresented
        self.content = content()
    }

    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            AppColors.background
                .edgesIgnoringSafeArea(.all)

            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColors.popupBackground)
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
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

            Button(action:
            {
                isPresented = false
            })
            {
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


