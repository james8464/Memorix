import SwiftUI

struct ImportCardsSheet: View {
    @Binding var isPresented: Bool
    var onImport: ([(String, String)]) -> Void
    
    @State private var pastedText: String = ""
    @State private var termDefinitionSeparator: String = "-"
    @State private var cardSeparator: String = "\\n"
    
    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    isPresented = false
                }
            
            // Main popup container
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text("Import Cards")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                }
                .padding(.top, 32)
                
                // Text input area
                VStack(alignment: .leading, spacing: 8) {
                    Text("Paste your notes here")
                        .font(.headline)
                        .foregroundStyle(AppColors.primaryText)
                    
                    TextEditor(text: $pastedText)
                        .font(.system(size: 14))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 200)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(AppColors.cardBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(AppColors.borderColor, lineWidth: 1)
                                )
                        )
                }
                .padding(.horizontal, 32)
                
                // Separators section
                VStack(alignment: .leading, spacing: 20) {
                    Text("Separators")
                        .font(.headline)
                        .foregroundStyle(AppColors.primaryText)
                    
                    // Term/Definition separator
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Between term and definition")
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textOpacity80)
                        
                        TextField("e.g., - or :", text: $termDefinitionSeparator)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(AppColors.primaryText)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(AppColors.cardBackground)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(AppColors.borderColor, lineWidth: 1)
                                    )
                            )
                            .onChange(of: termDefinitionSeparator) { _, newValue in
                                // Limit to single character
                                if newValue.count > 1 {
                                    termDefinitionSeparator = String(newValue.prefix(1))
                                }
                            }
                        
                        Text("Enter a single character that separates terms from definitions")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                    
                    // Card separator
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Between each card")
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textOpacity80)
                        
                        TextField("e.g., \\n for newline or |", text: $cardSeparator)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(AppColors.primaryText)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(AppColors.cardBackground)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(AppColors.borderColor, lineWidth: 1)
                                    )
                            )
                        
                        Text("Enter separator between cards. Use \\n for newline, or any character like |")
                            .font(.caption)
                            .foregroundStyle(AppColors.textOpacity60)
                    }
                }
                .padding(.horizontal, 32)
                
                // Action buttons
                HStack(spacing: 12) {
                    Button("Cancel") {
                        isPresented = false
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    
                    Spacer()
                    
                    Button(action: {
                        let pairs = ImportCardsParser.parse(
                            text: pastedText,
                            termSeparator: termDefinitionSeparator,
                            cardSeparator: cardSeparator
                        )
                        onImport(pairs)
                        isPresented = false
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.down")
                            Text("Import")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
            .frame(width: 600, height: 650)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            .shadow(color: AppColors.textShadowColor, radius: 20, x: 0, y: 10)
        }
    }
}

