import Foundation

// MARK: - Rule Protocols & Results

public protocol PasswordRule {
    /// Human-readable name of the rule
    var name: String { get }
    /// Point value awarded when this rule passes
    var weight: Int { get }
    /// Validates a password and returns a result
    func validate(_ password: String) -> PasswordRuleResult
}

public struct PasswordRuleResult {
    public let ruleName: String
    public let passed: Bool
    public let weight: Int
    /// Feedback shown if the rule fails (nil if passed)
    public let message: String?
}

public struct PasswordValidationResult {
    public let score: Int
    public let maxScore: Int
    public let passed: Bool
    public let failedMessages: [String]
    /// Optional per-rule details (rule name -> passed)
    public let details: [String: Bool]
}

// MARK: - Concrete Rules

public struct LengthRule: PasswordRule {
    public let name = "Minimum Length"
    public let weight: Int
    private let minLength: Int

    public init(minLength: Int = 12, weight: Int = 2) {
        self.minLength = minLength
        self.weight = weight
    }

    public func validate(_ password: String) -> PasswordRuleResult {
        let pass = password.count >= minLength
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Use at least \(minLength) characters."
        )
    }
}

public struct UppercaseRule: PasswordRule {
    public let name = "Uppercase Letter"
    public let weight: Int

    public init(weight: Int = 1) { self.weight = weight }

    public func validate(_ password: String) -> PasswordRuleResult {
        let pass = password.unicodeScalars.contains { CharacterSet.uppercaseLetters.contains($0) }
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Add at least one uppercase letter (A–Z)."
        )
    }
}

public struct LowercaseRule: PasswordRule {
    public let name = "Lowercase Letter"
    public let weight: Int

    public init(weight: Int = 1) { self.weight = weight }

    public func validate(_ password: String) -> PasswordRuleResult {
        let pass = password.unicodeScalars.contains { CharacterSet.lowercaseLetters.contains($0) }
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Add at least one lowercase letter (a–z)."
        )
    }
}

public struct DigitRule: PasswordRule {
    public let name = "Digit"
    public let weight: Int

    public init(weight: Int = 1) { self.weight = weight }

    public func validate(_ password: String) -> PasswordRuleResult {
        let pass = password.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Add at least one number (0–9)."
        )
    }
}

public struct SpecialCharacterRule: PasswordRule {
    public let name = "Special Character"
    public let weight: Int

    private let specials = CharacterSet.punctuationCharacters
        .union(.symbols)
        .union(CharacterSet(charactersIn: "_")) // allow underscore

    public init(weight: Int = 1) { self.weight = weight }

    public func validate(_ password: String) -> PasswordRuleResult {
        let pass = password.unicodeScalars.contains { specials.contains($0) }
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Add at least one special character (e.g. !@#$%)."
        )
    }
}

public struct DictionaryRule: PasswordRule {
    public let name = "Common Password Check"
    public let weight: Int
    private let weakPasswords: Set<String>

    public init(commonList: Set<String>? = nil, weight: Int = 3) {
        self.weight = weight
        // A small built-in list; can be extended or loaded from a file as needed.
        let defaults: Set<String> = [
            "password", "123456", "123456789", "qwerty", "abc123",
            "111111", "123123", "letmein", "welcome", "iloveyou",
            "admin", "monkey", "dragon", "baseball", "football",
            "princess", "sunshine", "login", "starwars", "hello",
            "freedom", "whatever", "qazwsx", "trustno1"
        ]
        self.weakPasswords = commonList ?? defaults
    }

    public func validate(_ password: String) -> PasswordRuleResult {
        let lowered = password.lowercased()
        let pass = !weakPasswords.contains(lowered)
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Avoid common passwords (easily guessable)."
        )
    }
}

public struct EntropyRule: PasswordRule {
    public let name = "Entropy Threshold"
    public let weight: Int
    private let minBits: Double

    public init(minBits: Double = 28.0, weight: Int = 3) {
        self.minBits = minBits
        self.weight = weight
    }

    public func validate(_ password: String) -> PasswordRuleResult {
        let bits = Self.shannonEntropyBits(password)
        let pass = bits >= minBits
        let formatted = String(format: "%.1f", bits)
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Increase randomness/length (entropy \(formatted) < \(Int(minBits)) bits)."
        )
    }

    private static func shannonEntropyBits(_ s: String) -> Double {
        guard !s.isEmpty else { return 0 }
        var counts: [Character: Int] = [:]
        for ch in s { counts[ch, default: 0] += 1 }
        let n = Double(s.count)
        var H: Double = 0
        for c in counts.values {
            let p = Double(c) / n
            H -= p * log2(p)
        }
        // Total bits ~ per-symbol entropy * length
        return H * n
    }
}

