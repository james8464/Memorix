// humanised

import SwiftUI

struct FlashcardPreviewCard: View
{
    let flashcard: FlashcardWithQuality
    var onTermChanged: (String) -> Void
    var onDefinitionChanged: (String) -> Void
    
    @State private var editingTerm: String = ""
    @State private var editingDefinition: String = ""
    @State private var isEditingTerm: Bool = false
    @State private var isEditingDefinition: Bool = false
    
    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            VStack(alignment: .leading, spacing: 8)
            {
                if isEditingTerm
                {
                    TextField("Term", text: $editingTerm)
                        .textFieldStyle(.plain)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .padding(8)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(AppColors.cardBackgroundLight)
                        )
                        .onSubmit
                        {
                            onTermChanged(editingTerm)
                            isEditingTerm = false
                        }
                }
                else
                {
                    Text(flashcard.term)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .onTapGesture
                        {
                            editingTerm = flashcard.term
                            isEditingTerm = true
                        }
                }
                
                if isEditingDefinition
                {
                    TextField("Definition", text: $editingDefinition, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity80)
                        .lineLimit(3...6)
                        .padding(8)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(AppColors.cardBackgroundLight)
                        )
                        .onSubmit
                        {
                            onDefinitionChanged(editingDefinition)
                            isEditingDefinition = false
                        }
                }
                else
                {
                    Text(flashcard.definition)
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity80)
                        .onTapGesture
                        {
                            editingDefinition = flashcard.definition
                            isEditingDefinition = true
                        }
                }
                
                if let _issue = flashcard.quality.primaryIssue, _issue != "Good"
                {
                    HStack(spacing: 4)
                    {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.yellow)
                        Text(getIssueMessage(_issue))
                            .font(.caption2)
                            .foregroundStyle(Color.yellow)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(AppColors.cardBackground)
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
            
            if let _issue = flashcard.quality.primaryIssue, _issue != "Good"
            {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Color.yellow)
                    .padding(8)
            }
        }
        .onAppear
        {
            editingTerm = flashcard.term
            editingDefinition = flashcard.definition
        }
    }
    
    private func getIssueMessage(_ issue: String) -> String
    {
        switch issue
        {
        case "TooLong":
            return "Too long"
        case "TermRepetition":
            return "Term repetition"
        default:
            return "Quality issue"
        }
    }
}

