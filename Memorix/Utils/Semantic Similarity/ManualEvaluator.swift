
import Foundation

// evaluation result with score and reasons
public struct EvaluationResult
{
    public enum Decision: String
    {
        case correct = "correct"
        case almost = "almost"
        case incorrect = "incorrect"
    }
    
    public let decision: Decision
    public let score: Double
    public let reasons: [String]
    
    public init(
        decision: Decision, 
        score: Double, 
        reasons: [String]
    )
    {
        self.decision = decision
        self.score = score
        self.reasons = reasons
    }
}

// configuration for evaluation weights
public struct EvaluationConfig
{
    public var editWeight: Double
    public var tokenWeight: Double
    public var charWeight: Double
    public var coverageWeight: Double
    
    public var correctThreshold: Double
    public var softCorrectThreshold: Double
    public var almostThreshold: Double
    
    public var minCoverageSoft: Double
    public var minCoverageAlmost: Double
    
    public var enableNegationTrap: Bool
    
    public var diceThreshold: Double
    public var diceBorderlineLow: Double
    public var jaccardBorderline: Double
    public var polarityWindow: Int
    public var negationWindow: Int
    public var enableFallback: Bool
    
    public init(
        editWeight: Double = 0.30,
        tokenWeight: Double = 0.33,
        charWeight: Double = 0.17,
        coverageWeight: Double = 0.20,
        correctThreshold: Double = 0.82,
        softCorrectThreshold: Double = 0.72,
        almostThreshold: Double = 0.62,
        minCoverageSoft: Double = 0.55,
        minCoverageAlmost: Double = 0.45,
        enableNegationTrap: Bool = true,
        diceThreshold: Double = 0.60,
        diceBorderlineLow: Double = 0.55,
        jaccardBorderline: Double = 0.50,
        polarityWindow: Int = 4,
        negationWindow: Int = 3,
        enableFallback: Bool = true
    )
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

// evaluation error types
public enum EvaluationError: Error
{
    case emptyCanonical
    case noValidCanonical
    case databaseError(String)
}

// manual semantic similarity evaluator
public final class ManualEvaluator
{
    // evaluate user answer against canonical answers
    public static func evaluate(
        userAnswer: String,
        canonicalAnswers: [String],
        config: EvaluationConfig = EvaluationConfig()
    ) -> EvaluationResult
    {
        if canonicalAnswers.isEmpty
        {
            return EvaluationResult(
                decision: .incorrect,
                score: 0.0,
                reasons: ["error:noValidCanonical"]
            )
        }

        // normalize and tokenize user answer
        let _userAnswerCleaned: String = normalise(userAnswer)
        let (_userWords, _userLetterCombos) = tokensAndContentSet(_userAnswerCleaned)

        // find best match across all canonical answers
        var _bestResultSoFar: EvaluationResult = EvaluationResult(
            decision: .incorrect,
            score: 0.0,
            reasons: ["error:noValidCanonical"]
        )

        for _correctAnswer in canonicalAnswers
        {
            let _thisResult: EvaluationResult = evaluateSingle(
                _userNormalised: _userAnswerCleaned,
                _userTokens: _userWords,
                _userContent: _userLetterCombos,
                canonical: _correctAnswer,
                config: config
            )

            if _thisResult.score > _bestResultSoFar.score
            {
                _bestResultSoFar = _thisResult
            }
        }

        return _bestResultSoFar
    }
    
    public static func publicNormalise(_ s: String) -> String
    {
        return normalise(s)
    }

