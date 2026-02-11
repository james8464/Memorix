import Foundation
import SQLite

// check previous navigation
func canNavigateToPrevious(currentIndex: Int, cardCount: Int) -> Bool //OBJECTIVE GM-1.1
{
    return cardCount > 0 && currentIndex > 0
}

// check next navigation
func canNavigateToNext(currentIndex: Int, cardCount: Int, isCurrentCardSelected: Bool) -> Bool
{
    return cardCount > 0 && isCurrentCardSelected
}

// calculate next card index
func calculateNextCardIndex(currentIndex: Int, cardCount: Int) -> Int?
{
    return currentIndex + 1
}

// calculate previous card index
func calculatePreviousCardIndex(currentIndex: Int) -> Int?
{
    return currentIndex - 1
}

// check all cards scored
func areAllCardsScored(selections: [Score?]) -> Bool
{
    return selections.allSatisfy { $0 != nil }
}

// check last card
func isLastCard(currentIndex: Int, cardCount: Int) -> Bool
{
    return cardCount > 0 && currentIndex == cardCount - 1
}
