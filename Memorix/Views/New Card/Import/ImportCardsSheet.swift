import SwiftUI

public struct ImportCardsSheet: View {
    @Binding var isPresented: Bool
    public var onImport: (([(String, String)]) -> Void)? = nil

    @State private var pastedText: String = ""
    @State private var termDefinitionSeparator: String = "-"
    @State private var termSeparatorChoice: TermSeparatorChoice = .dash
    @State private var cardSeparatorChoice: CardSeparatorChoice = .newLine
    @State private var customCardSeparator: String = ""

    public enum CardSeparatorChoice: String, CaseIterable, Identifiable {
        case newLine = "New line"
        case semicolon = "Semicolon"
        case custom = "Custom"
        public var id: Self { self }
    }

    public enum TermSeparatorChoice: String, CaseIterable, Identifiable {
        case dash = "Dash (-)"
        case colon = "Colon (:)"
        case custom = "Custom"
        public var id: Self { self }
        var symbol: String {
            switch self {
            case .dash: return "-"
            case .colon: return ":"
            case .custom: return ""
            }
        }
    }

    public init(isPresented: Binding<Bool>, onImport: (([(String, String)]) -> Void)? = nil) {
        self._isPresented = isPresented
        self.onImport = onImport
    }

    public var body: some View {
        ZStack {
            // Background overlay with proper blur
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    isPresented = false
                }
            
            // Main popup container
            VStack(spacing: 0) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.secondary)
                    
                    Text("Import your data")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                    
                    Text("Copy and paste your data here (from Word, Excel, Google Docs, etc.)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 40)
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
                
                // Content
                VStack(spacing: 24) {
                    // Text input area
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Pasted content")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        TextEditor(text: $pastedText)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 160)
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(.regularMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(.separator, lineWidth: 1)
                                    )
                            )
                    }
                    
                    // Separators section
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Separators")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        // Term/Definition separator
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Term/Definition separator")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            
                            Picker("Term separator", selection: $termSeparatorChoice) {
                                ForEach(TermSeparatorChoice.allCases) { choice in
                                    Text(choice.rawValue).tag(choice)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: termSeparatorChoice) { _, newValue in
                                if newValue != .custom {
                                    termDefinitionSeparator = newValue.symbol
                                }
                            }
                            
                            if termSeparatorChoice == .custom {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Custom separator")
                                            .font(.body)
                                            .foregroundStyle(.secondary)
                                        
                                        Spacer()
                                        
                                        TextField("Single character", text: $termDefinitionSeparator)
                                            .textFieldStyle(.roundedBorder)
                                            .disableAutocorrection(true)
                                            .frame(width: 120)
                                            .onChange(of: termDefinitionSeparator) { _, newValue in
                                                if newValue.count > 1 {
                                                    termDefinitionSeparator = String(newValue.prefix(1))
                                                }
                                            }
                                    }
                                    
                                    Text("Enter a single character (e.g., -, :, |)")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        
                        // Card separator
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Card separator")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            
                            Picker("Card separator", selection: $cardSeparatorChoice) {
                                ForEach(CardSeparatorChoice.allCases) { choice in
                                    Text(choice.rawValue).tag(choice)
                                }
                            }
                            .pickerStyle(.segmented)
                            
                            if cardSeparatorChoice == .custom {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Custom separator")
                                            .font(.body)
                                            .foregroundStyle(.secondary)
                                        
                                        Spacer()
                                        
                                        TextField("e.g., |||", text: $customCardSeparator)
                                            .textFieldStyle(.roundedBorder)
                                            .disableAutocorrection(true)
                                            .frame(width: 120)
                                    }
                                    
                                    Text("Use the custom separator you entered above.")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
                
                // Action buttons
                HStack(spacing: 12) {
                    Button("Cancel") {
                        isPresented = false
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    
                    Spacer()
                    
                    Button(action: {
                        let _sep: String
                        switch cardSeparatorChoice {
                        case .newLine: _sep = "\n"
                        case .semicolon: _sep = ";"
                        case .custom: _sep = customCardSeparator
                        }
                        let _pairs = ImportCardsParser.parse(
                            text: pastedText,
                            termSeparator: termDefinitionSeparator,
                            cardSeparator: _sep,
                            useNewlines: cardSeparatorChoice == .newLine
                        )
                        onImport?(_pairs)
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
                .padding(.bottom, 40)
            }
            .frame(maxWidth: 600, maxHeight: 700)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.separator, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
        }
    }
}

#Preview {
    struct Wrapper: View {
        @State var presented = true
        var body: some View {
            ImportCardsSheet(isPresented: $presented)
        }
    }
    return Wrapper()
}