import Foundation

// stores a final evaluation result
public struct EvaluationResult
{
    // lists possible decision labels
    public enum Decision: String
    {
        case correct = "correct"
        case almost = "almost"
        case incorrect = "incorrect"
    }


    // stores the decision label
    public let decision: Decision


    // stores the numeric score
    public let score: Double

    // stores the reason list
    public let reasons: [String]

    // constructor
    public init(decision: Decision, score: Double, reasons: [String])
    {
        self.decision = decision
        self.score = score
        self.reasons = reasons
    }
}

// stores configuration values for evaluation
public struct EvaluationConfig
{
    // stores edit similarity weight
    public var editWeight: Double

    // stores token similarity weight
    public var tokenWeight: Double

    // stores character similarity weight
    public var charWeight: Double

    // stores coverage weight
    public var coverageWeight: Double

    // stores the correct threshold
    public var correctThreshold: Double

    // stores the soft correct threshold
    public var softCorrectThreshold: Double

    // stores the almost threshold
    public var almostThreshold: Double

    // stores the minimum coverage for soft correct
    public var minCoverageSoft: Double


    // stores the minimum coverage for almost
    public var minCoverageAlmost: Double

    // stores the negation trap toggle
    public var enableNegationTrap: Bool

    // stores the dice threshold
    public var diceThreshold: Double

    // stores the borderline dice threshold
    public var diceBorderlineLow: Double


    // stores the jaccard borderline
    public var jaccardBorderline: Double

    // stores the polarity window size
    public var polarityWindow: Int

    // stores the negation window size
    public var negationWindow: Int


    // stores the fallback toggle
    public var enableFallback: Bool

    // constructor
    public init(editWeight: Double = 0.30, tokenWeight: Double = 0.33, charWeight: Double = 0.17, coverageWeight: Double = 0.20, correctThreshold: Double = 0.82, softCorrectThreshold: Double = 0.72, almostThreshold: Double = 0.62,
        minCoverageSoft: Double = 0.55, minCoverageAlmost: Double = 0.45, enableNegationTrap: Bool = true, diceThreshold: Double = 0.60, diceBorderlineLow: Double = 0.55, jaccardBorderline: Double = 0.50,
        polarityWindow: Int = 4, negationWindow: Int = 3, enableFallback: Bool = true)
    {
        self.editWeight = editWeight
        self.tokenWeight = tokenWeight
        self.charWeight = charWeight
        self.coverageWeight = coverageWeight
        self.correctThreshold = correctThreshold
        self.softCorrectThreshold = softCorrectThreshold
        self.almostThreshold = almostThreshold
        self.minCoverageSoft = minCoverageSoft
        self.minCoverageAlmost = minCoverageAlmost
        self.enableNegationTrap = enableNegationTrap
        self.diceThreshold = diceThreshold
        self.diceBorderlineLow = diceBorderlineLow
        self.jaccardBorderline = jaccardBorderline
        self.polarityWindow = polarityWindow
        self.negationWindow = negationWindow
        self.enableFallback = enableFallback
    }
}

// stores evaluation error states
public enum EvaluationError: Error
{
    case emptyStored
    case noValidStored
    case databaseError(String)
}


// evaluates answers using manual similarity rules
public final class ManualEvaluator
{
    // evaluates a user answer against stored answers
    public static func evaluate(userAnswer: String, storedAnswers: [String], config: EvaluationConfig = EvaluationConfig()) -> EvaluationResult
    {
        if storedAnswers.isEmpty
        {
            return EvaluationResult(decision: .incorrect, score: 0.0, reasons: ["error:noValidStored"])
        }

        // normalises the user answer
        let _userAnswerNormalised: String = cleanText(_text: userAnswer)

        // builds tokens and content
        let _userTokenResult = tokensAndContentSet(_text: _userAnswerNormalised)
        let _userTokens = _userTokenResult.0
        let _userContent = _userTokenResult.1

        // tracks the best result found
        var _bestResult: EvaluationResult = EvaluationResult(decision: .incorrect, score: 0.0, reasons: ["error:noValidStored"])

        for _storedAnswer in storedAnswers
        {
            // evaluates the current stored answer
            let _currentResult: EvaluationResult = evaluateSingle(_userNormalised: _userAnswerNormalised, _userTokens: _userTokens, _userContent: _userContent, stored: _storedAnswer, config: config)

            if _currentResult.score > _bestResult.score
            {
                _bestResult = _currentResult
            }
        }


        return _bestResult
    }

