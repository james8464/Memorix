import SwiftUI
import Foundation

final class NewSetViewModel: ObservableObject
{
    // stores the set used for editing
    let editingSet: FlashcardSet?

    // tracks search text
    @Published var query: String = ""

    // stores editable drafts
    @Published var drafts: [CardDraft] = Array(repeating: .init(term: AttributedString(""), definition: AttributedString("")), count: 3) //OBJECTIVE FC-1.1, FC-1.2, FC-1.3

    // stores the current title
    @Published var setTitle: String = "Untitled Set"

    // shows save results
    @Published var showSaveSuccess: Bool = false
    @Published var showSaveError: Bool = false
    @Published var saveMessage: String = ""

    // tracks file paths
    @Published var draftFileURL: URL? = nil
    @Published var savedFileURL: URL? = nil
    @Published var isSaved: Bool = false

    // stores difficulty and play counts
    @Published var difficultyLevelText: String = "—"
    @Published var gameModePlayCounts: [String: Int] = [:]

    // stores formatting toggles
    @Published var boldActionTick: Int = 0
    @Published var italicActionTick: Int = 0
    @Published var underlineActionTick: Int = 0
    @Published var strikeActionTick: Int = 0
    @Published var highlightActionTick: Int = 0
    @Published var selectedHighlightColor: Color = .yellow
    @Published var textColorActionTick: Int = 0
    @Published var selectedTextColor: Color = .red
    @Published var subscriptActionTick: Int = 0
    @Published var superscriptActionTick: Int = 0

    // tracks sheet state
    @Published var showImportSheet: Bool = false
    @Published var showGenerateSheet: Bool = false
    @Published var showSaveLocationSelector: Bool = false
    @Published var chosenSaveFolder: URL? = nil
    @Published var pendingGameMode: String? = nil

    // tracks clear data flow
    @Published var showClearDataConfirmation: Bool = false
    @Published var clearDataMessage: String = ""
    @Published var showClearDataResult: Bool = false

    // stores the auto add timing
    var lastAutoAddTime: Date = Date.distantPast

    // keeps init minimal
    init(editingSet: FlashcardSet?)
    {
        self.editingSet = editingSet
    }

    // filters complete cards
    var validCards: [CardDraft]
    {
        var _cards: [CardDraft] = []

        for _draft in drafts
        {
            if !isBlank(_draft.term) && !isBlank(_draft.definition)
            {
                _cards.append(_draft)
            }
        }

        return _cards
    }

    // filters non-empty cards
    var cardsToPersist: [CardDraft]
    {
        var _cards: [CardDraft] = []

        for _draft in drafts
        {
            if !(isBlank(_draft.term) && isBlank(_draft.definition))
            {
                _cards.append(_draft)
            }
        }

        return _cards
    }

    // exposes the total card count
    var cardCount: Int
    {
        return validCards.count
    }
}
