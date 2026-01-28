// humanised

import SwiftUI

struct ImportCardsSheet: View
{
    @Binding var isPresented: Bool
    var onImport: ([(String, String)]) -> Void
    
    @State private var pastedText: String = ""
    @State private var termDefinitionSeparator: String = "-"
    @State private var cardSeparator: String = "\\n"
    
    var body: some View
    {
        ZStack
        {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture
                {
                    isPresented = false
                }
            
            VStack(spacing: 24)
            {
                VStack(spacing: 8)
                {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text("Import Cards")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                }
                .padding(.top, 32)
                
                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Paste your notes here")
                        .font(.headline)
                        .foregroundStyle(AppColors.primaryText)
                    
                    TextEditor(text: $pastedText)
                        .font(.system(size: 14))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 200)
                        .padding(12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill(AppColors.cardBackground)
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                )
                        )
                }
                .padding(.horizontal, 32)
                
                VStack(alignment: .leading, spacing: 12)
                {
                    Text("Separators")
                        .font(.headline)
                        .foregroundStyle(AppColors.primaryText)
                    
                    HStack(spacing: 16)
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text("Between term and definition")
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textOpacity80)
                            
                            TextField("e.g., - or : or ->", text: $termDefinitionSeparator)
                                .textFieldStyle(.plain)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                        .fill(AppColors.cardBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .stroke(AppColors.borderColor, lineWidth: 1)
                                        )
                                )
                            
                            Text("Enter the separator that appears between terms and definitions")
                                .font(.caption)
                                .foregroundStyle(AppColors.textOpacity60)
                        }
                        .frame(maxWidth: .infinity)
                        
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text("Between each card")
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textOpacity80)
                            
                            TextField("e.g., \\n for newline or |", text: $cardSeparator)
                                .textFieldStyle(.plain)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                        .fill(AppColors.cardBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .stroke(AppColors.borderColor, lineWidth: 1)
                                        )
                                )
                            
                            Text("Enter separator between cards. Use \\n for newline, or any character like |")
                                .font(.caption)
                                .foregroundStyle(AppColors.textOpacity60)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 32)
                
                Spacer()
                
                // action buttons - positioned at bottom trailing corner (macOS HIG requirement)
                HStack(spacing: 12)
                {
                    Button("Cancel")
                    {
                        isPresented = false
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    
                    Button(action:
                    {
                        let _pairs = ImportCardsParser.parse(
                            text: pastedText,
                            termSeparator: termDefinitionSeparator,
                            cardSeparator: cardSeparator
                        )
                        onImport(_pairs)
                        isPresented = false
                    })
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: "square.and.arrow.down")
                            Text("Import")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
            .frame(width: 600, height: 650)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(AppColors.popupBackground)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            .shadow(color: AppColors.textShadowColor, radius: 20, x: 0, y: 10)
        }
    }
}

