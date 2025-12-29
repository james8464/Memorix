// humanised

import Foundation

class FlashcardFeatureExtractor
{
    static func extractFeatures(from flashcard: (term: String, definition: String)) -> [String: Double]
    {
        let _term = flashcard.term
        let _definition = flashcard.definition
        
        let _termLength = Double(_term.count)
        let _termWords = _term.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let _termWordCount = Double(_termWords.count)
        
        let _defLength = Double(_definition.count)
        let _defWords = _definition.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let _defWordCount = Double(_defWords.count)
        
        // calculate ratio
        var _ratio = 0.0
        if _defLength > 0
        {
            _ratio = _termLength / _defLength
        }
        else
        {
            _ratio = 999.0
        }
        
        // check for question mark
        let _hasQuestionMark = _term.contains("?") ? 1.0 : 0.0
        
        // check for vague words
        let _vagueWords =
        [
            "thing",
            "stuff",
            "something",
            "various",
            "many",
            "some"
        ]
        let _defLower = _definition.lowercased()
        var _hasVague = 0.0
        for _word in _vagueWords
        {
            if _defLower.contains(_word)
            {
                _hasVague = 1.0
                break
            }
        }
        
        // average word lengths
        var _avgTermWord = 0.0
        if _termWordCount > 0
        {
            let _totalChars = _termWords.joined().count
            _avgTermWord = Double(_totalChars) / _termWordCount
        }
        
        var _avgDefWord = 0.0
        if _defWordCount > 0
        {
            let _totalChars = _defWords.joined().count
            _avgDefWord = Double(_totalChars) / _defWordCount
        }
        
        // check for special characters
        let _specialChars = "!@#$%^&*()[]{}|;:'\",.<>?/~`"
        var _hasSpecial = 0.0
        for _char in _specialChars
        {
            if _term.contains(_char) || _definition.contains(_char)
            {
                _hasSpecial = 1.0
                break
            }
        }
        
        // count sentences in definition
        let _sentenceEnders: [Character] = [".", "!", "?"]
        var _sentenceCount = 0
        for _char in _sentenceEnders
        {
            _sentenceCount += _definition.filter { $0 == _char }.count
        }
        if _sentenceCount == 0 && _defLength > 0
        {
            _sentenceCount = 1
        }
        
        // capitalization ratio
        var _capRatio = 0.0
        let _letters = _term.filter { $0.isLetter }
        if !_letters.isEmpty
        {
            let _uppercase = _letters.filter { $0.isUppercase }.count
            _capRatio = Double(_uppercase) / Double(_letters.count)
        }
        
        return [
            "term_length": _termLength,
            "term_word_count": _termWordCount,
            "definition_length": _defLength,
            "definition_word_count": _defWordCount,
            "term_definition_ratio": _ratio,
            "has_question_mark": _hasQuestionMark,
            "has_vague_words": _hasVague,
            "avg_word_length_term": _avgTermWord,
            "avg_word_length_definition": _avgDefWord,
            "has_special_chars": _hasSpecial,
            "definition_sentence_count": Double(_sentenceCount),
            "term_capitalization_ratio": _capRatio
        ]
    }
}

