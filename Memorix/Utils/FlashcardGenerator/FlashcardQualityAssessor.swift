import Foundation
import CoreML

// holds quality assessment results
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

    // constructor
    init(overallScore: Double, isDuplicate: Bool, isVague: Bool, lengthAppropriate: Bool, issues: [String], structuralIssue: String? = nil, contentIssue: String? = nil, primaryIssue: String? = nil)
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


// evaluates flashcard quality using ml models
class FlashcardQualityAssessor
{
    private var structuralModel: FlashcardStructuralModel? = nil
    private var contentModel: FlashcardContentModel? = nil

    static let shared = FlashcardQualityAssessor()


    // constructor
    private init()
    {
        loadModels()
    }

    // load ml models for quality assessment
    private func loadModels()
    {
        var _structuralURL: URL? = Bundle.main.url(forResource: "FlashcardStructuralModel", withExtension: "mlmodelc")

        if _structuralURL == nil
        {
            _structuralURL = Bundle.main.url(forResource: "FlashcardStructuralModel", withExtension: "mlmodel")
        }

        if let _url: URL = _structuralURL
        {
            do {
                structuralModel = try FlashcardStructuralModel(contentsOf: _url)
            }
            catch {
                print("[FlashcardQualityAssessor] Failed to load structural model: \(error)")
            }
        }

        var _contentURL: URL? = Bundle.main.url(forResource: "FlashcardContentModel", withExtension: "mlmodelc")

        if _contentURL == nil
        {
            _contentURL = Bundle.main.url(forResource: "FlashcardContentModel", withExtension: "mlmodel")
        }

        if let _url: URL = _contentURL
        {
            do {
                contentModel = try FlashcardContentModel(contentsOf: _url)
            }
            catch {
                print("[FlashcardQualityAssessor] Failed to load content model: \(error)")
            }
        }
    }

    // find duplicate flashcards
    func detectDuplicates(_ flashcards: [(String, String)]) -> Set<Int>
    {
        var _duplicateIndices: Set<Int> = Set<Int>()

        for i: Int in 0..<flashcards.count
        {
            if _duplicateIndices.contains(i)
            {
                continue
            }

            let _current: (String, String) = flashcards[i]

            for j: Int in (i + 1)..<flashcards.count
            {
                if _duplicateIndices.contains(j)
                {
                    continue
                }

                let _other: (String, String) = flashcards[j]

                if areCardsDuplicate(_current, _other)
                {
                    _duplicateIndices.insert(j)
                }
            }
        }

        return _duplicateIndices
    }

    // processes are cards duplicate
    private func areCardsDuplicate(_ card1: (String, String), _ card2: (String, String)) -> Bool
    {
        let _termSimilarity: Double = similarity(card1.0, card2.0)
        let _definitionSimilarity: Double = similarity(card1.1, card2.1)

        if _termSimilarity > 0.85 && _definitionSimilarity > 0.85
        {
            return true
        }

        return false
    }


    // calculate similarity between strings
    private func similarity(_ str1: String, _ str2: String) -> Double
    {
        let _string1: String = str1.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let _string2: String = str2.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        if _string1 == _string2
        {
            return 1.0
        }

        let _editDistance: Int = levenshteinDistance(_string1, _string2)
        let _maxLength: Int = max(_string1.count, _string2.count)

        if _maxLength == 0
        {
            return 1.0
        }

        return 1.0 - (Double(_editDistance) / Double(_maxLength))
    }

    // calculate edit distance between strings
    private func levenshteinDistance(_ s1: String, _ s2: String) -> Int
    {
        let _characters1: [Character] = Array(s1)
        let _characters2: [Character] = Array(s2)
        let _length1: Int = _characters1.count
        let _length2: Int = _characters2.count

        var _matrix: [[Int]] = Array(repeating: Array(repeating: 0, count: _length2 + 1), count: _length1 + 1)

        for i: Int in 0..._length1
        {
            _matrix[i][0] = i
        }

        for j: Int in 0..._length2
        {
            _matrix[0][j] = j
        }

        for i: Int in 1..._length1
        {
            for j: Int in 1..._length2
            {
                let _cost: Int
                if _characters1[i - 1] == _characters2[j - 1]
                {
                    _cost = 0
                }
                else
                {
                    _cost = 1
                }
                _matrix[i][j] = min(_matrix[i - 1][j] + 1, _matrix[i][j - 1] + 1, _matrix[i - 1][j - 1] + _cost)
            }
        }

        return _matrix[_length1][_length2]
    }

