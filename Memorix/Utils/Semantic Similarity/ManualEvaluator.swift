import Foundation

// This struct holds the result when we check if an answer is right or wrong
public struct EvaluationResult
{
    // The different types of results we can get
    public enum Decision: String
    {
        case correct = "correct"     // Answer is completely right
        case almost = "almost"       // Answer is close but not perfect
        case incorrect = "incorrect" // Answer is wrong
    }
    
    // What we decided about the answer
    public let decision: Decision
    
    // How similar the answer was (between 0 and 1)
    public let score: Double
    
    // List of reasons why we made this decision
    public let reasons: [String]
    
    // Constructor to create a new result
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

// Settings that control how we compare answers
public struct EvaluationConfig
{
    // How much each type of comparison matters (these should add up to 1.0)
    public var editWeight: Double           // How much we care about spelling differences
    public var tokenWeight: Double          // How much we care about word matching
    public var charWeight: Double           // How much we care about letter combinations
    public var coverageWeight: Double       // How much we care about key words being included
    
    // The scores needed to pass at different levels
    public var correctThreshold: Double      // Score needed to be completely correct
    public var softCorrectThreshold: Double  // Lower score that's still correct if key words match
    public var almostThreshold: Double       // Score needed to be "almost correct"
    
    // How many key words need to match
    public var minCoverageSoft: Double       // Key word coverage needed for soft correct
    public var minCoverageAlmost: Double     // Key word coverage needed for almost
    
    // Safety rules
    public var enableNegationTrap: Bool      // Enable negation detection
    
    // Dice-based parameters
    public var diceThreshold: Double         // Dice coefficient threshold for match
    public var diceBorderlineLow: Double    // Lower threshold for borderline cases
    public var jaccardBorderline: Double    // Jaccard threshold for borderline tie-breaker
    public var polarityWindow: Int          // Token window for polarity detection
    public var negationWindow: Int          // Token window for negation detection
    public var enableFallback: Bool         // Enable fallback to legacy scorer
    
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

// Things that can go wrong when checking answers
public enum EvaluationError: Error
{
    case emptyCanonical      // The correct answer is empty
    case noValidCanonical    // No valid correct answers provided
    case databaseError(String) // Something went wrong with the database
}

// The main class that checks if answers are correct
public final class ManualEvaluator
{
    // MARK: - Public Functions
    
    // This function checks if a user's answer matches any of the correct answers
    public static func evaluate(
        userAnswer: String,
        canonicalAnswers: [String],
        config: EvaluationConfig = EvaluationConfig()
    ) -> EvaluationResult
    {
        // Check if we have any answers to compare against
        if canonicalAnswers.isEmpty
        {
            return EvaluationResult(
                decision: .incorrect,
                score: 0.0,
                reasons: ["error:noValidCanonical"]
            )
        }

        // Clean up the user's answer
        let userAnswerCleaned = normalise(userAnswer)
        let (userWords, userLetterCombos) = tokensAndContentSet(userAnswerCleaned)

        // Start with a bad result
        var bestResultSoFar = EvaluationResult(
            decision: .incorrect,
            score: 0.0,
            reasons: ["error:noValidCanonical"]
        )

        // Try each correct answer
        for correctAnswer in canonicalAnswers
        {
            let thisResult = evaluateSingle(
                _userNormalised: userAnswerCleaned,
                _userTokens: userWords,
                _userContent: userLetterCombos,
                canonical: correctAnswer,
                config: config
            )

            // Keep the best result
            if thisResult.score > bestResultSoFar.score
            {
                bestResultSoFar = thisResult
            }
        }

        return bestResultSoFar
    }
    
    // This function lets other parts of the app clean up text the same way we do
    public static func publicNormalise(_ s: String) -> String
    {
        return normalise(s)
    }
    
    // MARK: - Loading Files
    
