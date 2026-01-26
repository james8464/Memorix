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

// evaluates flashcard quality using ml models
class FlashcardQualityAssessor
{
    private var structuralModel: FlashcardStructuralModel? = nil
    private var contentModel: FlashcardContentModel? = nil

    static let shared = FlashcardQualityAssessor()

    private init()
    {
        loadModels()
    }

    // load ml models for quality assessment
    private func loadModels()
    {
        var structuralURL: URL? = Bundle.main.url(forResource: "FlashcardStructuralModel", withExtension: "mlmodelc")

        if structuralURL == nil
        {
            structuralURL = Bundle.main.url(forResource: "FlashcardStructuralModel", withExtension: "mlmodel")
        }

        if let url: URL = structuralURL
        {
            do
            {
                structuralModel = try FlashcardStructuralModel(contentsOf: url)
            }
            catch
            {
                print("[FlashcardQualityAssessor] Failed to load structural model: \(error)")
            }
        }
        
        var contentURL: URL? = Bundle.main.url(forResource: "FlashcardContentModel", withExtension: "mlmodelc")

        if contentURL == nil
        {
            contentURL = Bundle.main.url(forResource: "FlashcardContentModel", withExtension: "mlmodel")
        }

        if let url: URL = contentURL
        {
            do
            {
                contentModel = try FlashcardContentModel(contentsOf: url)
            }
            catch
            {
                print("[FlashcardQualityAssessor] Failed to load content model: \(error)")
            }
        }
    }

    // find duplicate flashcards
    func detectDuplicates(_ flashcards: [(String, String)]) -> Set<Int>
    {
        var duplicateIndices: Set<Int> = Set<Int>()

        for i: Int in 0..<flashcards.count
        {
            if duplicateIndices.contains(i)
            {
                continue
            }

            let current: (String, String) = flashcards[i]

            for j: Int in (i + 1)..<flashcards.count
            {
                if duplicateIndices.contains(j)
                {
                    continue
                }

                let other: (String, String) = flashcards[j]

                if areCardsDuplicate(current, other)
                {
                    duplicateIndices.insert(j)
                }
            }
        }

        return duplicateIndices
    }
    
    private func areCardsDuplicate(_ card1: (String, String), _ card2: (String, String)) -> Bool
    {
        let termSimilarity: Double = similarity(card1.0, card2.0)
        let definitionSimilarity: Double = similarity(card1.1, card2.1)

        if termSimilarity > 0.85 && definitionSimilarity > 0.85
        {
            return true
        }

        return false
    }

    // calculate similarity between strings
    private func similarity(_ str1: String, _ str2: String) -> Double
    {
        let string1: String = str1.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let string2: String = str2.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        if string1 == string2
        {
            return 1.0
        }

        let editDistance: Int = levenshteinDistance(string1, string2)
        let maxLength: Int = max(string1.count, string2.count)

        if maxLength == 0
        {
            return 1.0
        }

        return 1.0 - (Double(editDistance) / Double(maxLength))
    }

    // calculate edit distance between strings
    private func levenshteinDistance(_ s1: String, _ s2: String) -> Int
    {
        let characters1: [Character] = Array(s1)
        let characters2: [Character] = Array(s2)
        let length1: Int = characters1.count
        let length2: Int = characters2.count

        var matrix: [[Int]] = Array(
            repeating: Array(repeating: 0, count: length2 + 1),
            count: length1 + 1
        )

        for i: Int in 0...length1
        {
            matrix[i][0] = i
        }

        for j: Int in 0...length2
        {
            matrix[0][j] = j
        }

        for i: Int in 1...length1
        {
            for j: Int in 1...length2
            {
                let cost: Int = characters1[i - 1] == characters2[j - 1] ? 0 : 1
                matrix[i][j] = min(
                    matrix[i - 1][j] + 1,
                    matrix[i][j - 1] + 1,
                    matrix[i - 1][j - 1] + cost
                )
            }
        }

        return matrix[length1][length2]
    }

    // assess a single flashcard and return a quality score
    public func assessQuality(_ flashcard: (String, String)) -> QualityScore
    {
        var issues: [String] = []
        var overallScore: Double = 1.0
        var structuralIssue: String? = nil
        var contentIssue: String? = nil
        var primaryIssue: String? = nil

        let isDuplicate: Bool = false
        let isVague: Bool = checkVagueness(flashcard.0, flashcard.1)
        let lengthAppropriate: Bool = checkLength(flashcard.0, flashcard.1)

        if isVague
        {
            issues.append("definition is vague or unclear")
            overallScore -= 0.3
        }

        if !lengthAppropriate
        {
            issues.append("term or definition length is inappropriate")
            overallScore -= 0.2
        }

        if let model: FlashcardStructuralModel = structuralModel
        {
            let structuralResult: (issue: String?, confidence: Double) = assessWithStructuralModel(
                (term: flashcard.0, definition: flashcard.1),
                model: model
            )
            let structuralConfidenceThreshold: Double = 0.7

            if let issue: String = structuralResult.issue,
               issue != "Good",
               structuralResult.confidence >= structuralConfidenceThreshold
            {
                structuralIssue = issue

                if issue == "TooLong"
                {
                    if !issues.contains("definition is too long")
                    {
                        issues.append("definition is too long")
                    }
                    overallScore -= 0.3
                }
            }
        }

        if let model: FlashcardContentModel = contentModel
        {
            let contentResult: (issue: String?, confidence: Double) = assessWithContentModel(
                (term: flashcard.0, definition: flashcard.1),
                model: model
            )
            let contentConfidenceThreshold: Double = 0.90

            if let issue: String = contentResult.issue,
               issue != "Good",
               contentResult.confidence >= contentConfidenceThreshold
            {
                contentIssue = issue

                if issue == "TermRepetition"
                {
                    issues.append("term repetition")
                    overallScore -= 0.3
                }
            }
        }

        if let structural: String = structuralIssue, structural != "Good"
        {
            primaryIssue = structural
        }
        else if let content: String = contentIssue, content != "Good"
        {
            primaryIssue = content
        }

        overallScore = max(0.0, min(1.0, overallScore))

        return QualityScore(
            overallScore: overallScore,
            isDuplicate: isDuplicate,
            isVague: isVague,
            lengthAppropriate: lengthAppropriate,
            issues: issues,
            structuralIssue: structuralIssue,
            contentIssue: contentIssue,
            primaryIssue: primaryIssue
        )
    }