    // exposes the normalisation for other callers
    public static func publicNormalise(_text: String) -> String
    {
        return cleanText(_text: _text)
    }

    // loads a text file or uses a fallback
    private static func loadTextFile(_filename: String, fallback: [String]) -> [String]
    {
        // finds the file path in the bundle
        let _filePathOptional = Bundle.main.path(forResource: _filename, ofType: "txt", inDirectory: "Utils/Semantic Similarity/Resources")

        if _filePathOptional != nil
        {
            let _filePath = _filePathOptional!

            do
            {
                // reads the file content
                let _fileContent: String = try String(contentsOfFile: _filePath, encoding: .utf8)

                // splits into lines
                let _lines: [String] = _fileContent.components(separatedBy: .newlines)

                // collects valid lines
                var _result: [String] = []
                for _line in _lines
                {
                    let _trimmed: String = _line.trimmingCharacters(in: .whitespaces)
                    if !_trimmed.isEmpty && !_trimmed.hasPrefix("#")
                    {
                        _result.append(_trimmed)
                    }
                }

                return _result
            }
            catch
            {
                return fallback
            }
        }

        return fallback
    }

    // loads phrase replacement maps
    private static func loadPhraseMaps() -> [(pattern: String, replacement: String)]
    {
        // stores fallback phrase pairs
        let _backupPhrases: [(String, String)] = [("\\bmore quickly\\b", "faster"), ("\\bmore rapid(ly)?\\b", "faster"), ("\\bless memory\\b", "lower memory"), ("\\bmore memory\\b", "higher memory"), ("\\bmore efficient\\b", "faster"), ("\\breduced execution time\\b", "faster"), ("\\bsmaller memory footprint\\b", "lower memory"), ("\\bno more memory\\b", "less memory"), ("\\bno longer faster\\b", "not faster"), ("\\boptimi[zs]ed\\b", "optimised"), ("\\boptimi[zs]e\\b", "optimise"), ("\\boptimi[zs]ing\\b", "optimising"), ("\\boptimi[zs]es\\b", "optimises"), ("\\boptimi[zs]ation\\b", "optimisation"), ("\\bbehavio[u]?r\\b", "behaviour"), ("\\bthe actual\\b", ""), ("\\bthe specific\\b", ""), ("\\bthe particular\\b", ""), ("\\bthe exact\\b", ""), ("\\bthe precise\\b", ""), ("\\bthat the\\b", "that"), ("\\bwhich the\\b", "which"), ("\\bwhere the\\b", "where"), ("\\bwhen the\\b", "when"), ("\\bhow the\\b", "how"), ("\\bwhat the\\b", "what"), ("\\bwho the\\b", "who"), ("\\bwhy the\\b", "why"), ("\\bis the\\b", "is"), ("\\bare the\\b", "are"), ("\\bwas the\\b", "was"), ("\\bwere the\\b", "were"), ("\\bacts on\\b", "acts upon"), ("\\bacts upon\\b", "acts on")]

        // builds fallback text lines
        var _fallbackLines: [String] = []
        for _pair in _backupPhrases
        {
            let _line = "\(_pair.0) -> \(_pair.1)"
            _fallbackLines.append(_line)
        }

        // loads file lines
        let _fileLines: [String] = loadTextFile(_filename: "phrase-maps", fallback: _fallbackLines)

        // builds the pattern list
        var _result: [(pattern: String, replacement: String)] = []
        for _line in _fileLines
        {
            let _parts: [String] = _line.components(separatedBy: " -> ")
            if _parts.count == 2
            {
                _result.append((pattern: _parts[0], replacement: _parts[1]))
            }
        }

        return _result
    }