    // load text file from bundle or use fallback
    private static func loadTextFile(
        _ filename: String,
        fallback: [String]
    ) -> [String]
    {
        let filePath: String? = Bundle.main.path(
            forResource: filename,
            ofType: "txt",
            inDirectory: "Utils/Semantic Similarity/Resources"
        )

        if filePath != nil
        {
            do
            {
                let _fileContent: String = try String(contentsOfFile: filePath!, encoding: .utf8)
                let _lines: [String] = _fileContent.components(separatedBy: .newlines)

                var _result = [String]()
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

    // load phrase replacement mappings
    private static func loadPhraseMaps() -> [(pattern: String, replacement: String)]
    {
        let backupPhrases = [
            ("\\bmore quickly\\b", "faster"),
            ("\\bmore rapid(ly)?\\b", "faster"),
            ("\\bless memory\\b", "lower memory"),
            ("\\bmore memory\\b", "higher memory"),
            ("\\bmore efficient\\b", "faster"),
            ("\\breduced execution time\\b", "faster"),
            ("\\bsmaller memory footprint\\b", "lower memory"),
            ("\\bno more memory\\b", "less memory"),
            ("\\bno longer faster\\b", "not faster"),
            ("\\boptimized\\b", "optimised"),
            ("\\boptimize\\b", "optimise"),
            ("\\boptimizing\\b", "optimising"),
            ("\\boptimizes\\b", "optimises"),
            ("\\boptimization\\b", "optimisation"),
            ("\\bbehavior\\b", "behaviour"),
            ("\\bthe actual\\b", ""),
            ("\\bthe specific\\b", ""),
            ("\\bthe particular\\b", ""),
            ("\\bthe exact\\b", ""),
            ("\\bthe precise\\b", ""),
            ("\\bthat the\\b", "that"),
            ("\\bwhich the\\b", "which"),
            ("\\bwhere the\\b", "where"),
            ("\\bwhen the\\b", "when"),
            ("\\bhow the\\b", "how"),
            ("\\bwhat the\\b", "what"),
            ("\\bwho the\\b", "who"),
            ("\\bwhy the\\b", "why"),
            ("\\bis the\\b", "is"),
            ("\\bare the\\b", "are"),
            ("\\bwas the\\b", "was"),
            ("\\bwere the\\b", "were"),
            ("\\bacts on\\b", "acts upon"),
            ("\\bacts upon\\b", "acts on")
        ]

        let _fileLines: [String] = loadTextFile(
            "phrase-maps",
            fallback: backupPhrases.map
            {
                "\($0.0) -> \($0.1)"
            }
        )

        var _result = [(pattern: String, replacement: String)]()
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
    
    private static func reconcilePolarity(
        _head: String,
        _canonPolarity: PolarityChecker.Polarity,
        _studPolarity: PolarityChecker.Polarity
    ) -> (PolarityChecker.Polarity, PolarityChecker.Polarity)
    {
        let _isTime: Bool = PolarityChecker.timeHeads.contains(_head)
        if _isTime
        {
            let _canonAdj: PolarityChecker.Polarity = 
                (_canonPolarity == .down) ? .up : 
                (_canonPolarity == .up ? .down : .neutral)
            let _studAdj: PolarityChecker.Polarity = 
                (_studPolarity == .down) ? .up : 
                (_studPolarity == .up ? .down : .neutral)
            return (_canonAdj, _studAdj)
        }
        return (_canonPolarity, _studPolarity)
    }
    
    private static func evaluateWithDice(
        _userNormalised: String,
        _userTokens: [String],
        _userContent: Set<String>,
        canonical: String,
        config: EvaluationConfig
    ) -> EvaluationResult
    {
        let _canonicalClauses: [String] = splitClauses(canonical)
        let _studentClauses: [String] = splitClauses(_userNormalised)
        
        var _scoreMatrix: [[Double]] = Array(
            repeating: Array(
                repeating: 0.0, 
                count: _studentClauses.count
            ),
            count: _canonicalClauses.count
        )
        var _clauseMatches: [ClauseMatch] = []
        
        for (_canonIdx, _canonClause) in _canonicalClauses.enumerated()
        {
            let _canonNormalised: String = normalise(_canonClause)
            let (_canonTokensRaw, _) = tokensAndContentSet(_canonNormalised)
            let _canonTokens: [String] = _canonTokensRaw
                .map(lemmatise)
                .filter
                {
                    _keepTokens.contains($0) ||
                    !_stopwordsToRemove.contains($0)
                }
            let _canonMultiset: [String: Int] = StringMetric.buildMultiset(_canonTokens)
            
            for (_studIdx, _studClause) in _studentClauses.enumerated()
            {
                let _studNormalised: String = normalise(_studClause)
                let (_studTokensRaw, _) = tokensAndContentSet(_studNormalised)
                let _studTokens = _studTokensRaw
                    .map(lemmatise)
                    .filter
                    {
                        _keepTokens.contains($0) ||
                        !_stopwordsToRemove.contains($0)
                    }
                let _studMultiset = StringMetric.buildMultiset(_studTokens)
                
                let _dice: Double = StringMetric.diceCoefficient(
                    _canonMultiset,
                    _studMultiset
                )
                _scoreMatrix[_canonIdx][_studIdx] = _dice
            }
        }
        
        var _usedStudentClauses = Set<Int>()
        var _usedCanonicalClauses = Set<Int>()
        
        for _canonIdx in 0..<_canonicalClauses.count
        {
            var _bestScore = 0.0
            var _bestStudIdx: Int? = nil
            
            for _studIdx in 0..<_studentClauses.count
            {
                let _score = _scoreMatrix[_canonIdx][_studIdx]
                if _score > _bestScore
                {
                    _bestScore = _score
                    _bestStudIdx = _studIdx
                }
            }
            
            if let _studIdx = _bestStudIdx, _bestScore > 0.0
            {
                _clauseMatches.append(
                    ClauseMatch(
                        canonicalIndex: _canonIdx,
                        studentIndex: _studIdx,
                        score: _bestScore
                    )
                )
                _usedStudentClauses.insert(_studIdx)
                _usedCanonicalClauses.insert(_canonIdx)
            }
        }
        
        let _totalScore = _clauseMatches.reduce(0.0)
        {
            $0 + $1.score
        }
        let _avgScore = _clauseMatches.isEmpty ? 0.0 : _totalScore / Double(_clauseMatches.count)
        
        let _decision: EvaluationResult.Decision
        if _avgScore >= config.diceThreshold
        {
            _decision = .correct
        }
        else if _avgScore >= config.diceBorderlineLow
        {
            _decision = .almost
        }
        else
        {
            _decision = .incorrect
        }
        
        var _reasons: [String] = []
        _reasons.append("dice:\(String(format: "%.3f", _avgScore))")
        _reasons.append("clauses:\(_clauseMatches.count)/\(_canonicalClauses.count)")
        
        return EvaluationResult(
            decision: _decision,
            score: _avgScore,
            reasons: _reasons
        )
    }
    
    private static func evaluateSingle(
        _userNormalised: String,
        _userTokens: [String],
        _userContent: Set<String>,
        canonical: String,
        config: EvaluationConfig
    ) -> EvaluationResult
    {
        let correctAnswerCleaned = normalise(canonical)
        let (_, _) = tokensAndContentSet(correctAnswerCleaned)

        if config.enableFallback
        {
            let _advancedResult = evaluateWithDice(
                _userNormalised: _userNormalised,
                _userTokens: _userTokens,
                _userContent: _userContent,
                canonical: canonical,
                config: config
            )

            if _advancedResult.decision != EvaluationResult.Decision.incorrect
            {
                return _advancedResult
            }
        }

        return evaluateSingleLegacy(
            _userNormalised: _userNormalised,
            _userTokens: _userTokens,
            _userContent: _userContent,
            canonical: canonical,
            config: config
        )
    }
    
    private static func evaluateSingleLegacy(
        _userNormalised: String,
        _userTokens: [String],
        _userContent: Set<String>,
        canonical: String,
        config: EvaluationConfig
    ) -> EvaluationResult
    {
        let _canonicalNormalised = normalise(canonical)
        let (_canonicalTokens, _canonicalContent) = tokensAndContentSet(_canonicalNormalised)
        
        if hasAntonymSwapScoped(
            _canonTokens: _canonicalTokens,
            _userTokens: _userTokens
        )
        {
            return EvaluationResult(
                decision: .incorrect,
                score: 0.0,
                reasons: ["antonym:yes", "failedSafety"]
            )
        }
        
        let _editSim = normalizedEditSimilarity(
            _userNormalised,
            _canonicalNormalised,
            config: config
        )
        let _tokenSimExact = tokenJaccardSimilarity(_userContent, _canonicalContent)
        let _tokenSimFuzzy = tokenJaccardFuzzy(_userContent, _canonicalContent)
        let _tokenSim = max(_tokenSimExact, _tokenSimFuzzy)
        let _charSim = trigramCosineSimilarity(_userNormalised, _canonicalNormalised)
        
        let _coverage = keyPhraseCoverage(_userContent, _canonicalContent)
        
        let _negationTrap = config.enableNegationTrap &&
            hasNegationTrap(_userNormalised, _canonicalNormalised)
        
        let _keyCount = _canonicalContent.count
        var _wEdit = config.editWeight
        var _wToken = config.tokenWeight
        let _wChar = config.charWeight
        var _wCoverage = config.coverageWeight
        var _correctT = config.correctThreshold
        var _softT = config.softCorrectThreshold
        var _almostT = config.almostThreshold
        var _minCovSoft = config.minCoverageSoft
        var _minCovAlmost = config.minCoverageAlmost
        
        if _keyCount <= 3
        {
            _wEdit += 0.15
            _wToken -= 0.10
            _wCoverage -= 0.05
            _correctT -= 0.05
            _softT -= 0.05
            _almostT -= 0.05
            _minCovSoft -= 0.10
            _minCovAlmost -= 0.10
        }
        
        let _compositeScore = (_wEdit * _editSim) +
            (_wToken * _tokenSim) +
            (_wChar * _charSim) +
            (_wCoverage * _coverage)
        
        let _baseReasons = [
            "edit:\(String(format: "%.3f", _editSim))",
            "token:\(String(format: "%.3f", _tokenSim))",
            "char:\(String(format: "%.3f", _charSim))",
            "cov:\(String(format: "%.3f", _coverage))"
        ]
        
        let _decision: EvaluationResult.Decision
        let _reasons: [String]
        
        if _negationTrap
        {
            _decision = .incorrect
            _reasons = _baseReasons + ["negTrap:yes"]
        }
        else if _compositeScore >= _correctT
        {
            _decision = .correct
            _reasons = _baseReasons + ["negTrap:no"]
        }
        else if _compositeScore >= _softT && _coverage >= _minCovSoft
        {
            _decision = .correct
            _reasons = _baseReasons + ["negTrap:no", "soft:yes"]
        }
        else if _compositeScore >= _almostT && _coverage >= _minCovAlmost
        {
            _decision = .almost
            _reasons = _baseReasons + ["negTrap:no"]
        }
        else
        {
            _decision = .incorrect
            _reasons = _baseReasons + ["negTrap:no"]
        }
        
        return EvaluationResult(
            decision: _decision,
            score: _compositeScore,
            reasons: _reasons
        )
    }

    // normalize text for comparison
    private static func normalise(_ s: String) -> String
    {
        var _cleanedText = s.lowercased()

        let _phraseReplacements = loadPhraseMaps()

        for _replacement in _phraseReplacements
        {
            _cleanedText = _cleanedText.replacingOccurrences(
                of: _replacement.pattern,
                with: _replacement.replacement,
                options: .regularExpression
            )
        }

        _cleanedText = _cleanedText.trimmingCharacters(in: .whitespacesAndNewlines)
        _cleanedText = _cleanedText.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )

        return _cleanedText
    }
    
    private static func splitClauses(_ s: String) -> [String]
    {
        let _separatorWords = loadTextFile(
            "clause-separators",
            fallback: [".", ";", ",", " and ", " or ", " but "]
        )

        var _textParts = [s]

        for _separator in _separatorWords
        {
            var _newParts = [String]()
            for _part in _textParts
            {
                _newParts.append(contentsOf: _part.components(separatedBy: _separator))
            }
            _textParts = _newParts
        }

        var _result = [String]()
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
    
    private static func tokensAndContentSet(_ s: String) -> ([String], Set<String>)
    {
        let _words = s.components(separatedBy: .whitespacesAndNewlines)

        var _cleanedWords = [String]()
        for _word in _words
        {
            let _cleaned = _word.trimmingCharacters(in: .punctuationCharacters)
            if !_cleaned.isEmpty
            {
                _cleanedWords.append(_cleaned)
            }
        }

        var _uniqueWords = Set<String>()
        for _word in _cleanedWords
        {
            _uniqueWords.insert(lemmatise(_word))
        }

        return (_cleanedWords, _uniqueWords)
    }
    
    private static func lemmatise(_ word: String) -> String
    {
        var _wordLowercase = word.lowercased()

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
    
    private static func tokenJaccardSimilarity(
        _ a: Set<String>,
        _ b: Set<String>
    ) -> Double
    {
        let _wordsInBoth = a.intersection(b)
        let _allWords = a.union(b)

        if _allWords.isEmpty
        {
            return 0.0
        }

        return Double(_wordsInBoth.count) / Double(_allWords.count)
    }
    
    private static func tokenJaccardFuzzy(
        _ a: Set<String>,
        _ b: Set<String>
    ) -> Double
    {
        var _matches = 0
        let _total = a.count + b.count
        
        for _tokenA in a
        {
            for _tokenB in b
            {
                if _tokenA == _tokenB ||
                   _tokenA.contains(_tokenB) ||
                   _tokenB.contains(_tokenA)
                {
                    _matches += 1
                    break
                }
            }
        }
        
        return _total == 0 ? 0.0 : Double(_matches) / Double(_total)
    }
    
    private static func normalizedEditSimilarity(
        _ a: String,
        _ b: String,
        config: EvaluationConfig
    ) -> Double
    {
        let _maxLength = max(a.count, b.count)
        if _maxLength == 0
        {
            return 1.0
        }
        
        let _editDistance = levenshteinDistance(a, b)
        return 1.0 - (Double(_editDistance) / Double(_maxLength))
    }
    
    private static func levenshteinDistance(_ a: String, _ b: String) -> Int
    {
        let _a = Array(a)
        let _b = Array(b)
        let _m = _a.count
        let _n = _b.count
        
        var _matrix = Array(
            repeating: Array(repeating: 0, count: _n + 1),
            count: _m + 1
        )
        
        for _i in 0..._m
        {
            _matrix[_i][0] = _i
        }
        for _j in 0..._n
        {
            _matrix[0][_j] = _j
        }
        
        for _i in 1..<_m + 1
        {
            for _j in 1..<_n + 1
            {
                let _cost = _a[_i - 1] == _b[_j - 1] ? 0 : 1
                _matrix[_i][_j] = min(
                    _matrix[_i - 1][_j] + 1,
                    _matrix[_i][_j - 1] + 1,
                    _matrix[_i - 1][_j - 1] + _cost
                )
            }
        }
        
        return _matrix[_m][_n]
    }
    
    private static func trigramCosineSimilarity(_ a: String, _ b: String) -> Double
    {
        let _trigramsA = buildTrigramFrequency(a)
        let _trigramsB = buildTrigramFrequency(b)
        
        let _allTrigrams = Set(_trigramsA.keys).union(Set(_trigramsB.keys))
        var _dotProduct = 0.0
        var _normA = 0.0
        var _normB = 0.0
        
        for _trigram in _allTrigrams
        {
            let _freqA = Double(_trigramsA[_trigram] ?? 0)
            let _freqB = Double(_trigramsB[_trigram] ?? 0)
            
            _dotProduct += _freqA * _freqB
            _normA += _freqA * _freqA
            _normB += _freqB * _freqB
        }
        
        let _magnitude = sqrt(_normA) * sqrt(_normB)
        return _magnitude == 0.0 ? 0.0 : _dotProduct / _magnitude
    }
    
    private static func buildTrigramFrequency(_ s: String) -> [String: Int]
    {
        var _frequencies: [String: Int] = [:]
        let _chars = Array(s.lowercased())
        
        guard _chars.count >= 3 else
        {
            return _frequencies
        }
        
        for _i in 0..<(_chars.count - 2)
        {
            let _trigram = String(_chars[_i..<(_i + 3)])
            _frequencies[_trigram, default: 0] += 1
        }
        
        return _frequencies
    }
    
    private static func keyPhraseCoverage(
        _ user: Set<String>,
        _ canonical: Set<String>
    ) -> Double
    {
        let _intersection = user.intersection(canonical)
        return canonical.isEmpty ? 1.0 : Double(_intersection.count) / Double(canonical.count)
    }
    
    private static func hasNegationTrap(_ user: String, _ canonical: String) -> Bool
    {
        let _negationWords = loadTextFile(
            "negation-words",
            fallback: ["not", "no", "never", "none", "nothing", "nowhere", "nobody"]
        )
        
        let _userHasNegation = _negationWords.contains
        {
            user.contains($0)
        }
        let _canonicalHasNegation = _negationWords.contains
        {
            canonical.contains($0)
        }
        
        return _userHasNegation != _canonicalHasNegation
    }
    
    private static func hasAntonymSwapScoped(
        _canonTokens: [String],
        _userTokens: [String]
    ) -> Bool
    {
        let _antonyms = loadTextFile(
            "antonyms",
            fallback: [
                "fast:slow", "quick:slow", "high:low", "big:small",
                "large:small", "more:less", "many:few", "all:none"
            ]
        )
        
        for _antonymPair in _antonyms
        {
            let _parts = _antonymPair.components(separatedBy: ":")
            guard _parts.count == 2 else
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

private struct ClauseMatch
{
    let canonicalIndex: Int
    let studentIndex: Int
    let score: Double
}

private struct StringMetric
{
    static func buildMultiset(_ tokens: [String]) -> [String: Int]
    {
        var _multiset: [String: Int] = [:]
        for _token in tokens
        {
            _multiset[_token, default: 0] += 1
        }
        return _multiset
    }
    
    static func diceCoefficient(_ a: [String: Int], _ b: [String: Int]) -> Double
    {
        let _intersection = Set(a.keys).intersection(Set(b.keys))
        let _intersectionCount = _intersection.reduce(0)
        {
            $0 + min(a[$1] ?? 0, b[$1] ?? 0)
        }
        let _totalCount = a.values.reduce(0, +) + b.values.reduce(0, +)
        
        return _totalCount == 0 ? 0.0 : (2.0 * Double(_intersectionCount)) / Double(_totalCount)
    }
}

private struct PolarityChecker
{
    enum Polarity
    {
        case up, down, neutral
    }
    
    static let timeHeads = ["time", "duration", "period", "interval"]
}

private let _keepTokens = Set([
    "algorithm", "data", "structure", "time", "space", "complexity", 
    "efficiency", "performance", "optimization", "sorting", "searching"
])

private let _stopwordsToRemove = Set([
    "the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for", 
    "of", "with", "by", "is", "are", "was", "were", "be", "been", "being"
])