    // This function tries to load a text file from the app bundle
    // If it can't find the file, it uses the backup list instead
    private static func loadTextFile(
        _ filename: String,
        fallback: [String]
    ) -> [String]
    {
        // Try to find the file
        let filePath = Bundle.main.path(
            forResource: filename,
            ofType: "txt",
            inDirectory: "Utils/Semantic Similarity/Resources"
        )

        if filePath != nil
        {
            do
            {
                let fileContent = try String(contentsOfFile: filePath!, encoding: .utf8)

                // Split into lines
                let lines = fileContent.components(separatedBy: .newlines)

                // Clean up each line
                var result = [String]()
                for line in lines
                {
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty && !trimmed.hasPrefix("#")
                    {
                        result.append(trimmed)
                    }
                }

                return result
            }
            catch
            {
                // If reading fails, use fallback
                return fallback
            }
        }

        // File not found, use fallback
        return fallback
    }
    
    // This function loads a list of phrase replacements to make text more consistent
    private static func loadPhraseMaps() -> [(pattern: String, replacement: String)]
    {
        // Default phrases if file can't be loaded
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

        // Load from file or use backup
        let fileLines = loadTextFile(
            "phrase-maps",
            fallback: backupPhrases.map { "\($0.0) -> \($0.1)" }
        )

        // Process each line
        var result = [(pattern: String, replacement: String)]()
        for line in fileLines
        {
            let parts = line.components(separatedBy: " -> ")
            if parts.count == 2
            {
                result.append((pattern: parts[0], replacement: parts[1]))
            }
        }

        return result
    }
    
    // MARK: - Main Answer Checking Functions
    