    // adjusts polarity for time based heads
    private static func reconcilePolarity(_head: String, _canonPolarity: PolarityChecker.Polarity, _studPolarity: PolarityChecker.Polarity) -> (PolarityChecker.Polarity, PolarityChecker.Polarity)
    {
        let _isTimeHead: Bool = PolarityChecker.timeHeads.contains(_head)
        if _isTimeHead
        {
            var _canonAdjusted: PolarityChecker.Polarity = .neutral
            if _canonPolarity == .down
            {
                _canonAdjusted = .up
            }
            else if _canonPolarity == .up
            {
                _canonAdjusted = .down
            }

            var _studentAdjusted: PolarityChecker.Polarity = .neutral
            if _studPolarity == .down
            {
                _studentAdjusted = .up
            }
            else if _studPolarity == .up
            {
                _studentAdjusted = .down
            }


            return (_canonAdjusted, _studentAdjusted)
        }


        return (_canonPolarity, _studPolarity)
    }


    // evaluates with dice clause matching
    private static func evaluateWithDice(_userNormalised: String, _userTokens: [String], _userContent: Set<String>, stored: String, config: EvaluationConfig) -> EvaluationResult
    {
        // splits the stored answer into clauses
        let _storedClauses: [String] = splitClauses(_text: stored)

        // splits the user answer into clauses
        let _studentClauses: [String] = splitClauses(_text: _userNormalised)

        // builds the score matrix
        var _scoreMatrix: [[Double]] = []
        var _rowIndex = 0
        while _rowIndex < _storedClauses.count
        {
            var _rowScores: [Double] = []
            var _colIndex = 0
            while _colIndex < _studentClauses.count
            {
                _rowScores.append(0.0)
                _colIndex += 1
            }
            _scoreMatrix.append(_rowScores)
            _rowIndex += 1
        }

        // stores clause matches
        var _clauseMatches: [ClauseMatch] = []

        var _canonIndex = 0
        while _canonIndex < _storedClauses.count
        {
            let _canonClause = _storedClauses[_canonIndex]

            // normalises the stored clause
            let _canonNormalised: String = cleanText(_text: _canonClause)

            // builds stored tokens
            let _canonTokenResult = tokensAndContentSet(_text: _canonNormalised)
            let _canonTokensRaw = _canonTokenResult.0

            var _canonTokens: [String] = []
            for _token in _canonTokensRaw
            {
                let _lemma = lemmatise(_word: _token)
                if _keepTokens.contains(_lemma) || !_stopwordsToRemove.contains(_lemma)
                {
                    _canonTokens.append(_lemma)
                }
            }

            // builds the stored multiset
            let _canonMultiset: [String: Int] = StringMetric.buildMultiset(_tokens: _canonTokens)

            var _studIndex = 0
            while _studIndex < _studentClauses.count
            {
                let _studClause = _studentClauses[_studIndex]

                // normalises the student clause
                let _studNormalised: String = cleanText(_text: _studClause)

                // builds student tokens
                let _studTokenResult = tokensAndContentSet(_text: _studNormalised)
                let _studTokensRaw = _studTokenResult.0

                var _studTokens: [String] = []
                for _token in _studTokensRaw
                {
                    let _lemma = lemmatise(_word: _token)
                    if _keepTokens.contains(_lemma) || !_stopwordsToRemove.contains(_lemma)
                    {
                        _studTokens.append(_lemma)
                    }
                }

                // builds the student multiset
                let _studMultiset = StringMetric.buildMultiset(_tokens: _studTokens)

                // calculates dice similarity
                let _dice: Double = StringMetric.diceCoefficient(_first: _canonMultiset, _second: _studMultiset)
                _scoreMatrix[_canonIndex][_studIndex] = _dice

                _studIndex += 1
            }

            _canonIndex += 1
        }

        // stores which clauses were used
        var _usedStudentClauses = Set<Int>()
        var _usedStoredClauses = Set<Int>()

        var _canonIndexMatch = 0
        while _canonIndexMatch < _storedClauses.count
        {
            var _bestScore = 0.0
            var _bestStudIndex = -1

            var _studIndexMatch = 0
            while _studIndexMatch < _studentClauses.count
            {
                let _score = _scoreMatrix[_canonIndexMatch][_studIndexMatch]
                if _score > _bestScore
                {
                    _bestScore = _score
                    _bestStudIndex = _studIndexMatch
                }
                _studIndexMatch += 1
            }

            if _bestStudIndex >= 0 && _bestScore > 0.0
            {
                _clauseMatches.append(ClauseMatch(storedIndex: _canonIndexMatch, studentIndex: _bestStudIndex, score: _bestScore))
                _usedStudentClauses.insert(_bestStudIndex)
                _usedStoredClauses.insert(_canonIndexMatch)
            }

            _canonIndexMatch += 1
        }

        // adds up all clause scores
        var _totalScore = 0.0
        for _match in _clauseMatches
        {
            _totalScore += _match.score
        }

        // averages the score across clauses
        var _averageScore = 0.0
        if !_clauseMatches.isEmpty
        {
            _averageScore = _totalScore / Double(_clauseMatches.count)
        }

        // chooses the final decision
        let _decision: EvaluationResult.Decision
        if _averageScore >= config.diceThreshold
        {
            _decision = .correct
        }
        else if _averageScore >= config.diceBorderlineLow
        {
            _decision = .almost
        }
        else
        {
            _decision = .incorrect
        }

        // builds the reason list
        var _reasons: [String] = []
        _reasons.append("dice:\(String(format: "%.3f", _averageScore))")
        _reasons.append("clauses:\(_clauseMatches.count)/\(_storedClauses.count)")

        return EvaluationResult(decision: _decision, score: _averageScore, reasons: _reasons)
    }

