import Foundation

class FlashcardFeatureExtractor //OBJECTIVE FC-3.1
{
    // extracts features
    static func extractFeatures(from flashcard: (term: String, definition: String)) -> [String: Double]
    {
        let _termText: String = flashcard.term
        let _definitionText: String = flashcard.definition

        // calculate basic text measurements
        let _termLength: Double = Double(_termText.count)
        let _termParts: [String] = _termText.components(separatedBy: .whitespaces)
        var _termWords: [String] = []
        for _part in _termParts
        {
            if !_part.isEmpty
            {
                _termWords.append(_part)
            }
        }
        let _termWordCount: Double = Double(_termWords.count)

        let _definitionLength: Double = Double(_definitionText.count)
        let _definitionParts: [String] = _definitionText.components(separatedBy: .whitespaces)
        var _definitionWords: [String] = []
        for _part in _definitionParts
        {
            if !_part.isEmpty
            {
                _definitionWords.append(_part)
            }
        }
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
        var _hasQuestionMark: Double = 0.0
        if _termText.contains("?")
        {
            _hasQuestionMark = 1.0
        }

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
            for _definitionCharacter in _definitionText
            {
                if _definitionCharacter == _character
                {
                    _sentenceCount += 1
                }
            }
        }
        if _sentenceCount == 0 && _definitionLength > 0
        {
            _sentenceCount = 1
        }

        // calculate capitalisation ratio in term
        var _capitalisationRatio: Double = 0.0
        var _letters: [Character] = []
        for _character in _termText
        {
            if _character.isLetter
            {
                _letters.append(_character)
            }
        }
        if !_letters.isEmpty
        {
            var _uppercaseCount: Int = 0
            for _character in _letters
            {
                if _character.isUppercase
                {
                    _uppercaseCount += 1
                }
            }
            _capitalisationRatio = Double(_uppercaseCount) / Double(_letters.count)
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
        _features["term_capitalization_ratio"] = _capitalisationRatio
        return _features
    }
}
