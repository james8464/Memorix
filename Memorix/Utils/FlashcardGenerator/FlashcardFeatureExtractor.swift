
import Foundation

class FlashcardFeatureExtractor
{
    static func extractFeatures(from flashcard: (term: String, definition: String)) -> [String: Double]
    {
        let termText: String = flashcard.term
        let definitionText: String = flashcard.definition

        // calculate basic text measurements
        let termLength: Double = Double(termText.count)
        let termWords: [String] = termText.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let termWordCount: Double = Double(termWords.count)

        let definitionLength: Double = Double(definitionText.count)
        let definitionWords: [String] = definitionText.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let definitionWordCount: Double = Double(definitionWords.count)

        // calculate ratio of term to definition length
        var termDefinitionRatio: Double = 0.0
        if definitionLength > 0
        {
            termDefinitionRatio = termLength / definitionLength
        }
        else
        {
            termDefinitionRatio = 999.0
        }

        // check if term is a question
        let hasQuestionMark: Double = termText.contains("?") ? 1.0 : 0.0

        // check for vague words in definition
        let vagueWords: [String] =
        [
            "thing",
            "stuff",
            "something",
            "various",
            "many",
            "some"
        ]
        let definitionLowercase: String = definitionText.lowercased()
        var hasVagueWords: Double = 0.0
        var foundVagueWord: Bool = false
        var wordIndex: Int = 0
        while !foundVagueWord && wordIndex < vagueWords.count
        {
            if definitionLowercase.contains(vagueWords[wordIndex])
            {
                hasVagueWords = 1.0
                foundVagueWord = true
            }
            wordIndex += 1
        }

        // calculate average word lengths
        var averageTermWordLength: Double = 0.0
        if termWordCount > 0
        {
            let totalTermCharacters: Int = termWords.joined().count
            averageTermWordLength = Double(totalTermCharacters) / termWordCount
        }

        var averageDefinitionWordLength: Double = 0.0
        if definitionWordCount > 0
        {
            let totalDefinitionCharacters: Int = definitionWords.joined().count
            averageDefinitionWordLength = Double(totalDefinitionCharacters) / definitionWordCount
        }

        // check for special characters in term or definition
        let specialCharacters: String = "!@#$%^&*()[]{}|;:'\",.<>?/~`"
        var hasSpecialCharacters: Double = 0.0
        var foundSpecialCharacter: Bool = false
        var charIndex: Int = 0
        while !foundSpecialCharacter && charIndex < specialCharacters.count
        {
            let character: Character = specialCharacters[specialCharacters.index(specialCharacters.startIndex, offsetBy: charIndex)]
            if termText.contains(character) || definitionText.contains(character)
            {
                hasSpecialCharacters = 1.0
                foundSpecialCharacter = true
            }
            charIndex += 1
        }

        // count sentences in definition
        let sentenceEnders: [Character] =
        [
            ".",
            "!",
            "?"
        ]
        var sentenceCount: Int = 0
        for character in sentenceEnders
        {
            sentenceCount += definitionText.filter { $0 == character }.count
        }
        if sentenceCount == 0 && definitionLength > 0
        {
            sentenceCount = 1
        }

        // calculate capitalization ratio in term
        var capitalizationRatio: Double = 0.0
        let letters: [Character] = termText.filter { $0.isLetter }
        if !letters.isEmpty
        {
            let uppercaseCount: Int = letters.filter { $0.isUppercase }.count
            capitalizationRatio = Double(uppercaseCount) / Double(letters.count)
        }
        
        return [
            "term_length": termLength,
            "term_word_count": termWordCount,
            "definition_length": definitionLength,
            "definition_word_count": definitionWordCount,
            "term_definition_ratio": termDefinitionRatio,
            "has_question_mark": hasQuestionMark,
            "has_vague_words": hasVagueWords,
            "avg_word_length_term": averageTermWordLength,
            "avg_word_length_definition": averageDefinitionWordLength,
            "has_special_chars": hasSpecialCharacters,
            "definition_sentence_count": Double(sentenceCount),
            "term_capitalization_ratio": capitalizationRatio
        ]
    }
}
