import SwiftUI

struct EditSetView: View {
    let set: FlashcardSet

    var body: some View {
        VStack(spacing: 16) {
            Text("Edit Set")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
            Text("\(set.name)")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(0.9))
            Spacer()
            // Empty placeholder content for now
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .frame(maxWidth: .infinity)
                .frame(height: 260)
            Spacer()
        }
        .padding()
        .background(AppColors.background.ignoresSafeArea())
        .navigationTitle("Edit")
    }
}

#Preview {
    EditSetView(set: FlashcardSet(name: "Sample Set"))
}