public struct RepeatedSequenceRule: PasswordRule {
    public let name = "Repeated Sequences"
    public let weight: Int

    public init(weight: Int = 2) { self.weight = weight }

    public func validate(_ password: String) -> PasswordRuleResult {
        let pass = !(hasTripleRepeat(password) || hasRepeatedSubstring(password))
        return PasswordRuleResult(
            ruleName: name,
            passed: pass,
            weight: weight,
            message: pass ? nil : "Avoid repeated characters or sequences (e.g., aaa, abcabc)."
        )
    }

    private func hasTripleRepeat(_ s: String) -> Bool {
        guard s.count >= 3 else { return false }
        var last: Character? = nil
        var streak = 0
        for ch in s {
            if ch == last {
                streak += 1
                if streak >= 2 { // means 3 in a row total
                    return true
                }
            } else {
                streak = 0
                last = ch
            }
        }
        return false
    }

    private func hasRepeatedSubstring(_ s: String) -> Bool {
        let arr = Array(s)
        let n = arr.count
        guard n >= 4 else { return false }
        // Check small patterns repeated consecutively (length 2..4)
        for len in 2...4 {
            var i = 0
            while i + 2*len <= n {
                let a = arr[i..<(i+len)]
                let b = arr[(i+len)..<(i+2*len)]
                if a.elementsEqual(b) {
                    return true
                }
                i += 1
            }
        }
        return false
    }
}

// MARK: - Main Validator

public final class PasswordValidator {
    private let rules: [PasswordRule]
    private(set) var lastResult: PasswordValidationResult?

    /// Minimum score required to be considered a pass. If `requireAllRules` is true, this is ignored.
    public var minimumScore: Int
    /// If true, all rules must pass to be considered valid.
    public var requireAllRules: Bool

    public init(rules: [PasswordRule]? = nil, minimumScore: Int = 10, requireAllRules: Bool = true) {
        self.rules = rules ?? [
            LengthRule(minLength: 12, weight: 2),
            UppercaseRule(weight: 1),
            LowercaseRule(weight: 1),
            DigitRule(weight: 1),
            SpecialCharacterRule(weight: 1),
            DictionaryRule(weight: 3),
            EntropyRule(minBits: 28.0, weight: 3),
            RepeatedSequenceRule(weight: 2)
        ]
        self.minimumScore = minimumScore
        self.requireAllRules = requireAllRules
    }

    /// Runs validation across all rules and returns a score and feedback.
    @discardableResult
    public func validate(password: String) -> PasswordValidationResult {
        let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            let maxScore = rules.reduce(0) { $0 + $1.weight }
            let aggregate = PasswordValidationResult(
                score: 0,
                maxScore: maxScore,
                passed: false,
                failedMessages: [],
                details: [:]
            )
            self.lastResult = aggregate
            return aggregate
        }
        let results = rules.map { $0.validate(password) }
        let score = results.filter { $0.passed }.reduce(0) { $0 + $1.weight }
        let maxScore = rules.reduce(0) { $0 + $1.weight }
        let failed = results.compactMap { $0.passed ? nil : ($0.message ?? $0.ruleName) }
        let details = Dictionary(uniqueKeysWithValues: results.map { ($0.ruleName, $0.passed) })

        let passed: Bool
        if requireAllRules {
            passed = failed.isEmpty
        } else {
            passed = score >= minimumScore
        }

        let aggregate = PasswordValidationResult(
            score: score,
            maxScore: maxScore,
            passed: passed,
            failedMessages: failed,
            details: details
        )
        self.lastResult = aggregate
        return aggregate
    }

    // MARK: - Getters (OOP-style accessors)

    /// Returns the validator's last computed result (if any)
    public func getLastResult() -> PasswordValidationResult? { lastResult }

    /// Returns the maximum possible score across all rules
    public func getMaxScore() -> Int { rules.reduce(0) { $0 + $1.weight } }

    /// Returns the list of rules (read-only)
    public func getRules() -> [PasswordRule] { rules }
}