    // assess a single flashcard and return a quality score
    public func assessQuality(_ flashcard: (String, String)) -> QualityScore //OBJECTIVE FC-3.6
    {
        var _issues: [String] = []
        var _overallScore: Double = 1.0
        var _structuralIssue: String? = nil
        var _contentIssue: String? = nil
        var _primaryIssue: String? = nil

        let _isDuplicate: Bool = false
        let _isVague: Bool = checkVagueness(flashcard.0, flashcard.1)
        let _lengthAppropriate: Bool = checkLength(flashcard.0, flashcard.1)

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

        if let _model: FlashcardStructuralModel = structuralModel
        {
            let _structuralResult: (issue: String?, confidence: Double) = assessWithStructuralModel((term: flashcard.0, definition: flashcard.1), model: _model)
            let _structuralConfidenceThreshold: Double = 0.7

            if let _issue: String = _structuralResult.issue,
               _issue != "Good",
               _structuralResult.confidence >= _structuralConfidenceThreshold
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

        if let _model: FlashcardContentModel = contentModel
        {
            let _contentResult: (issue: String?, confidence: Double) = assessWithContentModel((term: flashcard.0, definition: flashcard.1), model: _model)
            let _contentConfidenceThreshold: Double = 0.90

            if let _issue: String = _contentResult.issue,
               _issue != "Good",
               _contentResult.confidence >= _contentConfidenceThreshold
            {
                _contentIssue = _issue

                if _issue == "TermRepetition"
                {
                    _issues.append("term repetition")
                    _overallScore -= 0.3
                }
            }
        }

        if let _structural: String = _structuralIssue, _structural != "Good"
        {
            _primaryIssue = _structural
        }
        else if let _content: String = _contentIssue, _content != "Good"
        {
            _primaryIssue = _content
        }

        _overallScore = max(0.0, min(1.0, _overallScore))

        return QualityScore(overallScore: _overallScore, isDuplicate: _isDuplicate, isVague: _isVague, lengthAppropriate: _lengthAppropriate, issues: _issues, structuralIssue: _structuralIssue, contentIssue: _contentIssue, primaryIssue: _primaryIssue)
    }

    // check if definition contains vague words
    private func checkVagueness(_ term: String, _ definition: String) -> Bool
    {
        let _definitionLower: String = definition.lowercased()

        if _definitionLower.contains(" thing") || _definitionLower.contains(" stuff") || _definitionLower.contains(" something")
        {
            return true
        }

        if definition.count < 10
        {
            return true
        }

        return false
    }

    // check if lengths meet requirements
    private func checkLength(_ term: String, _ definition: String) -> Bool
    {
        let _termWords: Int = term.components(separatedBy: .whitespaces).count
        let _definitionWords: Int = definition.components(separatedBy: .whitespaces).count

        if _termWords < 1 || _termWords > 10
        {
            return false
        }

        if _definitionWords < 5 || _definitionWords > 50
        {
            return false
        }

        return true
    }

    // assess flashcard with structural ml model
    private func assessWithStructuralModel(_ flashcard: (term: String, definition: String), model: FlashcardStructuralModel) -> (issue: String?, confidence: Double)
    {
        let _features: [String: Double] = FlashcardFeatureExtractor.extractFeatures(from: flashcard)

        func featureValue(_ key: String) -> Double
        {
            if let _value = _features[key]
            {
                return _value
            }
            return 0.0
        }

        let _termLength: Int64 = Int64(featureValue("term_length"))
        let _termWordCount: Int64 = Int64(featureValue("term_word_count"))
        let _definitionLength: Int64 = Int64(featureValue("definition_length"))
        let _definitionWordCount: Int64 = Int64(featureValue("definition_word_count"))
        let _ratio: Double = featureValue("term_definition_ratio")
        let _hasQuestionMark: Int64 = Int64(featureValue("has_question_mark"))
        let _hasVague: Int64 = Int64(featureValue("has_vague_words"))
        let _averageTermWord: Double = featureValue("avg_word_length_term")
        let _averageDefinitionWord: Double = featureValue("avg_word_length_definition")
        let _hasSpecial: Int64 = Int64(featureValue("has_special_chars"))
        let _sentenceCount: Int64 = Int64(featureValue("definition_sentence_count"))
        let _capitalisationRatio: Double = featureValue("term_capitalization_ratio")

        let _input: FlashcardStructuralModelInput = FlashcardStructuralModelInput(term_length: _termLength, term_word_count: _termWordCount, definition_length: _definitionLength, definition_word_count: _definitionWordCount, term_definition_ratio: _ratio, has_question_mark: _hasQuestionMark, has_vague_words: _hasVague,
            avg_word_length_term: _averageTermWord, avg_word_length_definition: _averageDefinitionWord, has_special_chars: _hasSpecial, definition_sentence_count: _sentenceCount, term_capitalization_ratio: _capitalisationRatio)

        do
        {
            let _prediction: FlashcardStructuralModelOutput = try model.prediction(input: _input)
            let _issue: String = _prediction.quality_issue
            let _confidence: Double
            if let _value = _prediction.quality_issueProbability[_issue]
            {
                _confidence = _value
            }
            else
            {
                _confidence = 0.0
            }

            return (_issue, _confidence)
        }
        catch
        {
            return (nil, 0.0)
        }
    }


    // assess flashcard with content ml model
    private func assessWithContentModel(_ flashcard: (term: String, definition: String), model: FlashcardContentModel) -> (issue: String?, confidence: Double)
    {
        let _combinedText: String = "\(flashcard.term) | \(flashcard.definition)"
        let _input: FlashcardContentModelInput = FlashcardContentModelInput(text: _combinedText)

        do
        {
            let _prediction: FlashcardContentModelOutput = try model.prediction(input: _input)
            let _issue: String = _prediction.label
            var _confidence: Double = 0.8

            let _predictionMirror = Mirror(reflecting: _prediction)
            let _probabilityChild = _predictionMirror.children.first(where: { $0.label == "probabilities" || $0.label == "labelProbability" })
            if let _mirror: Mirror.Child = _probabilityChild
            {
                if let _probabilities: [String: Double] = _mirror.value as? [String: Double], let probability: Double = _probabilities[_issue]
                {
                    _confidence = probability
                }
            }

            return (_issue, _confidence)
        }
        catch
        {
            return (nil, 0.0)
        }
    }

    // filter flashcards by quality score
    func filterByQuality(_ flashcards: [(String, String)], minScore: Double = 0.5) -> [(String, String)]
    {
        let _duplicateIndices: Set<Int> = detectDuplicates(flashcards)

        var _filtered: [(String, String)] = []

        for (index, flashcard) in flashcards.enumerated()
        {
            if _duplicateIndices.contains(index)
            {
                continue
            }


            let _quality: QualityScore = assessQuality(flashcard)

            if _quality.overallScore >= minScore
            {
                _filtered.append(flashcard)
            }
        }

        return _filtered
    }
}