    // check if definition contains vague words
    private func checkVagueness(_ term: String, _ definition: String) -> Bool
    {
        let definitionLower: String = definition.lowercased()

        if definitionLower.contains(" thing") || definitionLower.contains(" stuff") || definitionLower.contains(" something")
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
        let termWords: Int = term.components(separatedBy: .whitespaces).count
        let definitionWords: Int = definition.components(separatedBy: .whitespaces).count

        if termWords < 1 || termWords > 10
        {
            return false
        }

        if definitionWords < 5 || definitionWords > 50
        {
            return false
        }

        return true
    }

    // assess flashcard with structural ml model
    private func assessWithStructuralModel(_ flashcard: (term: String, definition: String), model: FlashcardStructuralModel) -> (issue: String?, confidence: Double)
    {
        let features: [String: Double] = FlashcardFeatureExtractor.extractFeatures(from: flashcard)

        let termLength: Int64 = Int64(features["term_length"] ?? 0)
        let termWordCount: Int64 = Int64(features["term_word_count"] ?? 0)
        let definitionLength: Int64 = Int64(features["definition_length"] ?? 0)
        let definitionWordCount: Int64 = Int64(features["definition_word_count"] ?? 0)
        let ratio: Double = features["term_definition_ratio"] ?? 0
        let hasQuestionMark: Int64 = Int64(features["has_question_mark"] ?? 0)
        let hasVague: Int64 = Int64(features["has_vague_words"] ?? 0)
        let averageTermWord: Double = features["avg_word_length_term"] ?? 0
        let averageDefinitionWord: Double = features["avg_word_length_definition"] ?? 0
        let hasSpecial: Int64 = Int64(features["has_special_chars"] ?? 0)
        let sentenceCount: Int64 = Int64(features["definition_sentence_count"] ?? 0)
        let capitalizationRatio: Double = features["term_capitalization_ratio"] ?? 0

        let input: FlashcardStructuralModelInput = FlashcardStructuralModelInput(
            term_length: termLength,
            term_word_count: termWordCount,
            definition_length: definitionLength,
            definition_word_count: definitionWordCount,
            term_definition_ratio: ratio,
            has_question_mark: hasQuestionMark,
            has_vague_words: hasVague,
            avg_word_length_term: averageTermWord,
            avg_word_length_definition: averageDefinitionWord,
            has_special_chars: hasSpecial,
            definition_sentence_count: sentenceCount,
            term_capitalization_ratio: capitalizationRatio
        )

        do
        {
            let prediction: FlashcardStructuralModelOutput = try model.prediction(input: input)
            let issue: String = prediction.quality_issue
            let confidence: Double = prediction.quality_issueProbability[issue] ?? 0.0

            return (issue, confidence)
        }
        catch
        {
            return (nil, 0.0)
        }
    }

    // assess flashcard with content ml model
    private func assessWithContentModel(_ flashcard: (term: String, definition: String), model: FlashcardContentModel) -> (issue: String?, confidence: Double)
    {
        let combinedText: String = "\(flashcard.term) | \(flashcard.definition)"
        let input: FlashcardContentModelInput = FlashcardContentModelInput(text: combinedText)

        do
        {
            let prediction: FlashcardContentModelOutput = try model.prediction(input: input)
            let issue: String = prediction.label
            var confidence: Double = 0.8

            if let mirror: Mirror.Child = Mirror(reflecting: prediction).children.first(where: { $0.label == "probabilities" || $0.label == "labelProbability" })
            {
                if let probabilities: [String: Double] = mirror.value as? [String: Double], let probability: Double = probabilities[issue]
                {
                    confidence = probability
                }
            }

            return (issue, confidence)
        }
        catch
        {
            return (nil, 0.0)
        }
    }

    // filter flashcards by quality score
    func filterByQuality(
        _ flashcards: [(String, String)],
        minScore: Double = 0.5
    ) -> [(String, String)]
    {
        let duplicateIndices: Set<Int> = detectDuplicates(flashcards)

        var filtered: [(String, String)] = []

        for (index, flashcard) in flashcards.enumerated()
        {
            if duplicateIndices.contains(index)
            {
                continue
            }

            let quality: QualityScore = assessQuality(flashcard)

            if quality.overallScore >= minScore
            {
                filtered.append(flashcard)
            }
        }

        return filtered
    }
}
