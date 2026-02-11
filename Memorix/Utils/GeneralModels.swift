import Foundation
import SwiftUI

public struct Flashcard //OBJECTIVE FC-1.1, FC-4.1, FC-5.1
{
    let term: String
    let definition: String
    let termMediaPath: String?
    let definitionMediaPath: String?

    // constructor
    init(term: String, definition: String, termMediaPath: String? = nil, definitionMediaPath: String? = nil)
    {
        self.term = term
        self.definition = definition
        self.termMediaPath = termMediaPath
        self.definitionMediaPath = definitionMediaPath
    }

    var formattedTerm: AttributedString
    {
        return MarkupParser.parseSavedMarkup(term, defaultFontSize: 20, defaultFontWeight: .regular, defaultTextColor: AppColours.primaryText)
    }

    // formatted definition for display
    var formattedDefinition: AttributedString
    {
        return MarkupParser.parseSavedMarkup(definition, defaultFontSize: 20, defaultFontWeight: .regular, defaultTextColor: AppColours.primaryText)
    }

    // plain term for comparisons
    var plainTerm: String
    {
        let _stripped = MarkupParser.stripMarkup(term)
        return _stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }


    // plain definition for comparisons
    var plainDefinition: String
    {
        let _stripped = MarkupParser.stripMarkup(definition)
        return _stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}


struct Folder: Identifiable, Hashable
{
    let id: UUID
    var name: String
    var children: [Node]

    // constructor
    init(id: UUID = UUID(), name: String, children: [Node] = [])
    {
        self.id = id
        self.name = name
        self.children = children
    }
}


struct FlashcardSet: Identifiable, Hashable
{
    let id: UUID
    var name: String

    // constructor
    init(id: UUID = UUID(), name: String)
    {
        self.id = id
        self.name = name
    }
}


public enum GameMode: String
{
    case flashcard
    case quiz
    case blocks
    case memoryLadder
    case ticTacToe
}
