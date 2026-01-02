// humanised

import Foundation
import CoreML

struct QualityScore
{
    let overallScore: Double
    let isDuplicate: Bool
    let isVague: Bool
    let lengthAppropriate: Bool
    let issues: [String]
    let structuralIssue: String?
    let contentIssue: String?
    let primaryIssue: String?
    
    init(
        overallScore: Double,
        isDuplicate: Bool,
        isVague: Bool,
        lengthAppropriate: Bool,
        issues: [String],
        structuralIssue: String? = nil,
        contentIssue: String? = nil,
        primaryIssue: String? = nil
    )
    {
        self.overallScore = overallScore
        self.isDuplicate = isDuplicate
        self.isVague = isVague
        self.lengthAppropriate = lengthAppropriate
        self.issues = issues
        self.structuralIssue = structuralIssue
        self.contentIssue = contentIssue
        self.primaryIssue = primaryIssue
    }
}

class FlashcardQualityAssessor
{
    private var _structuralModel: FlashcardStructuralModel? = nil
    private var _contentModel: FlashcardContentModel? = nil
    
    static let shared = FlashcardQualityAssessor()
    
    private init()
    {
        loadModels()
    }
    
    private func loadModels()
    {
        var _structuralURL = Bundle.main.url(forResource: "FlashcardStructuralModel", withExtension: "mlmodelc")
        
        if _structuralURL == nil
        {
            _structuralURL = Bundle.main.url(forResource: "FlashcardStructuralModel", withExtension: "mlmodel")
        }
        
        if let _url = _structuralURL
        {
            do
            {
                _structuralModel = try FlashcardStructuralModel(contentsOf: _url)
            }
            catch
            {
                print("🔴 [FlashcardQualityAssessor] Failed to load structural model: \(error)")
            }
        }
        
        var _contentURL = Bundle.main.url(forResource: "FlashcardContentModel", withExtension: "mlmodelc")
        
        if _contentURL == nil
        {
            _contentURL = Bundle.main.url(forResource: "FlashcardContentModel", withExtension: "mlmodel")
        }
        
        if let _url = _contentURL
        {
            do
            {
                _contentModel = try FlashcardContentModel(contentsOf: _url)
            }
            catch
            {
                print("🔴 [FlashcardQualityAssessor] Failed to load content model: \(error)")
            }
        }
    }
    
    func detectDuplicates(_ flashcards: [(String, String)]) -> Set<Int>
    {
        var _duplicateIndices = Set<Int>()
        
        for _i in 0..<flashcards.count
        {
            if _duplicateIndices.contains(_i)
            {
                continue
            }
            
            let _current = flashcards[_i]
            
            for _j in (_i + 1)..<flashcards.count
            {
                if _duplicateIndices.contains(_j)
                {
                    continue
                }
                
                let _other = flashcards[_j]
                
                if isDuplicate(_current, _other)
                {
                    _duplicateIndices.insert(_j)
                }
            }
        }
        
        return _duplicateIndices
    }
    
    private func isDuplicate(_ card1: (String, String), _ card2: (String, String)) -> Bool
    {
        let _termSim = similarity(card1.0, card2.0)
        let _defSim = similarity(card1.1, card2.1)
        
        if _termSim > 0.85 && _defSim > 0.85
        {
            return true
        }
        
        return false
    }
    
    private func similarity(_ str1: String, _ str2: String) -> Double
    {
        let _s1 = str1.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let _s2 = str2.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        
        if _s1 == _s2
        {
            return 1.0
        }
        
        let _editDistance = levenshteinDistance(_s1, _s2)
        let _maxLength = max(_s1.count, _s2.count)
        
        if _maxLength == 0
        {
            return 1.0
        }
        
        return 1.0 - (Double(_editDistance) / Double(_maxLength))
    }
    
    private func levenshteinDistance(_ s1: String, _ s2: String) -> Int
    {
        let _chars1 = Array(s1)
        let _chars2 = Array(s2)
        let _len1 = _chars1.count
        let _len2 = _chars2.count
        
        var _matrix = Array(
            repeating: Array(repeating: 0, count: _len2 + 1),
            count: _len1 + 1
        )
        
        for _i in 0..._len1
        {
            _matrix[_i][0] = _i
        }
        
        for _j in 0..._len2
        {
            _matrix[0][_j] = _j
        }
        
        for _i in 1..._len1
        {
            for _j in 1..._len2
            {
                let _cost = _chars1[_i - 1] == _chars2[_j - 1] ? 0 : 1
                _matrix[_i][_j] = min(
                    _matrix[_i - 1][_j] + 1,
                    _matrix[_i][_j - 1] + 1,
                    _matrix[_i - 1][_j - 1] + _cost
                )
            }
        }
        
        return _matrix[_len1][_len2]
    }
    