    // evaluates a single stored answer
    private static func evaluateSingle(_userNormalised: String, _userTokens: [String], _userContent: Set<String>, stored: String, config: EvaluationConfig) -> EvaluationResult
    {
        if config.enableFallback
        {
            // tries the advanced evaluation
            let _advancedResult = evaluateWithDice(_userNormalised: _userNormalised, _userTokens: _userTokens, _userContent: _userContent, stored: stored, config: config)

            if _advancedResult.decision != EvaluationResult.Decision.incorrect
            {
                return _advancedResult
            }
        }

        // falls back to the legacy evaluation
        return evaluateSingleLegacy(_userNormalised: _userNormalised, _userTokens: _userTokens, _userContent: _userContent, stored: stored, config: config)
    }

    // calculates semantic similarity score
    // combines all the similarity metrics into an overall score (uses weights)
    private static func evaluateSingleLegacy(_userNormalised: String, _userTokens: [String], _userContent: Set<String>, stored: String, config: EvaluationConfig) -> EvaluationResult
    {
        // normalises the stored/stored answer, then builds tokens and content
        let _storedNormalised = cleanText(_text: stored)
        let (_storedTokens, _storedContent) = tokensAndContentSet(_text: _storedNormalised)

        // checks for antonym swaps
        if hasAntonymSwapScoped(_canonTokens: _storedTokens, _userTokens: _userTokens)
        {
            return EvaluationResult(decision: .incorrect, score: 0.0, reasons: ["antonym:yes", "failedSafety"])
        }

        // calculates the edit similarity
        let _editSimilarity = normalisedEditSimilarity(_firstText: _userNormalised, _secondText: _storedNormalised, config: config)

        // calculates token similarity
        let _tokenSimilarityExact = tokenJaccardSimilarity(_firstSet: _userContent, _secondSet: _storedContent)
        let _tokenSimilarityFuzzy = tokenJaccardFuzzy(_firstSet: _userContent, _secondSet: _storedContent)

        // picks the best token similarity
        let _tokenSimilarity = max(_tokenSimilarityExact, _tokenSimilarityFuzzy)

        // calculates character similarity
        let _charSimilarity = trigramCosineSimilarity(_firstText: _userNormalised, _secondText: _storedNormalised)

        // calculates key coverage
        let _coverage = keyPhraseCoverage(_userSet: _userContent, _storedSet: _storedContent)

        // checks for a negation trap
        let _negationTrap = config.enableNegationTrap && hasNegationTrap(_userText: _userNormalised, _storedText: _storedNormalised)

        // reads counts for weighting
        let _keyCount = _storedContent.count

        // puts base weights into local variables for ease
        var _editWeight = config.editWeight
        var _tokenWeight = config.tokenWeight
        let _charWeight = config.charWeight
        var _coverageWeight = config.coverageWeight

        // puts base thresholds into local variables for ease
        var _correctThreshold = config.correctThreshold
        var _softThreshold = config.softCorrectThreshold
        var _almostThreshold = config.almostThreshold
        var _minCoverageSoft = config.minCoverageSoft
        var _minCoverageAlmost = config.minCoverageAlmost

        if _keyCount <= 3
        {
            // adjusts the weights/thresholds for short answers to avoid too harsh penalties
            _editWeight += 0.15
            _tokenWeight -= 0.10
            _coverageWeight -= 0.05
            _correctThreshold -= 0.05
            _softThreshold -= 0.05
            _almostThreshold -= 0.05
            _minCoverageSoft -= 0.10
            _minCoverageAlmost -= 0.10
        }

        // builds the final score
        let _compositeScore = (_editWeight * _editSimilarity) + (_tokenWeight * _tokenSimilarity) + (_charWeight * _charSimilarity) + (_coverageWeight * _coverage)

        // builds the base reason list
        var _baseReasons: [String] = []
        _baseReasons.append("edit:\(String(format: "%.3f", _editSimilarity))")
        _baseReasons.append("token:\(String(format: "%.3f", _tokenSimilarity))")
        _baseReasons.append("char:\(String(format: "%.3f", _charSimilarity))")
        _baseReasons.append("cov:\(String(format: "%.3f", _coverage))")

        let _decision: EvaluationResult.Decision
        let _reasons: [String]

        if _negationTrap
        {
            // blocks answers that look correct but flip meaning
            _decision = .incorrect
            _reasons = _baseReasons + ["negTrap:yes"]
        }
        else if _compositeScore >= _correctThreshold
        {
            // accepts strong matches
            _decision = .correct
            _reasons = _baseReasons + ["negTrap:no"]
        }
        else if _compositeScore >= _softThreshold && _coverage >= _minCoverageSoft
        {
            // accepts softer matches with enough coverage
            _decision = .correct
            _reasons = _baseReasons + ["negTrap:no", "soft:yes"]
        }
        else if _compositeScore >= _almostThreshold && _coverage >= _minCoverageAlmost
        {
            // flags borderline answers
            _decision = .almost
            _reasons = _baseReasons + ["negTrap:no"]
        }
        else
        {
            // marks low score answers as incorrect
            _decision = .incorrect
            _reasons = _baseReasons + ["negTrap:no"]
        }

        return EvaluationResult(decision: _decision, score: _compositeScore, reasons: _reasons)
    }