    // This function handles cases where "faster" and "slower" mean the same thing in context
    private static func reconcilePolarity(
        _head: String,
        _canonPolarity: PolarityChecker.Polarity,
        _studPolarity: PolarityChecker.Polarity
    ) -> (PolarityChecker.Polarity, PolarityChecker.Polarity)
    {
        let _isTime = PolarityChecker.timeHeads.contains(_head)
        if _isTime
        {
            // time ↓ == speed ↑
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
    
    // core dice-based evaluation with greedy 1:1 clause matching and multi-head polarity checking
    private static func evaluateWithDice(
        _userNormalised: String,
        _userTokens: [String],
        _userContent: Set<String>,
        canonical: String,
        config: EvaluationConfig
    ) -> EvaluationResult
    {
        // Split both canonical and student into clauses
        let _canonicalClauses = splitClauses(canonical)
        let _studentClauses = splitClauses(_userNormalised)
        
        // Build score matrix for greedy 1:1 matching
        var _scoreMatrix: [[Double]] = Array(
            repeating: Array(
                repeating: 0.0, 
                count: _studentClauses.count
            ),
            count: _canonicalClauses.count
        )
        var _clauseMatches: [ClauseMatch] = []
        
        // Compute Dice scores for all canonical-student pairs
        for (_canonIdx, _canonClause) in _canonicalClauses.enumerated()
        {
            let _canonNormalised = normalise(_canonClause)
            let (_canonTokensRaw, _) = tokensAndContentSet(_canonNormalised)
            let _canonTokens = _canonTokensRaw
                .map(lemmatise)
                .filter { 
                    _keepTokens.contains($0) || 
                    !_stopwordsToRemove.contains($0) 
                }
            let _canonMultiset = StringMetric.buildMultiset(_canonTokens)
            
            for (_studIdx, _studClause) in _studentClauses.enumerated()
            {
                let _studNormalised = normalise(_studClause)
                let (_studTokensRaw, _) = tokensAndContentSet(_studNormalised)
                let _studTokens = _studTokensRaw
                    .map(lemmatise)
                    .filter { 
                        _keepTokens.contains($0) || 
                        !_stopwordsToRemove.contains($0) 
                    }
                let _studMultiset = StringMetric.buildMultiset(_studTokens)
                
                let _dice = StringMetric.diceCoefficient(
                    _canonMultiset, 
                    _studMultiset
                )
                _scoreMatrix[_canonIdx][_studIdx] = _dice
            }
        }
        
        // Greedy assignment: each canonical clause gets best available student clause
        // For asymmetric cases (1 student vs multiple canonicals), allow student clause reuse
        var _usedStudentClauses = Set<Int>()
        var _usedCanonicalClauses = Set<Int>()
        
        // Process each canonical clause to find its best match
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
        
        // Calculate overall score from clause matches
        let _totalScore = _clauseMatches.reduce(0.0) { $0 + $1.score }
        let _avgScore = _clauseMatches.isEmpty ? 0.0 : _totalScore / Double(_clauseMatches.count)
        
        // Determine decision based on thresholds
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
        
        // Build reasons array
        var _reasons: [String] = []
        _reasons.append("dice:\(String(format: "%.3f", _avgScore))")
        _reasons.append("clauses:\(_clauseMatches.count)/\(_canonicalClauses.count)")
        
        return EvaluationResult(
            decision: _decision,
            score: _avgScore,
            reasons: _reasons
        )
    }
    
    // MARK: - Checking One Answer
    
    // This function compares the user's answer to one correct answer
    private static func evaluateSingle(
        _userNormalised: String,
        _userTokens: [String],
        _userContent: Set<String>,
        canonical: String,
        config: EvaluationConfig
    ) -> EvaluationResult
    {
        // Clean the correct answer
        let correctAnswerCleaned = normalise(canonical)
        let (_, _) = tokensAndContentSet(correctAnswerCleaned)

        // Try the fancy method first
        if config.enableFallback
        {
            let advancedResult = evaluateWithDice(
                _userNormalised: _userNormalised,
                _userTokens: _userTokens,
                _userContent: _userContent,
                canonical: canonical,
                config: config
            )

            // If it worked, use that
            if advancedResult.decision != EvaluationResult.Decision.incorrect
            {
                return advancedResult
            }
        }

        // Otherwise use the simple method
        return evaluateSingleLegacy(
            _userNormalised: _userNormalised,
            _userTokens: _userTokens,
            _userContent: _userContent,
            canonical: canonical,
            config: config
        )
    }
    
    // Basic method for checking answers (backup method)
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
        
        // Safety check: antonym swap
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
        
        // Compute similarity components
        let _editSim = normalizedEditSimilarity(
            _userNormalised, 
            _canonicalNormalised, 
            config: config
        )
        let _tokenSimExact = tokenJaccardSimilarity(_userContent, _canonicalContent)
        let _tokenSimFuzzy = tokenJaccardFuzzy(_userContent, _canonicalContent)
        let _tokenSim = max(_tokenSimExact, _tokenSimFuzzy)
        let _charSim = trigramCosineSimilarity(_userNormalised, _canonicalNormalised)
        
        // Key phrase coverage
        let _coverage = keyPhraseCoverage(_userContent, _canonicalContent)
        
        // Negation trap check
        let _negationTrap = config.enableNegationTrap && 
            hasNegationTrap(_userNormalised, _canonicalNormalised)
        
        // Adaptive thresholds for short answers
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
        
        // Compute weighted composite score
        let _compositeScore = (_wEdit * _editSim) + 
            (_wToken * _tokenSim) + 
            (_wChar * _charSim) + 
            (_wCoverage * _coverage)
        
        // Determine decision with coverage gates
        let _decision: EvaluationResult.Decision
        let _reasons: [String]
        
        if _negationTrap
        {
            _decision = .incorrect
            _reasons = [
                "edit:\(String(format: "%.3f", _editSim))",
                "token:\(String(format: "%.3f", _tokenSim))",
                "char:\(String(format: "%.3f", _charSim))",
                "cov:\(String(format: "%.3f", _coverage))",
                "negTrap:yes"
            ]
        }
        else if _compositeScore >= _correctT
        {
            _decision = .correct
            _reasons = [
                "edit:\(String(format: "%.3f", _editSim))",
                "token:\(String(format: "%.3f", _tokenSim))",
                "char:\(String(format: "%.3f", _charSim))",
                "cov:\(String(format: "%.3f", _coverage))",
                "negTrap:no"
            ]
        }
        else if _compositeScore >= _softT && _coverage >= _minCovSoft
        {
            _decision = .correct
            _reasons = [
                "edit:\(String(format: "%.3f", _editSim))",
                "token:\(String(format: "%.3f", _tokenSim))",
                "char:\(String(format: "%.3f", _charSim))",
                "cov:\(String(format: "%.3f", _coverage))",
                "negTrap:no",
                "soft:yes"
            ]
        }
        else if _compositeScore >= _almostT && _coverage >= _minCovAlmost
        {
            _decision = .almost
            _reasons = [
                "edit:\(String(format: "%.3f", _editSim))",
                "token:\(String(format: "%.3f", _tokenSim))",
                "char:\(String(format: "%.3f", _charSim))",
                "cov:\(String(format: "%.3f", _coverage))",
                "negTrap:no"
            ]
        }
        else
        {
            _decision = .incorrect
            _reasons = [
                "edit:\(String(format: "%.3f", _editSim))",
                "token:\(String(format: "%.3f", _tokenSim))",
                "char:\(String(format: "%.3f", _charSim))",
                "cov:\(String(format: "%.3f", _coverage))",
                "negTrap:no"
            ]
        }
        
        return EvaluationResult(
            decision: _decision,
            score: _compositeScore,
            reasons: _reasons
        )
    }
    
    // MARK: - Text Cleaning Functions
    
    // This function cleans up text to make it easier to compare
    private static func normalise(_ s: String) -> String
    {
        // Make everything lowercase first
        var cleanedText = s.lowercased()

        // Load the phrase replacements
        let phraseReplacements = loadPhraseMaps()

        // Apply each replacement
        for replacement in phraseReplacements
        {
            cleanedText = cleanedText.replacingOccurrences(
                of: replacement.pattern,
                with: replacement.replacement,
                options: .regularExpression
            )
        }

        // Clean up whitespace
        cleanedText = cleanedText.trimmingCharacters(in: .whitespacesAndNewlines)
        cleanedText = cleanedText.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )

        return cleanedText
    }
    
