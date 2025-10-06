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

    // shows a sheet that lets you paste and import flashcards
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection
            pasteSection
            separatorsSection
            Spacer(minLength: 4)
            actionButtonsSection
        }
        .padding(20)
        .background(
            AppColors.background.ignoresSafeArea()
        )
        .frame(
            minWidth: 560,
            idealWidth: 700,
            maxWidth: .infinity,
            minHeight: 480,
            maxHeight: .infinity,
            alignment: .topLeading
        )
    }

    // shows the header explaining the import process
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Import your data")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.white)
            Text("Copy and paste your data here (from Word, Excel, Google Docs, etc.)")
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.8))
        }
    }

    // provides a text editor to paste content to import
    private var pasteSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Pasted content")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.7))
            TextEditor(text: $pastedText)
                .font(.system(size: 16))
                .scrollContentBackground(.hidden)
                .frame(minHeight: 220)
                .padding(12)
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
                .foregroundStyle(Color.white)
        }
    }

    // lets you choose how terms and cards are separated
    private var separatorsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Separators")
                .font(.headline)
                .foregroundStyle(Color.white)

            // Term/Definition separator
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("Term/Definition separator")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                    Spacer()
                    Picker("", selection: $termSeparatorChoice) {
                        ForEach(TermSeparatorChoice.allCases) { choice in
                            Text(choice.rawValue).tag(choice)
                        }
                    }
                    .labelsHidden()
                    .accessibilityLabel(Text("Term/Definition separator"))
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 360)
                    .onChange(of: termSeparatorChoice) { _, newValue in
                        if newValue != .custom {
                            termDefinitionSeparator = newValue.symbol
                        }
                    }
                }

                if termSeparatorChoice == .custom {
                    HStack(spacing: 10) {
                        Text("Custom separator")
                            .foregroundStyle(Color.white.opacity(0.9))
                        Spacer()
                        TextField("Single character", text: $termDefinitionSeparator)
                            .textFieldStyle(.plain)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(width: 88)
                            .background(
                                .ultraThinMaterial,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )
                            .foregroundStyle(Color.white)
                            .onChange(of: termDefinitionSeparator) { _, newValue in
                                if newValue.count > 1 {
                                    termDefinitionSeparator = String(newValue.prefix(1))
                                }
                            }
                    }
                    Text("Enter a single character (e.g., -, :, |)")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                } else {
                    Text(termSeparatorChoice == .custom ? "Selected: Custom" : "Selected: '\(termSeparatorChoice.symbol)'")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
            }

            // Card separator
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("Card separator")
                        .foregroundStyle(Color.white.opacity(0.9))
                    Spacer()
                    Picker("Card separator", selection: $cardSeparatorChoice) {
                        ForEach(CardSeparatorChoice.allCases) { choice in
                            Text(choice.rawValue).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 340)
                }

                if cardSeparatorChoice == .custom {
                    HStack(spacing: 10) {
                        Text("Custom separator")
                            .foregroundStyle(Color.white.opacity(0.9))
                        Spacer()
                        TextField("e.g., |||", text: $customCardSeparator)
                            .textFieldStyle(.plain)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: 340)
                            .background(
                                .ultraThinMaterial,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )
                            .foregroundStyle(Color.white)
                    }
                }

                Group {
                    switch cardSeparatorChoice {
                    case .newLine:
                        Text("Each card is separated by a new line.")
                    case .semicolon:
                        Text("Each card is separated by ';'.")
                    case .custom:
                        Text("Use the custom separator you entered above.")
                    }
                }
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.7))
            }
        }
    }

    // provides cancel and import actions for the sheet
    private var actionButtonsSection: some View {
        HStack(spacing: 12) {
            Button(action: { isPresented = false }) {
                Text("Cancel import")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(
                        .thinMaterial,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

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
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.down")
                    Text("Import")
                }
                .font(.system(size: 18, weight: .semibold))
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .foregroundStyle(Color.white)
            }
            .buttonStyle(.borderedProminent)
            .tint(.accentColor)
            .controlSize(.large)
            .clipShape(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .shadow(
                color: Color.accentColor.opacity(0.35),
                radius: 12,
                x: 0,
                y: 6
            )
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