    // normalises text for comparison
    private static func cleanText(_text: String) -> String
    {
        // starts with lowercased text
        var _cleanedText = _text.lowercased()

        // loads phrase replacements
        let _phraseReplacements = loadPhraseMaps()

        for _replacement in _phraseReplacements
        {
            _cleanedText = _cleanedText.replacingOccurrences(of: _replacement.pattern, with: _replacement.replacement, options: .regularExpression)
        }

        // trims outer whitespace
        _cleanedText = _cleanedText.trimmingCharacters(in: .whitespacesAndNewlines)

        // collapses repeated spaces
        _cleanedText = _cleanedText.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)

        return _cleanedText
    }

    // splits a string into clauses
    private static func splitClauses(_text: String) -> [String]
    {
        // loads separator words
        let _separatorWords = loadTextFile(_filename: "clause-separators", fallback: [".", ";", ",", " and ", " or ", " but "])

        // starts with the full text
        var _textParts = [_text]

        for _separator in _separatorWords
        {
            var _newParts: [String] = []
            for _part in _textParts
            {
                let _splitParts = _part.components(separatedBy: _separator)
                for _split in _splitParts
                {
                    _newParts.append(_split)
                }
            }
            _textParts = _newParts
        }

        // removes empty parts
        var _result: [String] = []
        for _part in _textParts
        {
            let _trimmed = _part.trimmingCharacters(in: .whitespacesAndNewlines)
            if !_trimmed.isEmpty
            {
                _result.append(_trimmed)
            }
        }

        return _result
    }

    // builds tokens and a content set
    private static func tokensAndContentSet(_text: String) -> ([String], Set<String>)
    {
        // splits on whitespace
        let _words = _text.components(separatedBy: .whitespacesAndNewlines)

        // removes punctuation around words
        var _cleanedWords: [String] = []
        for _word in _words
        {
            let _cleaned = _word.trimmingCharacters(in: .punctuationCharacters)
            if !_cleaned.isEmpty
            {
                _cleanedWords.append(_cleaned)
            }
        }

        // builds a unique content set
        var _uniqueWords = Set<String>()
        for _word in _cleanedWords
        {
            _uniqueWords.insert(lemmatise(_word: _word))
        }

        return (_cleanedWords, _uniqueWords)
    }


    // reduces a word to a simple base form
    private static func lemmatise(_word: String) -> String
    {
        // lowercases the word
        var _wordLowercase = _word.lowercased()

        if _wordLowercase.hasSuffix("ing")
        {
            _wordLowercase = String(_wordLowercase.dropLast(3))
        }
        else if _wordLowercase.hasSuffix("ed")
        {
            _wordLowercase = String(_wordLowercase.dropLast(2))
        }
        else if _wordLowercase.hasSuffix("s") && _wordLowercase.count > 3
        {
            _wordLowercase = String(_wordLowercase.dropLast(1))
        }

        return _wordLowercase
    }


    // calculates jaccard similarity
    private static func tokenJaccardSimilarity(_firstSet: Set<String>, _secondSet: Set<String>) -> Double
    {
        // collects all words
        var _allWords = Set<String>()
        for _word in _firstSet
        {
            _allWords.insert(_word)
        }
        for _word in _secondSet
        {
            _allWords.insert(_word)
        }

        if _allWords.isEmpty
        {
            return 0.0
        }

        // counts the intersection size
        var _intersectionCount = 0
        for _word in _firstSet
        {
            if _secondSet.contains(_word)
            {
                _intersectionCount += 1
            }
        }

        return Double(_intersectionCount) / Double(_allWords.count)
    }

    // calculates fuzzy jaccard similarity
    private static func tokenJaccardFuzzy(_firstSet: Set<String>, _secondSet: Set<String>) -> Double
    {
        var _matches = 0
        let _total = _firstSet.count + _secondSet.count

        for _tokenA in _firstSet
        {
            for _tokenB in _secondSet
            {
                if _tokenA == _tokenB || _tokenA.contains(_tokenB) || _tokenB.contains(_tokenA)
                {
                    _matches += 1
                    break
                }
            }
        }

        if _total == 0
        {
            return 0.0
        }


        return Double(_matches) / Double(_total)
    }

    // calculates normalised edit similarity
    private static func normalisedEditSimilarity(_firstText: String, _secondText: String, config: EvaluationConfig) -> Double
    {
        // finds the longest length for scaling
        let _maxLength = max(_firstText.count, _secondText.count)
        if _maxLength == 0
        {
            return 1.0
        }

        // converts edit distance into a 0 to 1 score
        let _editDistance = levenshteinDistance(_firstText: _firstText, _secondText: _secondText)
        return 1.0 - (Double(_editDistance) / Double(_maxLength))
    }

    // calculates the edit distance between two strings
    private static func levenshteinDistance(_firstText: String, _secondText: String) -> Int
    {
        // converts inputted string into array of characters
        let _first = Array(_firstText)
        let _second = Array(_secondText)
        let _rowCount = _first.count
        let _columnCount = _second.count

        // builds initial matrix
        var _matrix: [[Int]] = Array(repeating: Array(repeating: 0, count: _columnCount + 1), count: _rowCount + 1)

        // fills the first column
        var _rowIndex = 0
        while _rowIndex <= _rowCount
        {
            _matrix[_rowIndex][0] = _rowIndex
            _rowIndex += 1
        }

        // fills the first row
        var _columnIndex = 0
        while _columnIndex <= _columnCount
        {
            _matrix[0][_columnIndex] = _columnIndex
            _columnIndex += 1
        }

        // fills the remaining cells
        var _rowIndexFill = 1
        while _rowIndexFill <= _rowCount
        {
            var _columnIndexFill = 1
            while _columnIndexFill <= _columnCount
            {
                var _cost = 0
                if _first[_rowIndexFill - 1] != _second[_columnIndexFill - 1]
                {
                    _cost = 1
                }

                // tests delete, insert, and replace actions
                let _deleteCost = _matrix[_rowIndexFill - 1][_columnIndexFill] + 1
                let _insertCost = _matrix[_rowIndexFill][_columnIndexFill - 1] + 1
                let _replaceCost = _matrix[_rowIndexFill - 1][_columnIndexFill - 1] + _cost

                // picks option with least edit cost
                var _best = _deleteCost
                if _insertCost < _best
                {
                    _best = _insertCost
                }
                if _replaceCost < _best
                {
                    _best = _replaceCost
                }

                _matrix[_rowIndexFill][_columnIndexFill] = _best
                _columnIndexFill += 1
            }
            _rowIndexFill += 1
        }


        // returns the last cell as the total distance
        return _matrix[_rowCount][_columnCount]
    }


    // calculates cosine similarity using trigrams
    private static func trigramCosineSimilarity(_firstText: String, _secondText: String) -> Double
    {
        // builds trigram frequencies
        let _trigramsA = buildTrigramFrequency(_text: _firstText)
        let _trigramsB = buildTrigramFrequency(_text: _secondText)

        // combines trigram keys
        var _allTrigrams = Set<String>()
        for _key in _trigramsA.keys
        {
            _allTrigrams.insert(_key)
        }
        for _key in _trigramsB.keys
        {
            _allTrigrams.insert(_key)
        }


        // calculates dot products and norms
        var _dotProduct = 0.0
        var _normA = 0.0
        var _normB = 0.0

        for _trigram in _allTrigrams
        {
            // reads counts for each trigram
            var _countA = 0
            if let _stored = _trigramsA[_trigram]
            {
                _countA = _stored
            }

            var _countB = 0
            if let _stored = _trigramsB[_trigram]
            {
                _countB = _stored
            }

            let _freqA = Double(_countA)
            let _freqB = Double(_countB)

            // updates dot product and vector sizes
            _dotProduct += _freqA * _freqB
            _normA += _freqA * _freqA
            _normB += _freqB * _freqB
        }

        // normalises by vector magnitude
        let _magnitude = sqrt(_normA) * sqrt(_normB)
        if _magnitude == 0.0
        {
            return 0.0
        }

        return _dotProduct / _magnitude
    }

    // builds a trigram frequency map
    private static func buildTrigramFrequency(_text: String) -> [String: Int]
    {
        var _frequencies: [String: Int] = [:]
        let _chars = Array(_text.lowercased())

        if _chars.count < 3
        {
            return _frequencies
        }

        var _index = 0
        while _index < _chars.count - 2
        {
            let _start = _index
            let _end = _index + 3
            let _trigram = String(_chars[_start..<_end])
            if let _current = _frequencies[_trigram]
            {
                _frequencies[_trigram] = _current + 1
            }
            else
            {
                _frequencies[_trigram] = 1
            }
            _index += 1
        }

        return _frequencies
    }

    // calculates key phrase coverage
    private static func keyPhraseCoverage(_userSet: Set<String>, _storedSet: Set<String>) -> Double
    {
        if _storedSet.isEmpty
        {
            return 1.0
        }

        var _count = 0
        for _word in _userSet
        {
            if _storedSet.contains(_word)
            {
                _count += 1
            }
        }

        return Double(_count) / Double(_storedSet.count)
    }


    // checks for a negation trap
    private static func hasNegationTrap(_userText: String, _storedText: String) -> Bool
    {
        let _negationWords = loadTextFile(_filename: "negation-words", fallback: ["not", "no", "never", "none", "nothing", "nowhere", "nobody"])

        var _userHasNegation = false
        for _word in _negationWords
        {
            if _userText.contains(_word)
            {
                _userHasNegation = true
                break
            }
        }

        var _storedHasNegation = false
        for _word in _negationWords
        {
            if _storedText.contains(_word)
            {
                _storedHasNegation = true
                break
            }
        }


        if _userHasNegation != _storedHasNegation
        {
            return true
        }

        return false
    }

    // checks for antonym swaps between answers
    private static func hasAntonymSwapScoped(_canonTokens: [String], _userTokens: [String]) -> Bool
    {
        let _antonyms = loadTextFile(_filename: "antonyms", fallback: [ "fast:slow", "quick:slow", "high:low", "big:small", "large:small", "more:less", "many:few", "all:none" ])

        for _antonymPair in _antonyms
        {
            let _parts = _antonymPair.components(separatedBy: ":")
            if _parts.count != 2
            {
                continue
            }


            let _word1 = _parts[0]
            let _word2 = _parts[1]

            let _canonHas1 = _canonTokens.contains(_word1)
            let _canonHas2 = _canonTokens.contains(_word2)
            let _userHas1 = _userTokens.contains(_word1)
            let _userHas2 = _userTokens.contains(_word2)

            if (_canonHas1 && _userHas2) || (_canonHas2 && _userHas1)
            {
                return true
            }
        }

        return false
    }
}

