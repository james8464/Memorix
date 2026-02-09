import Foundation

class FlashcardFeatureExtractor
{
    // extracts features
    static func extractFeatures(from flashcard: (term: String, definition: String)) -> [String: Double]
    {
        let _termText: String = flashcard.term
        let _definitionText: String = flashcard.definition

        // calculate basic text measurements
        let _termLength: Double = Double(_termText.count)
        let _termWords: [String] = _termText.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let _termWordCount: Double = Double(_termWords.count)

        let _definitionLength: Double = Double(_definitionText.count)
        let _definitionWords: [String] = _definitionText.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let _definitionWordCount: Double = Double(_definitionWords.count)

        // calculate ratio of term to definition length
        var _termDefinitionRatio: Double = 0.0
        if _definitionLength > 0
        {
            _termDefinitionRatio = _termLength / _definitionLength
        }
        else
        {
            _termDefinitionRatio = 999.0
        }

        // check if term is a question
        let _hasQuestionMark: Double = _termText.contains("?") ? 1.0 : 0.0

        // check for vague words in definition
        let _vagueWords: [String] = ["thing", "stuff", "something", "various", "many", "some"]
        let _definitionLowercase: String = _definitionText.lowercased()
        var _hasVagueWords: Double = 0.0
        var _foundVagueWord: Bool = false
        var _wordIndex: Int = 0
        while !_foundVagueWord && _wordIndex < _vagueWords.count
        {
            if _definitionLowercase.contains(_vagueWords[_wordIndex])
            {
                _hasVagueWords = 1.0
                _foundVagueWord = true
            }
            _wordIndex += 1
        }

        // calculate average word lengths
        var _averageTermWordLength: Double = 0.0
        if _termWordCount > 0
        {
            let _totalTermCharacters: Int = _termWords.joined().count
            _averageTermWordLength = Double(_totalTermCharacters) / _termWordCount
        }

        var _averageDefinitionWordLength: Double = 0.0
        if _definitionWordCount > 0
        {
            let _totalDefinitionCharacters: Int = _definitionWords.joined().count
            _averageDefinitionWordLength = Double(_totalDefinitionCharacters) / _definitionWordCount
        }

        // check for special characters in term or definition
        let _specialCharacters: String = "!@#$%^&*()[]{}|;:'\",.<>?/~`"
        var _hasSpecialCharacters: Double = 0.0
        var _foundSpecialCharacter: Bool = false
        var _charIndex: Int = 0
        while !_foundSpecialCharacter && _charIndex < _specialCharacters.count
        {
            let _character: Character = _specialCharacters[_specialCharacters.index(_specialCharacters.startIndex, offsetBy: _charIndex)]
            if _termText.contains(_character) || _definitionText.contains(_character)
            {
                _hasSpecialCharacters = 1.0
                _foundSpecialCharacter = true
            }
            _charIndex += 1
        }

        // count sentences in definition
        let _sentenceEnders: [Character] = [".", "!", "?"]
        var _sentenceCount: Int = 0
        for _character in _sentenceEnders
        {
            _sentenceCount += _definitionText.filter { $0 == _character }.count
        }
        if _sentenceCount == 0 && _definitionLength > 0
        {
            _sentenceCount = 1
        }

        // calculate capitalization ratio in term
        var _capitalizationRatio: Double = 0.0
        let _letters: [Character] = _termText.filter { $0.isLetter }
        if !_letters.isEmpty
        {
            let _uppercaseCount: Int = _letters.filter { $0.isUppercase }.count
            _capitalizationRatio = Double(_uppercaseCount) / Double(_letters.count)
        }

        var _features: [String: Double] = [:]
        _features["term_length"] = Double(_termLength)
        _features["term_word_count"] = Double(_termWordCount)
        _features["definition_length"] = Double(_definitionLength)
        _features["definition_word_count"] = Double(_definitionWordCount)
        _features["term_definition_ratio"] = _termDefinitionRatio
        _features["has_question_mark"] = _hasQuestionMark
        _features["has_vague_words"] = _hasVagueWords
        _features["avg_word_length_term"] = _averageTermWordLength
        _features["avg_word_length_definition"] = _averageDefinitionWordLength
        _features["has_special_chars"] = _hasSpecialCharacters
        _features["definition_sentence_count"] = Double(_sentenceCount)
        _features["term_capitalization_ratio"] = _capitalizationRatio
        return _features
    }
}
