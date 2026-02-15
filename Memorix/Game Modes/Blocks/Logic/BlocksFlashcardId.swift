import SwiftUI
import SQLite

// looks up a flashcard id using term and definition
func ensureBlocksFlashcardId(question: Flashcard, database: Connection?, setId: Int?) -> Int64? //OBJECTIVE GM-3.1
{
    return findOrCreateBlocksFlashcard(question: question, setId: setId, database: database)
}
