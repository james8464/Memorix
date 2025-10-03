import Foundation

// MARK: - Rule Protocols & Results

public protocol PasswordRule {
    /// Human-readable name of the rule
    var name: String { get }
    var weight: Int { get }
    func validate(_ password: String) -> PasswordRuleResult
}

public struct PasswordRuleResult {
    public let ruleName: String
    public let passed: Bool
    public let weight: Int
    public let message: String?
}

public struct PasswordValidationResult {
    public let score: Int
    public let maxScore: Int
    public let passed: Bool
    public let failedMessages: [String]
    public let details: [String: Bool]
}


// main requirements
public struct Length: PasswordRule {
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

public struct Uppercase: PasswordRule {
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

public struct Lowercase: PasswordRule {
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

public struct Digits: PasswordRule {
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

public struct SpecialCharacters: PasswordRule {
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

public struct IsCommon: PasswordRule {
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

public struct Entropy: PasswordRule {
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

public struct RepeatedSequences: PasswordRule {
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

    public var minimumScore: Int
    public var requireAllRules: Bool

    public init(rules: [PasswordRule]? = nil, minimumScore: Int = 10, requireAllRules: Bool = true) {
        self.rules = rules ?? [
            Length(minLength: 12, weight: 2),
            Uppercase(weight: 1),
            Lowercase(weight: 1),
            Digits(weight: 1),
            SpecialCharacters(weight: 1),
            IsCommon(weight: 3),
            Entropy(minBits: 28.0, weight: 3),
            RepeatedSequences(weight: 2)
        ]
        self.minimumScore = minimumScore
        self.requireAllRules = requireAllRules
    }

    @discardableResult // prevents compiler warning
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

    // MARK: - Getters
    public func getLastResult() -> PasswordValidationResult?
    {
        lastResult
    }
    
    public func getMaxScore() -> Int { rules.reduce(0) { $0 + $1.weight } }
    public func getRules() -> [PasswordRule]
    {
        rules
    }
}