    // This function breaks text into smaller parts using punctuation and connecting words
    private static func splitClauses(_ s: String) -> [String]
    {
        // Get the separators
        let separatorWords = loadTextFile(
            "clause-separators",
            fallback: [".", ";", ",", " and ", " or ", " but "]
        )

        // Start with the whole text
        var textParts = [s]

        // Split by each separator one by one
        for separator in separatorWords
        {
            var newParts = [String]()
            for part in textParts
            {
                newParts.append(contentsOf: part.components(separatedBy: separator))
            }
            textParts = newParts
        }

        // Clean up and remove empty parts
        var result = [String]()
        for part in textParts
        {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty
            {
                result.append(trimmed)
            }
        }

        return result
    }
    
    // This function breaks text into individual words and creates a set of unique words
    private static func tokensAndContentSet(_ s: String) -> ([String], Set<String>)
    {
        // Split into words
        let words = s.components(separatedBy: .whitespacesAndNewlines)

        // Clean up each word
        var cleanedWords = [String]()
        for word in words
        {
            let cleaned = word.trimmingCharacters(in: .punctuationCharacters)
            if !cleaned.isEmpty
            {
                cleanedWords.append(cleaned)
            }
        }

        // Create unique word set
        var uniqueWords = Set<String>()
        for word in cleanedWords
        {
            uniqueWords.insert(lemmatise(word))
        }

        return (cleanedWords, uniqueWords)
    }
    
    // This function converts words to their basic form (like "running" -> "run")
    private static func lemmatise(_ word: String) -> String
    {
        var wordLowercase = word.lowercased()

        // Simple rules for basic forms
        if wordLowercase.hasSuffix("ing")
        {
            // Remove "ing" - running -> run
            wordLowercase = String(wordLowercase.dropLast(3))
        }
        else if wordLowercase.hasSuffix("ed")
        {
            // Remove "ed" - walked -> walk
            wordLowercase = String(wordLowercase.dropLast(2))
        }
        else if wordLowercase.hasSuffix("s") && wordLowercase.count > 3
        {
            // Remove "s" from plural - cats -> cat
            wordLowercase = String(wordLowercase.dropLast(1))
        }

        return wordLowercase
    }
    
    // MARK: - Similarity Calculation Functions
    