    func assessQuality(_ flashcard: (term: String, definition: String)) -> QualityScore
    {
        var _issues: [String] = []
        var _overallScore = 1.0
        var _structuralIssue: String? = nil
        var _contentIssue: String? = nil
        var _primaryIssue: String? = nil
        
        let _isDuplicate = false
        let _isVague = checkVagueness(flashcard.term, flashcard.definition)
        let _lengthAppropriate = checkLength(flashcard.term, flashcard.definition)
        
        if _isVague
        {
            _issues.append("definition is vague or unclear")
            _overallScore -= 0.3
        }
        
        if !_lengthAppropriate
        {
            _issues.append("term or definition length is inappropriate")
            _overallScore -= 0.2
        }
        
        if let _model = _structuralModel
        {
            let _structuralResult = assessWithStructuralModel(flashcard, model: _model)
            let _structuralConfidenceThreshold = 0.7
            
            if let _issue = _structuralResult.issue, _issue != "Good", _structuralResult.confidence >= _structuralConfidenceThreshold
            {
                _structuralIssue = _issue
                
                if _issue == "TooLong"
                {
                    if !_issues.contains("definition is too long")
                    {
                        _issues.append("definition is too long")
                    }
                    _overallScore -= 0.3
                }
            }
        }
        
        if let _model = _contentModel
        {
            let _contentResult = assessWithContentModel(flashcard, model: _model)
            let _contentConfidenceThreshold = 0.90
            
            if let _issue = _contentResult.issue, _issue != "Good", _contentResult.confidence >= _contentConfidenceThreshold
            {
                if shouldIgnoreContentIssue(_issue, flashcard: flashcard)
                {
                    return QualityScore(
                        overallScore: _overallScore,
                        isDuplicate: _isDuplicate,
                        isVague: _isVague,
                        lengthAppropriate: _lengthAppropriate,
                        issues: _issues,
                        structuralIssue: _structuralIssue,
                        contentIssue: nil,
                        primaryIssue: _primaryIssue
                    )
                }
                
                _contentIssue = _issue
                
                if _issue == "TermRepetition"
                {
                    _issues.append("term repetition")
                    _overallScore -= 0.3
                }
            }
        }
        
        if let _structural = _structuralIssue, _structural != "Good"
        {
            _primaryIssue = _structural
        }
        else if let _content = _contentIssue, _content != "Good"
        {
            _primaryIssue = _content
        }
        
        _overallScore = max(0.0, min(1.0, _overallScore))
        
        return QualityScore(
            overallScore: _overallScore,
            isDuplicate: _isDuplicate,
            isVague: _isVague,
            lengthAppropriate: _lengthAppropriate,
            issues: _issues,
            structuralIssue: _structuralIssue,
            contentIssue: _contentIssue,
            primaryIssue: _primaryIssue
        )
    }
    
    private func checkVagueness(_ term: String, _ definition: String) -> Bool
    {
        let _defLower = definition.lowercased()
        
        if _defLower.contains(" thing") || _defLower.contains(" stuff") || _defLower.contains(" something")
        {
            return true
        }
        
        if definition.count < 10
        {
            return true
        }
        
        return false
    }
    
    private func checkLength(_ term: String, _ definition: String) -> Bool
    {
        let _termWords = term.components(separatedBy: .whitespaces).count
        let _defWords = definition.components(separatedBy: .whitespaces).count
        
        if _termWords < 1 || _termWords > 10
        {
            return false
        }
        
        if _defWords < 5 || _defWords > 50
        {
            return false
        }
        
        return true
    }
    
