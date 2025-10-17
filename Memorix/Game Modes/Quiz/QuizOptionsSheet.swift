import SwiftUI
import Foundation

// Quiz options popup sheet
struct QuizOptionsSheet: View {
    let deckName: String
    @Binding var shuffle: Bool
    @Binding var includeTermToDef: Bool
    @Binding var includeDefToTerm: Bool
    @Binding var questionCountText: String
    @State private var validationError: String? = nil
    @State private var isLoading: Bool = false
    var onCancel: () -> Void
    var onStart: (Int) -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Start Quiz")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                    if !deckName.isEmpty {
                        Text(deckName)
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) { onCancel() }
                    .buttonStyle(.borderless)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                // Shuffle
                HStack {
                    Label("Shuffle Questions", systemImage: "shuffle")
                    Spacer()
                    Toggle("", isOn: $shuffle)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                .padding(12)

                Divider().overlay(Color.white.opacity(0.08))

                // Directions section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Question Directions")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                    HStack {
                        Label("Term → Definition", systemImage: "arrow.right.circle")
                        Spacer()
                        Toggle("", isOn: $includeTermToDef)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)

                    HStack {
                        Label("Definition → Term", systemImage: "arrow.left.circle")
                        Spacer()
                        Toggle("", isOn: $includeDefToTerm)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)

                    Text("Include at least one direction.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }

                Divider().overlay(Color.white.opacity(0.08))

                // Count section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Number of Questions")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    HStack(spacing: 12) {
                        TextField("e.g. 10", text: $questionCountText)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .onChange(of: questionCountText) { _, newValue in
                                let digits = newValue.filter { $0.isNumber }
                                if digits != newValue { questionCountText = digits }
                            }
                        #if os(iOS)
                            .keyboardType(.numberPad)
                        #endif
                    }
                    Text("Enter the number of questions you want to answer.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let validationError {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Color.orange)
                            Text(validationError)
                        }
                        .font(.caption)
                        .foregroundStyle(Color.orange)
                        .padding(.top, 2)
                    }
                }
                .padding(12)
            }

            // Primary action
            Button(action: {
                startQuiz()
            }) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "play.fill")
                    }
                    Text("Start Quiz")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.blue)
                )
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
        }
        .padding(20)
        .frame(maxWidth: 400)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
    
    private func startQuiz() {
        // Clear previous validation errors
        validationError = nil
        
        // Validate input format
        guard let requestedCount = Int(questionCountText), requestedCount > 0 else {
            validationError = "Please enter a valid number of questions (at least 1)."
            return
        }
        
        // Validate directions
        if !(includeTermToDef || includeDefToTerm) {
            validationError = "Select at least one question direction."
            return
        }
        
        // Show loading state
        isLoading = true
        
        // Validate against actual card count asynchronously
        validateAndStartQuiz(requestedCount: requestedCount)
    }
    
    private func validateAndStartQuiz(requestedCount: Int) {
        // Get the card count using the same approach as SetDetailModel
        DispatchQueue.global(qos: .userInitiated).async {
            let cardCount = getCardCountForSet()
            
            DispatchQueue.main.async {
                isLoading = false
                
                if cardCount == 0 {
                    validationError = "This set appears to be empty or could not be loaded."
                    return
                }
                
                if requestedCount > cardCount {
                    validationError = "You only have \(cardCount) card\(cardCount == 1 ? "" : "s") in this set."
                    return
                }
                
                // All validation passed, start the quiz
                onStart(requestedCount)
            }
        }
    }
    
    private func getCardCountForSet() -> Int {
        guard let username = UserSession.currentUsername else { return 0 }
        let root = DatabaseManager.userFolderURL(username: username)
        guard let setURL = AllDecksActions.findSetFileURL(named: deckName, under: root) else { return 0 }
        guard let data = try? Data(contentsOf: setURL) else { return 0 }
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { return 0 }
        let cardsAny = json["cards"] as? [Any] ?? []
        return cardsAny.count
    }
}

#Preview {
    QuizOptionsSheet(
        deckName: "Sample Deck",
        shuffle: .constant(true),
        includeTermToDef: .constant(true),
        includeDefToTerm: .constant(true),
        questionCountText: .constant("10"),
        onCancel: {},
        onStart: { _ in }
    )
}
