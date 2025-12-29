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
        // load structural model (tabular)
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
                print("✅ [FlashcardQualityAssessor] Structural model loaded successfully")
            }
            catch
            {
                print("🔴 [FlashcardQualityAssessor] Failed to load structural model: \(error)")
            }
        }
        else
        {
            print("⚠️ [FlashcardQualityAssessor] Structural model file not found")
        }
        
        // load content model (text classification)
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
                print("✅ [FlashcardQualityAssessor] Content model loaded successfully")
            }
            catch
            {
                print("🔴 [FlashcardQualityAssessor] Failed to load content model: \(error)")
            }
        }
        else
        {
            print("⚠️ [FlashcardQualityAssessor] Content model file not found")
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
        
        // use structural model (tabular) for length issues
        if let _model = _structuralModel
        {
            let _structuralResult = assessWithStructuralModel(flashcard, model: _model)
            
            // only flag if confidence is high enough (reduce false positives)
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
        
        // use content model (text classification) for pattern-based issues
        if let _model = _contentModel
        {
            let _contentResult = assessWithContentModel(flashcard, model: _model)
            
            // only flag if confidence is high enough (reduce false positives)
            // increased threshold to require very high confidence before flagging TermRepetition
            let _contentConfidenceThreshold = 0.90
            
            if let _issue = _contentResult.issue, _issue != "Good", _contentResult.confidence >= _contentConfidenceThreshold
            {
                // additional post-processing to catch obvious false positives
                if shouldIgnoreContentIssue(_issue, flashcard: flashcard)
                {
                    // ignore this prediction - likely false positive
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
        
        // primary issue: structural takes priority, then content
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
        // only flag truly vague words that indicate lack of specificity
        // "various" in context like "various functions" is actually informative
        let _defLower = definition.lowercased()
        
        // check for vague words, but be more specific
        // "various" alone isn't vague if it's describing specific things
        if _defLower.contains(" thing") || _defLower.contains(" stuff") || _defLower.contains(" something")
        {
            return true
        }
        
        // very short definitions might be vague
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
        
        let _input = FlashcardStructuralModelInput(
            term_length: Int64(_features["term_length"] ?? 0),
            term_word_count: Int64(_features["term_word_count"] ?? 0),
            definition_length: Int64(_features["definition_length"] ?? 0),
            definition_word_count: Int64(_features["definition_word_count"] ?? 0),
            term_definition_ratio: _features["term_definition_ratio"] ?? 0,
            has_question_mark: Int64(_features["has_question_mark"] ?? 0),
            has_vague_words: Int64(_features["has_vague_words"] ?? 0),
            avg_word_length_term: _features["avg_word_length_term"] ?? 0,
            avg_word_length_definition: _features["avg_word_length_definition"] ?? 0,
            has_special_chars: Int64(_features["has_special_chars"] ?? 0),
            definition_sentence_count: Int64(_features["definition_sentence_count"] ?? 0),
            term_capitalization_ratio: _features["term_capitalization_ratio"] ?? 0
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
            print("🔴 [FlashcardQualityAssessor] Structural model prediction failed: \(error)")
            return (nil, 0.0)
        }
    }
    
    private func assessWithContentModel(_ flashcard: (term: String, definition: String), model: FlashcardContentModel) -> (issue: String?, confidence: Double)
    {
        // combine term and definition with separator (as per training data format)
        let _combinedText = "\(flashcard.term) | \(flashcard.definition)"
        
        let _input = FlashcardContentModelInput(text: _combinedText)
        
        do
        {
            let _prediction = try model.prediction(input: _input)
            let _issue = _prediction.label
            
            // try to get confidence from prediction probabilities
            // BERT models may have different output structures
            var _confidence = 0.8 // default confidence
            
            // try to access probabilities if available (varies by model type)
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
            print("🔴 [FlashcardQualityAssessor] Content model prediction failed: \(error)")
            return (nil, 0.0)
        }
    }
    
    private func shouldIgnoreContentIssue(_ issue: String, flashcard: (term: String, definition: String)) -> Bool
    {
        // post-processing rules to catch obvious false positives
        
        if issue == "TermRepetition"
        {
            let _termWords = Set(flashcard.term.lowercased().components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty })
            let _defWords = flashcard.definition.lowercased().components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
            
            // extract key term word (usually the main noun/concept)
            let _keyTermWords = _termWords.filter { _word in
                // filter out common question words and stop words
                let _stopWords = ["what", "is", "how", "does", "do", "define", "a", "an", "the", "of", "by", "for", "with", "through"]
                return !_stopWords.contains(_word) && _word.count > 2
            }
            
            // check if definition is circular (term appears multiple times with no new info)
            let _defLower = flashcard.definition.lowercased()
            
            // count how many times key term words appear in definition
            var _totalTermAppearances = 0
            for _keyWord in _keyTermWords
            {
                // count occurrences of this word in definition
                let _occurrences = _defLower.components(separatedBy: _keyWord).count - 1
                _totalTermAppearances += max(0, _occurrences)
            }
            
            // if key term words appear 2+ times total in definition, it's likely circular/repetitive
            // don't ignore these - they should be flagged
            if _totalTermAppearances >= 2
            {
                return false // don't ignore - likely real issue
            }
            
            // if definition has many unique words beyond the term, it's likely informative
            let _uniqueDefWords = Set(_defWords).subtracting(_termWords)
            
            // if definition has 5+ unique words not in term, it's probably informative
            if _uniqueDefWords.count >= 5
            {
                return true // ignore - likely false positive
            }
            
            // check if definition provides meaningful information
            // but exclude "process" if it's part of a circular pattern like "X is the process of X"
            let _informativeWords = ["method", "system", "structure", "function", "contains", "made", "uses", "produces", "creates", "maintains", "controls", "transmits", "converts", "divides", "bonds", "attracts", "moves", "flows", "converts", "transforms", "generates"]
            
            // check for "process" but only if it's not part of circular pattern
            let _hasProcess = _defLower.contains("process")
            let _isCircularProcess = _totalTermAppearances >= 1 && _defLower.contains("process of") && _defLower.contains(_keyTermWords.first ?? "")
            
            if _hasProcess && _isCircularProcess
            {
                return false // don't ignore - "process of X" where X is the term is circular
            }
            
            for _word in _informativeWords
            {
                if _defLower.contains(_word)
                {
                    // definition contains informative words, likely not just repetition
                    return true // ignore - likely false positive
                }
            }
        }
        
        return false // don't ignore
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