    private func assessWithStructuralModel(_ flashcard: (term: String, definition: String), model: FlashcardStructuralModel) -> (issue: String?, confidence: Double)
    {
        let _features = FlashcardFeatureExtractor.extractFeatures(from: flashcard)
        
        let _termLength = Int64(_features["term_length"] ?? 0)
        let _termWordCount = Int64(_features["term_word_count"] ?? 0)
        let _defLength = Int64(_features["definition_length"] ?? 0)
        let _defWordCount = Int64(_features["definition_word_count"] ?? 0)
        let _ratio = _features["term_definition_ratio"] ?? 0
        let _hasQuestionMark = Int64(_features["has_question_mark"] ?? 0)
        let _hasVague = Int64(_features["has_vague_words"] ?? 0)
        let _avgTermWord = _features["avg_word_length_term"] ?? 0
        let _avgDefWord = _features["avg_word_length_definition"] ?? 0
        let _hasSpecial = Int64(_features["has_special_chars"] ?? 0)
        let _sentenceCount = Int64(_features["definition_sentence_count"] ?? 0)
        let _capRatio = _features["term_capitalization_ratio"] ?? 0
        
        let _input = FlashcardStructuralModelInput(
            term_length: _termLength,
            term_word_count: _termWordCount,
            definition_length: _defLength,
            definition_word_count: _defWordCount,
            term_definition_ratio: _ratio,
            has_question_mark: _hasQuestionMark,
            has_vague_words: _hasVague,
            avg_word_length_term: _avgTermWord,
            avg_word_length_definition: _avgDefWord,
            has_special_chars: _hasSpecial,
            definition_sentence_count: _sentenceCount,
            term_capitalization_ratio: _capRatio
        )
        
        do
        {
            let _prediction = try model.prediction(input: _input)
            let _issue = _prediction.quality_issue
            let _confidence = _prediction.quality_issueProbability[_issue] ?? 0.0
            
            return (_issue, _confidence)
        }
        catch
        {
            return (nil, 0.0)
        }
    }
    
    private func assessWithContentModel(_ flashcard: (term: String, definition: String), model: FlashcardContentModel) -> (issue: String?, confidence: Double)
    {
        let _combinedText = "\(flashcard.term) | \(flashcard.definition)"
        let _input = FlashcardContentModelInput(text: _combinedText)
        
        do
        {
            let _prediction = try model.prediction(input: _input)
            let _issue = _prediction.label
            var _confidence = 0.8
            
            if let _mirror = Mirror(reflecting: _prediction).children.first(where: { $0.label == "probabilities" || $0.label == "labelProbability" })
            {
                if let _probs = _mirror.value as? [String: Double], let _prob = _probs[_issue]
                {
                    _confidence = _prob
                }
            }
            
            return (_issue, _confidence)
        }
        catch
        {
            return (nil, 0.0)
        }
    }
    
    private func shouldIgnoreContentIssue(_ issue: String, flashcard: (term: String, definition: String)) -> Bool
    {
        if issue == "TermRepetition"
        {
            let _termWords = Set(flashcard.term.lowercased().components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty })
            let _defWords = flashcard.definition.lowercased().components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
            
            let _stopWords =
            [
                "what",
                "is",
                "how",
                "does",
                "do",
                "define",
                "a",
                "an",
                "the",
                "of",
                "by",
                "for",
                "with",
                "through"
            ]
            let _keyTermWords = _termWords.filter { _word in
                !_stopWords.contains(_word) && _word.count > 2
            }
            
            let _defLower = flashcard.definition.lowercased()
            var _totalTermAppearances = 0
            for _keyWord in _keyTermWords
            {
                let _occurrences = _defLower.components(separatedBy: _keyWord).count - 1
                _totalTermAppearances += max(0, _occurrences)
            }
            
            if _totalTermAppearances >= 2
            {
                return false
            }
            
            let _uniqueDefWords = Set(_defWords).subtracting(_termWords)
            
            if _uniqueDefWords.count >= 5
            {
                return true
            }
            
            let _informativeWords =
            [
                "method",
                "system",
                "structure",
                "function",
                "contains",
                "made",
                "uses",
                "produces",
                "creates",
                "maintains",
                "controls",
                "transmits",
                "converts",
                "divides",
                "bonds",
                "attracts",
                "moves",
                "flows",
                "transforms",
                "generates"
            ]
            
            let _hasProcess = _defLower.contains("process")
            let _isCircularProcess = _totalTermAppearances >= 1 && _defLower.contains("process of") && _defLower.contains(_keyTermWords.first ?? "")
            
            if _hasProcess && _isCircularProcess
            {
                return false
            }
            
            for _word in _informativeWords
            {
                if _defLower.contains(_word)
                {
                    return true
                }
            }
        }
        
        return false
    }
    
    func filterByQuality(
        _ flashcards: [(String, String)],
        minScore: Double = 0.5
    ) -> [(String, String)]
    {
        let _duplicateIndices = detectDuplicates(flashcards)
        
        var _filtered: [(String, String)] = []
        
        for (_index, _flashcard) in flashcards.enumerated()
        {
            if _duplicateIndices.contains(_index)
            {
                continue
            }
            
            let _quality = assessQuality(_flashcard)
            
            if _quality.overallScore >= minScore
            {
                _filtered.append(_flashcard)
            }
        }
        
        return _filtered
    }
}


