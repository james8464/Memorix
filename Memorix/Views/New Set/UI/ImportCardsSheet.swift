import SwiftUI

struct ImportCardsSheet: View //OBJECTIVE FC-2.1, FS-4.1
{
    @Binding var isPresented: Bool
    var existingCards: Set<ImportCardsParser.Card> = []
    var onImport: ([(String, String)]) -> Void

    @State private var pastedText = ""
    @State private var format = ImportCardsParser.Format.automatic
    @State private var termDefinitionSeparator = "-"
    @State private var cardSeparator = "\\n"
    @State private var skipHeader = false
    @State private var skipDuplicates = false
    @State private var issuesOnly = false

    var body: some View
    {
        let preview = ImportCardsParser.preview(
            text: pastedText, format: format, termSeparator: termDefinitionSeparator,
            cardSeparator: cardSeparator, existing: existingCards, skipHeader: skipHeader
        )
        let pairs = preview.pairs(skipDuplicates: skipDuplicates)

        VStack(alignment: .leading, spacing: 14)
        {
            Label("Import Cards", systemImage: "square.and.arrow.down")
                .font(.title2.weight(.semibold))

            HStack
            {
                Text("Paste your notes here").font(.headline)
                Spacer()
                if format == .automatic && !pastedText.isEmpty
                {
                    Text("Using \(preview.format.rawValue.lowercased()) as the separator")
                        .foregroundStyle(.secondary)
                }
            }

            TextEditor(text: $pastedText)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(10)
                .frame(height: 136)
                .background(AppColours.cardBackground, in: RoundedRectangle(cornerRadius: 12))

            Picker("Format", selection: $format)
            {
                ForEach(ImportCardsParser.Format.allCases, id: \.self) { choice in
                    Text(choice.rawValue).tag(choice)
                }
            }
            .pickerStyle(.segmented)

            if format == .custom
            {
                HStack
                {
                    TextField("Term separator", text: $termDefinitionSeparator)
                    TextField("Card separator", text: $cardSeparator)
                }
                Text("Use \\n for a new line or \\t for a tab. For example, try -> between a term and its definition.")
                    .font(.caption)
            }
            else
            {
                Text(format == .csv
                     ? "Use two columns. Put quotation marks around fields containing commas or line breaks."
                     : "One card per line. Auto checks for tabs, pipes and hyphens. Choose CSV for comma-separated notes.")
                    .font(.caption)
            }

            HStack(spacing: 20)
            {
                Toggle("Skip header row", isOn: $skipHeader)
                Toggle("Skip exact repeats", isOn: $skipDuplicates)
            }

            Divider()

            HStack
            {
                Text("Preview").font(.headline)
                Text("\(preview.incomplete) incomplete · \(preview.duplicates) repeated")
                    .foregroundStyle(.secondary)
                Spacer()
                Toggle("Only show issues", isOn: $issuesOnly)
            }

            previewRows(preview)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 12)
            {
                Text("Incomplete rows are left out.").foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)

                Button(pairs.count == 1 ? "Import 1 card" : "Import \(pairs.count) cards")
                {
                    // Use the same selection the user just checked. //OBJECTIVE FC-2.5
                    onImport(pairs)
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(pairs.isEmpty)
            }
            .controlSize(.large)
        }
        .foregroundStyle(AppColours.primaryText)
        .padding(24)
        .frame(width: 650, height: 650)
        .background(AppColours.popupBackground)
    }

    @ViewBuilder
    private func previewRows(_ preview: ImportCardsParser.Preview) -> some View
    {
        let visible = issuesOnly ? preview.rows.filter { $0.message != nil } : preview.rows
        if let error = preview.error
        {
            Label(error, systemImage: "exclamationmark.triangle")
        }
        else if visible.isEmpty
        {
            Text(preview.rows.isEmpty ? "Paste a list to check your cards here." : "No issues found.")
                .foregroundStyle(.secondary)
        }
        else
        {
            List(visible) { row in
                HStack(alignment: .top, spacing: 12)
                {
                    Text("Row \(row.id)").font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 48, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3)
                    {
                        if let card = row.card
                        {
                            Text(verbatim: card.term).font(.headline)
                            Text(verbatim: card.definition)
                        }
                        if let message = row.message
                        {
                            let skipped = row.card == nil || skipDuplicates
                            Label("\(message) · \(skipped ? "Skipped" : "Included")",
                                  systemImage: skipped ? "minus.circle" : "doc.on.doc")
                                .font(.caption)
                        }
                    }
                }
                .padding(.vertical, 3)
            }
        }
    }
}