    // This function calculates how similar two sets of words are
    private static func tokenJaccardSimilarity(
        _ a: Set<String>,
        _ b: Set<String>
    ) -> Double
    {
        // Find words that are in both sets
        let wordsInBoth = a.intersection(b)

        // Find all unique words from both sets
        let allWords = a.union(b)

        // Calculate similarity
        if allWords.isEmpty
        {
            return 0.0
        }

        return Double(wordsInBoth.count) / Double(allWords.count)
    }
    
    // This function calculates similarity but allows for slight spelling differences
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
    
    // calculates normalised edit similarity
    private static func normalizedEditSimilarity(
        _ a: String, 
        _ b: String, 
        config: EvaluationConfig
    ) -> Double
    {
        let _maxLength = max(a.count, b.count)
        if _maxLength == 0 { return 1.0 }
        
        let _editDistance = levenshteinDistance(a, b)
        return 1.0 - (Double(_editDistance) / Double(_maxLength))
    }
    
    // calculates levenshtein distance between two strings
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
        
        for _i in 1..._m
        {
            for _j in 1..._n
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
    
    // calculates trigram cosine similarity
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
    
    // builds trigram frequency map
    private static func buildTrigramFrequency(_ s: String) -> [String: Int]
    {
        var _frequencies: [String: Int] = [:]
        let _chars = Array(s.lowercased())
        
        // Need at least 3 characters to form trigrams
        guard _chars.count >= 3 else {
            return _frequencies
        }
        
        for _i in 0..<(_chars.count - 2)
        {
            let _trigram = String(_chars[_i..<(_i + 3)])
            _frequencies[_trigram, default: 0] += 1
        }
        
        return _frequencies
    }
    
    // calculates key phrase coverage
    private static func keyPhraseCoverage(
        _ user: Set<String>, 
        _ canonical: Set<String>
    ) -> Double
    {
        let _intersection = user.intersection(canonical)
        return canonical.isEmpty ? 1.0 : Double(_intersection.count) / Double(canonical.count)
    }
    
    // checks for negation trap
    private static func hasNegationTrap(_ user: String, _ canonical: String) -> Bool
    {
        let _negationWords = loadTextFile(
            "negation-words", 
            fallback: ["not", "no", "never", "none", "nothing", "nowhere", "nobody"]
        )
        
        let _userHasNegation = _negationWords.contains { user.contains($0) }
        let _canonicalHasNegation = _negationWords.contains { canonical.contains($0) }
        
        return _userHasNegation != _canonicalHasNegation
    }
    
    // checks for antonym swap in scoped context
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
            guard _parts.count == 2 else { continue }
            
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

// MARK: - Supporting Types

/// Represents a clause match in dice evaluation
private struct ClauseMatch
{
    let canonicalIndex: Int
    let studentIndex: Int
    let score: Double
}

/// String metric utilities
private struct StringMetric
{
    // builds multiset from tokens
    static func buildMultiset(_ tokens: [String]) -> [String: Int]
    {
        var _multiset: [String: Int] = [:]
        for _token in tokens
        {
            _multiset[_token, default: 0] += 1
        }
        return _multiset
    }
    
    // calculates dice coefficient between multisets
    static func diceCoefficient(_ a: [String: Int], _ b: [String: Int]) -> Double
    {
        let _intersection = Set(a.keys).intersection(Set(b.keys))
        let _intersectionCount = _intersection.reduce(0) { 
            $0 + min(a[$1] ?? 0, b[$1] ?? 0) 
        }
        let _totalCount = a.values.reduce(0, +) + b.values.reduce(0, +)
        
        return _totalCount == 0 ? 0.0 : (2.0 * Double(_intersectionCount)) / Double(_totalCount)
    }
}

/// Polarity checker for time/speed equivalence
private struct PolarityChecker
{
    enum Polarity
    {
        case up, down, neutral
    }
    
    static let timeHeads = ["time", "duration", "period", "interval"]
}

// MARK: - Global Constants

private let _keepTokens = Set([
    "algorithm", "data", "structure", "time", "space", "complexity", 
    "efficiency", "performance", "optimization", "sorting", "searching"
])

private let _stopwordsToRemove = Set([
    "the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for", 
    "of", "with", "by", "is", "are", "was", "were", "be", "been", "being"
])
