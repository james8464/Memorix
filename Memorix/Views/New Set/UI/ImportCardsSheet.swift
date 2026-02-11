
import SwiftUI

struct ImportCardsSheet: View //OBJECTIVE FC-2.1, FS-4.1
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
                        .foregroundStyle(AppColours.primaryText)
                    
                    Text("Import Cards")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(AppColours.primaryText)
                }
                .padding(.top, 32)
                
                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Paste your notes here")
                        .font(.headline)
                        .foregroundStyle(AppColours.primaryText)
                    
                    TextEditor(text: $pastedText)
                        .font(.system(size: 14))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 200)
                        .padding(12)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                .fill(AppColours.cardBackground)
                                .overlay(
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .stroke(AppColours.borderColor, lineWidth: 1)
                                )
                        )
                }
                .padding(.horizontal, 32)
                
                VStack(alignment: .leading, spacing: 12)
                {
                    Text("Separators")
                        .font(.headline)
                        .foregroundStyle(AppColours.primaryText)
                    
                    HStack(spacing: 16)
                    {
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text("Between term and definition")
                                .font(.subheadline)
                                .foregroundStyle(AppColours.textOpacity80)
                            
                            TextField("e.g., - or : or ->", text: $termDefinitionSeparator)
                                .textFieldStyle(.plain)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(AppColours.primaryText)
                                .padding(12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                        .fill(AppColours.cardBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .stroke(AppColours.borderColor, lineWidth: 1)
                                        )
                                )
                            
                            Text("Enter the separator that appears between terms and definitions")
                                .font(.caption)
                                .foregroundStyle(AppColours.textOpacity60)
                        }
                        .frame(maxWidth: .infinity)
                        
                        VStack(alignment: .leading, spacing: 8)
                        {
                            Text("Between each card")
                                .font(.subheadline)
                                .foregroundStyle(AppColours.textOpacity80)
                            
                            TextField("e.g., \\n for newline or |", text: $cardSeparator)
                                .textFieldStyle(.plain)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(AppColours.primaryText)
                                .padding(12)
                                .background(
                                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                        .fill(AppColours.cardBackground)
                                        .overlay(
                                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                                .stroke(AppColours.borderColor, lineWidth: 1)
                                        )
                                )
                            
                            Text("Enter separator between cards. Use \\n for newline, or any character like |")
                                .font(.caption)
                                .foregroundStyle(AppColours.textOpacity60)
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
                        let _pairs = ImportCardsParser.parse(text: pastedText, termSeparator: termDefinitionSeparator, cardSeparator: cardSeparator) //OBJECTIVE FC-2.5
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
                    .fill(AppColours.popupBackground)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColours.borderColor, lineWidth: 1)
            )
            .shadow(color: AppColours.textShadowColor, radius: 20, x: 0, y: 10)
        }
    }
}
