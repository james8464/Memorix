import XCTest
@testable import Memorix

/// Unit tests for SmartAnswerMatcher
///
/// Tests cover:
/// - Simple typos (insertion, deletion, substitution, transposition)
/// - Word-order permutations
/// - Plural/tense variations
/// - Diacritics & punctuation differences
/// - Negation trap
/// - Numeric/unit spacing
/// - Short answer edge cases
/// - Performance validation
final class SmartAnswerMatcherTests: XCTestCase {
    
    // MARK: - Basic Exact Matches
    
    func testExactMatch() {
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondria",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Exact match should be correct")
        XCTAssertGreaterThanOrEqual(result.score, 0.85, "Exact match should have high score")
    }
    
    func testCaseInsensitiveMatch() {
        let result = SmartAnswerMatcher.evaluate(
            user: "MITOCHONDRIA",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Case should not matter")
    }
    
    func testWhitespaceVariations() {
        let result = SmartAnswerMatcher.evaluate(
            user: "  mitochondria  ",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Leading/trailing whitespace should be ignored")
    }
    
    // MARK: - Typo Tolerance
    
    func testSingleCharacterSubstitution() {
        // "mitochondria" → "mitochondraa" (1 substitution)
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondraa",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Single typo should not be incorrect")
        XCTAssertTrue(result.decision == .correct || result.decision == .almost)
    }
    
    func testSingleCharacterDeletion() {
        // "mitochondria" → "mitochondia" (1 deletion)
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondia",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Single deletion should not be incorrect")
    }
    
    func testSingleCharacterInsertion() {
        // "mitochondria" → "mitochondriaa" (1 insertion)
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondriaa",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Single insertion should not be incorrect")
    }
    
    func testAdjacentTransposition() {
        // "mitochondria" → "mitohcondria" (ch → hc transposition)
        let result = SmartAnswerMatcher.evaluate(
            user: "mitohcondria",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Adjacent transposition should not be incorrect")
    }
    
    // MARK: - Word Order & Paraphrase
    
    func testWordOrderPermutation() {
        let result = SmartAnswerMatcher.evaluate(
            user: "respiration in the cell",
            canonicals: ["cell respiration"]
        )
        
        // Should be at least "almost" due to high token overlap
        XCTAssertNotEqual(result.decision, .incorrect, "Word order changes should be tolerated")
    }
    
    func testFunctionalEquivalence() {
        let result = SmartAnswerMatcher.evaluate(
            user: "powerhouse of the cell",
            canonicals: ["cell powerhouse"]
        )
        
        // Should score high due to token overlap
        XCTAssertNotEqual(result.decision, .incorrect)
    }
    
    // MARK: - Morphological Variations
    
    func testPluralSingularVariation() {
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondrion",
            canonicals: ["mitochondria"]
        )
        
        // Lemmatizer should handle singular/plural
        XCTAssertNotEqual(result.decision, .incorrect, "Plural/singular should be handled")
    }
    
    func testVerbTenseVariation() {
        let result = SmartAnswerMatcher.evaluate(
            user: "the cell produces energy",
            canonicals: ["the cell producing energy"]
        )
        
        // Lemmatizer should handle tense differences
        XCTAssertNotEqual(result.decision, .incorrect, "Verb tense should be handled")
    }
    
    // MARK: - Diacritics & Punctuation
    
    func testDiacriticsFolding() {
        let result = SmartAnswerMatcher.evaluate(
            user: "résumé",
            canonicals: ["resume"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Diacritics should be folded")
    }
    
    func testPunctuationRemoval() {
        let result = SmartAnswerMatcher.evaluate(
            user: "cell's respiration!",
            canonicals: ["cell respiration"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Punctuation should be removed")
    }
    
    func testHyphensAndDashes() {
        let result = SmartAnswerMatcher.evaluate(
            user: "electron-transport chain",
            canonicals: ["electron transport chain"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Hyphens should be normalized")
    }
    
    // MARK: - Numeric & Unit Spacing
    
    func testNumericSpacingNormalization() {
        let result = SmartAnswerMatcher.evaluate(
            user: "5cm",
            canonicals: ["5 cm"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Numeric spacing should be normalized")
    }
    
    func testPercentageSpacing() {
        let result = SmartAnswerMatcher.evaluate(
            user: "50%",
            canonicals: ["50 %"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Percentage spacing should be normalized")
    }
    
    // MARK: - Negation Trap
    
    func testNegationTrap() {
        let result = SmartAnswerMatcher.evaluate(
            user: "not oxidation",
            canonicals: ["oxidation"]
        )
        
        XCTAssertEqual(result.decision, .incorrect, "Negation trap should fail the answer")
    }
    
    func testDoubleNegation() {
        // If canonical has negation, user can also have negation
        let result = SmartAnswerMatcher.evaluate(
            user: "not reduction",
            canonicals: ["not oxidation"]
        )
        
        // Should not trigger negation trap (canonical has negation)
        XCTAssertNotEqual(result.decision, .incorrect)
    }
    
    func testNegationFarFromKeyTerm() {
        // "not" is far from key terms, should not trigger trap
        let result = SmartAnswerMatcher.evaluate(
            user: "oxidation is important not something else",
            canonicals: ["oxidation"]
        )
        
        // Should pass or be almost (negation is far from key term)
        XCTAssertNotEqual(result.decision, .incorrect)
    }
    
    // MARK: - Antonym Detection
    
    func testAntonymSwap() {
        let result = SmartAnswerMatcher.evaluate(
            user: "decrease",
            canonicals: ["increase"]
        )
        
        XCTAssertEqual(result.decision, .incorrect, "Antonym swap should fail")
    }
    
    func testAntonymInContext() {
        let result = SmartAnswerMatcher.evaluate(
            user: "acid base balance",
            canonicals: ["acid"]
        )
        
        // Should fail because "base" is antonym of "acid"
        XCTAssertEqual(result.decision, .incorrect, "Antonym in context should fail")
    }
    
    // MARK: - Multiple Canonicals (Aliases)
    
    func testMultipleCanonicals() {
        let result = SmartAnswerMatcher.evaluate(
            user: "powerhouse",
            canonicals: ["mitochondria", "powerhouse", "cellular respiration organelle"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Should match any canonical")
    }
    
    func testAliasMatchWithTypo() {
        let result = SmartAnswerMatcher.evaluate(
            user: "powerhause",  // typo in alias
            canonicals: ["mitochondria", "powerhouse"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Typo in alias should still work")
    }
    
    // MARK: - Short Answers
    
    func testVeryShortAnswer() {
        let result = SmartAnswerMatcher.evaluate(
            user: "DNA",
            canonicals: ["DNA"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Short exact match should work")
    }
    
    func testShortAnswerWithTypo() {
        let result = SmartAnswerMatcher.evaluate(
            user: "DNa",
            canonicals: ["DNA"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Case differences should be ignored")
    }
    
    func testSingleCharacterAnswer() {
        let result = SmartAnswerMatcher.evaluate(
            user: "x",
            canonicals: ["x"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Single character exact match")
    }
    
    // MARK: - Empty & Invalid Inputs
    
    func testEmptyUserInput() {
        let result = SmartAnswerMatcher.evaluate(
            user: "",
            canonicals: ["answer"]
        )
        
        XCTAssertEqual(result.decision, .incorrect, "Empty user input should be incorrect")
    }
    
    func testEmptyCanonicals() {
        let result = SmartAnswerMatcher.evaluate(
            user: "answer",
            canonicals: []
        )
        
        XCTAssertEqual(result.decision, .incorrect, "Empty canonicals should be incorrect")
    }
    
    func testWhitespaceOnlyInput() {
        let result = SmartAnswerMatcher.evaluate(
            user: "   ",
            canonicals: ["answer"]
        )
        
        XCTAssertEqual(result.decision, .incorrect, "Whitespace-only input should be incorrect")
    }
    
    // MARK: - Complex Real-World Examples
    
    func testBiologyExample() {
        let result = SmartAnswerMatcher.evaluate(
            user: "The mitochondria is the powerhouse of cells",
            canonicals: ["mitochondria are the powerhouse of the cell"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Real-world biology answer")
    }
    
    func testChemistryExample() {
        let result = SmartAnswerMatcher.evaluate(
            user: "H2O is water",
            canonicals: ["water is H2O"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Chemistry answer with word order")
    }
    
    func testMathExample() {
        let result = SmartAnswerMatcher.evaluate(
            user: "the sum of angles in triangle is 180 degrees",
            canonicals: ["triangle angles sum to 180 degrees"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Math answer with paraphrase")
    }
    
    // MARK: - Stopwords Handling
    
    func testStopwordDifferences() {
        let result = SmartAnswerMatcher.evaluate(
            user: "respiration of the cell",
            canonicals: ["cell respiration"]
        )
        
        // Stopwords "of", "the" should be ignored
        XCTAssertNotEqual(result.decision, .incorrect, "Stopword differences should be tolerated")
    }
    
    // MARK: - Coverage Gating
    
    func testLowCoverageRejection() {
        // User answer has almost no overlap with canonical
        let result = SmartAnswerMatcher.evaluate(
            user: "completely wrong answer",
            canonicals: ["mitochondria powerhouse respiration"]
        )
        
        XCTAssertEqual(result.decision, .incorrect, "Low coverage should be rejected")
    }
    
    func testPartialCoverage() {
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondria structure",
            canonicals: ["mitochondria powerhouse respiration"]
        )
        
        // Has "mitochondria" but missing other key terms
        // Should be "almost" or "incorrect" depending on thresholds
        XCTAssertTrue(result.decision == .almost || result.decision == .incorrect)
    }
    
    // MARK: - Performance
    
    func testPerformanceShortString() {
        let start = Date()
        
        for _ in 0..<100 {
            _ = SmartAnswerMatcher.evaluate(
                user: "mitochondria",
                canonicals: ["mitochondria"]
            )
        }
        
        let elapsed = Date().timeIntervalSince(start)
        let avgTime = elapsed / 100.0 * 1000.0  // ms per evaluation
        
        XCTAssertLessThan(avgTime, 2.0, "Average evaluation should be < 2ms for short strings")
        print("Performance (short): \(String(format: "%.3f", avgTime))ms per evaluation")
    }
    
    func testPerformanceMediumString() {
        let start = Date()
        let user = "The mitochondria are the powerhouse of the cell and produce energy through cellular respiration"
        let canonical = "mitochondria powerhouse cell produces energy cellular respiration"
        
        for _ in 0..<100 {
            _ = SmartAnswerMatcher.evaluate(
                user: user,
                canonicals: [canonical]
            )
        }
        
        let elapsed = Date().timeIntervalSince(start)
        let avgTime = elapsed / 100.0 * 1000.0
        
        XCTAssertLessThan(avgTime, 5.0, "Average evaluation should be < 5ms for medium strings")
        print("Performance (medium): \(String(format: "%.3f", avgTime))ms per evaluation")
    }
    
    // MARK: - Configuration Testing
    
    func testCustomConfig() {
        // Very strict config
        var config = MatchConfig()
        config.correctThreshold = 0.95
        config.almostThreshold = 0.85
        
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondraa",  // typo
            canonicals: ["mitochondria"],
            config: config
        )
        
        // With strict threshold, small typo might not pass as "correct"
        XCTAssertTrue(result.score > 0.7, "Should still have decent score")
    }
    
    func testDisableNegationTrap() {
        var config = MatchConfig()
        config.enableNegationTrap = false
        
        let result = SmartAnswerMatcher.evaluate(
            user: "not oxidation",
            canonicals: ["oxidation"],
            config: config
        )
        
        // With negation trap disabled, should not auto-fail
        XCTAssertNotEqual(result.decision, .incorrect)
    }
    
    // MARK: - Reasons Debugging
    
    func testReasonsArrayPopulated() {
        let result = SmartAnswerMatcher.evaluate(
            user: "mitochondria",
            canonicals: ["mitochondria"]
        )
        
        XCTAssertFalse(result.reasons.isEmpty, "Reasons array should be populated")
        XCTAssertTrue(result.reasons.contains { $0.hasPrefix("edit:") }, "Should have edit score")
        XCTAssertTrue(result.reasons.contains { $0.hasPrefix("token:") }, "Should have token score")
        XCTAssertTrue(result.reasons.contains { $0.hasPrefix("char:") }, "Should have char score")
        XCTAssertTrue(result.reasons.contains { $0.hasPrefix("cov:") }, "Should have coverage score")
    }
    
    // MARK: - Edge Cases
    
    func testUnicodeCharacters() {
        let result = SmartAnswerMatcher.evaluate(
            user: "café résumé naïve",
            canonicals: ["cafe resume naive"]
        )
        
        XCTAssertNotEqual(result.decision, .incorrect, "Unicode should be normalized")
    }
    
    func testNumbersInText() {
        let result = SmartAnswerMatcher.evaluate(
            user: "ATP produces 38 molecules",
            canonicals: ["ATP produces 38 molecules"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Numbers should be preserved")
    }
    
    func testMixedCaseAcronyms() {
        let result = SmartAnswerMatcher.evaluate(
            user: "dna",
            canonicals: ["DNA"]
        )
        
        XCTAssertEqual(result.decision, .correct, "Case-insensitive for acronyms")
    }
}