// stores a match between two clauses
private struct ClauseMatch
{
    let storedIndex: Int
    let studentIndex: Int
    let score: Double
}

// holds string metric helpers
private struct StringMetric
{
    // builds a multiset of tokens
    static func buildMultiset(_tokens: [String]) -> [String: Int]
    {
        var _multiset: [String: Int] = [:]
        for _token in _tokens
        {
            if let _current = _multiset[_token]
            {
                _multiset[_token] = _current + 1
            }
            else
            {
                _multiset[_token] = 1
            }
        }
        return _multiset
    }

    // calculates the dice coefficient
    static func diceCoefficient(_first: [String: Int], _second: [String: Int]) -> Double
    {
        // counts shared tokens
        var _intersectionCount = 0
        for _key in _first.keys
        {
            if let _countA = _first[_key]
            {
                var _countB = 0
                if let _stored = _second[_key]
                {
                    _countB = _stored
                }
                if _countB > 0
                {
                    _intersectionCount += min(_countA, _countB)
                }
            }
        }

        // counts total tokens
        var _totalCount = 0
        for _value in _first.values
        {
            _totalCount += _value
        }
        for _value in _second.values
        {
            _totalCount += _value
        }

        if _totalCount == 0
        {
            return 0.0
        }

        return (2.0 * Double(_intersectionCount)) / Double(_totalCount)
    }
}


// checks polarity for selected heads
private struct PolarityChecker
{
    enum Polarity //OBJECTIVE GM-2.6
    {
        case up
        case down
        case neutral
    }

    static let timeHeads = ["time", "duration", "period", "interval"]
}

private let _keepTokens = Set(["algorithm", "data", "structure", "time", "space", "complexity", "efficiency", "performance", "optimisation", "sorting", "searching"])

private let _stopwordsToRemove = Set(["the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for", "of", "with", "by", "is", "are", "was", "were", "be", "been", "being"])
