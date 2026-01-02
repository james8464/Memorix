// humanised

import SwiftUI
import Foundation

struct QuizOptionsSheet: View
{
    let deckName: String
    let flashcardSet: FlashcardSet?
    @Binding var shuffle: Bool
    @Binding var includeTermToDef: Bool
    @Binding var includeDefToTerm: Bool
    @Binding var allowTypedAnswers: Bool
    @Binding var allowMultipleChoice: Bool
    @Binding var questionCountText: String
    @State private var showValidationAlert: Bool = false
    @State private var validationMessage: String = ""
    @State private var isLoading: Bool = false
    var onCancel: () -> Void
    var onStart: (Int) -> Void

    var body: some View
    {
        VStack(spacing: 16)
        {
            VStack(alignment: .leading, spacing: 2)
            {
                Text("Start Quiz")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)
                if !deckName.isEmpty
                {
                    Text(deckName)
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)

            VStack(spacing: 0)
            {
                HStack
                {
                    Label("Shuffle Questions", systemImage: "shuffle")
                    Spacer()
                    Toggle("", isOn: $shuffle)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                .padding(12)

                Divider().overlay(Color.white.opacity(0.08))

                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Question Directions")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                    HStack
                    {
                        Label("Term → Definition", systemImage: "arrow.right.circle")
                        Spacer()
                        Toggle("", isOn: $includeTermToDef)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)

                    HStack
                    {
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

                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Answer Types")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                    HStack
                    {
                        Label("Typed Answers", systemImage: "keyboard")
                        Spacer()
                        Toggle("", isOn: $allowTypedAnswers)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)

                    HStack
                    {
                        Label("Multiple Choice", systemImage: "list.bullet")
                        Spacer()
                        Toggle("", isOn: $allowMultipleChoice)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)

                    Text("Select at least one answer type.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }

                Divider().overlay(Color.white.opacity(0.08))

                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Number of Questions")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    HStack(spacing: 12)
                    {
                        TextField("e.g. 10", text: $questionCountText)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .onChange(of: questionCountText)
                            {
                                _, _newValue in
                                let _digits = _newValue.filter
                                {
                                    $0.isNumber
                                }
                                if _digits != _newValue
                                {
                                    questionCountText = _digits
                                }
                            }
                    }
                    Text("Enter the number of questions you want to answer.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
            }

            Spacer()
            
            // Action buttons - positioned at bottom trailing corner (macOS HIG requirement)
            HStack(spacing: 12)
            {
                Button("Cancel", role: .cancel)
                {
                    onCancel()
                }
                .buttonStyle(.bordered)
                
                Button(action:
                {
                    startQuiz()
                })
                {
                    HStack(spacing: 8)
                    {
                        if isLoading
                        {
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                        else
                        {
                            Image(systemName: "play.fill")
                        }
                        Text("Start Quiz")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                            .fill(Color.blue)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20)
        .frame(maxWidth: 400)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.strongBorderColor, lineWidth: 1)
        )
        .alert("Validation Error", isPresented: $showValidationAlert)
        {
            Button("OK", role: .cancel) {}
        }
        message:
        {
            Text(validationMessage)
        }
    }
    
    private func startQuiz()
    {
        // validate input format
        guard let _requestedCount = Int(questionCountText), _requestedCount > 0 else
        {
            validationMessage = "Please enter a valid number of questions (at least 1)."
            Sound.error()
            showValidationAlert = true
            return
        }
        
        // validate directions
        if !(includeTermToDef || includeDefToTerm)
        {
            validationMessage = "Select at least one question direction."
            Sound.error()
            showValidationAlert = true
            return
        }
        
        // validate answer types
        if !(allowTypedAnswers || allowMultipleChoice)
        {
            validationMessage = "Select at least one answer type."
            Sound.error()
            showValidationAlert = true
            return
        }
        
        // validate against reasonable maximum (1000 cards should be enough for any set)
        if _requestedCount > 1000
        {
            validationMessage = "Please enter a number of questions between 1 and 1000."
            Sound.error()
            showValidationAlert = true
            return
        }
        
        onStart(_requestedCount)
    }
    
}

#Preview
{
    QuizOptionsSheet(
        deckName: "Sample Deck",
        flashcardSet: FlashcardSet(name: "Sample Deck"),
        shuffle: .constant(true),
        includeTermToDef: .constant(true),
        includeDefToTerm: .constant(true),
        allowTypedAnswers: .constant(true),
        allowMultipleChoice: .constant(false),
        questionCountText: .constant("10"),
        onCancel: {},
        onStart:
        {
            _ in
        }
    )
}
