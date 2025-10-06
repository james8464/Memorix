import Foundation

// MARK: - Rule Protocols & Results

public protocol PasswordRule
{
    /// Human-readable name of the rule
    var name: String { get }
    var weight: Int { get }
    func validate(_ password: String) -> PasswordRuleResult
}

public struct PasswordRuleResult
{
    public let ruleName: String
    public let passed: Bool
    public let weight: Int
    public let message: String?
}

public struct PasswordValidationResult
{
    public let score: Int
    public let maxScore: Int
    public let passed: Bool
    public let failedMessages: [String]
    public let details: [String: Bool]
}

// main requirements
public struct Length: PasswordRule
{
    public let name = "Minimum Length"
    public let weight: Int
    private let _minLength: Int

    public init(minLength: Int = 12, weight: Int = 2)
    {
        self._minLength = minLength
        self.weight = weight
    }

    // checks the password meets the minimum length requirement
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _pass = password.count >= _minLength
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Use at least \(_minLength) characters."
        )
    }
}

public struct Uppercase: PasswordRule
{
    public let name = "Uppercase Letter"
    public let weight: Int

    public init(weight: Int = 1)
    {
        self.weight = weight
    }

    // checks the password contains at least one uppercase letter
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _pass = password.unicodeScalars.contains
        {
            CharacterSet.uppercaseLetters.contains($0)
        }
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Add at least one uppercase letter (A–Z)."
        )
    }
}

public struct Lowercase: PasswordRule
{
    public let name = "Lowercase Letter"
    public let weight: Int

    public init(weight: Int = 1)
    {
        self.weight = weight
    }

    // checks the password contains at least one lowercase letter
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _pass = password.unicodeScalars.contains
        {
            CharacterSet.lowercaseLetters.contains($0)
        }
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Add at least one lowercase letter (a–z)."
        )
    }
}

public struct Digits: PasswordRule
{
    public let name = "Digit"
    public let weight: Int

    public init(weight: Int = 1)
    {
        self.weight = weight
    }

    // checks the password contains at least one digit
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _pass = password.unicodeScalars.contains
        {
            CharacterSet.decimalDigits.contains($0)
        }
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Add at least one number (0–9)."
        )
    }
}

public struct SpecialCharacters: PasswordRule
{
    public let name = "Special Character"
    public let weight: Int

    private let _specials = CharacterSet.punctuationCharacters
        .union(.symbols)
        .union(CharacterSet(charactersIn: "_"))

    public init(weight: Int = 1)
    {
        self.weight = weight
    }

    // checks the password contains at least one special character
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _pass = password.unicodeScalars.contains
        {
            _specials.contains($0)
        }
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Add at least one special character (e.g. !@#$%)."
        )
    }
}

public struct IsCommon: PasswordRule
{
    public let name = "Common Password Check"
    public let weight: Int
    private let _weakPasswords: Set<String>

    public init(commonList: Set<String>? = nil, weight: Int = 3)
    {
        self.weight = weight
        let _defaults: Set<String> =
        [
            "password", "123456", "123456789", "qwerty", "abc123",
            "111111", "123123", "letmein", "welcome", "iloveyou",
            "admin", "monkey", "dragon", "baseball", "football",
            "princess", "sunshine", "login", "starwars", "hello",
            "freedom", "whatever", "qazwsx", "trustno1"
        ]
        self._weakPasswords = commonList ?? _defaults
    }

    // checks the password is not in a list of common weak passwords
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _lowered = password.lowercased()
        let _pass = !_weakPasswords.contains(_lowered)
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Avoid common passwords (easily guessable)."
        )
    }
}

public struct Entropy: PasswordRule
{
    public let name = "Entropy Threshold"
    public let weight: Int
    private let _minBits: Double

    public init(minBits: Double = 28.0, weight: Int = 3)
    {
        self._minBits = minBits
        self.weight = weight
    }

    // estimates entropy and checks it meets the minimum threshold
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _bits = Self.shannonEntropyBits(password)
        let _pass = _bits >= _minBits
        let _formatted = String(format: "%.1f", _bits)
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Increase randomness/length (entropy \(_formatted) < \(Int(_minBits)) bits)."
        )
    }

    // computes an estimate of shannon entropy measured in bits
    private static func shannonEntropyBits(_ s: String) -> Double
    {
        guard !s.isEmpty else { return 0 }
        var _counts: [Character: Int] = [:]
        for _ch in s
        {
            _counts[_ch, default: 0] += 1
        }
        let _n = Double(s.count)
        var _h: Double = 0
        for _c in _counts.values
        {
            let _p = Double(_c) / _n
            _h -= _p * log2(_p)
        }
        return _h * _n
    }
}

public struct RepeatedSequences: PasswordRule
{
    public let name = "Repeated Sequences"
    public let weight: Int

    public init(weight: Int = 2)
    {
        self.weight = weight
    }

    // checks the password avoids repeated characters or simple sequences
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _pass = !(hasTripleRepeat(password) || hasRepeatedSubstring(password))
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _pass ? nil : "Avoid repeated characters or sequences (e.g., aaa, abcabc)."
        )
    }

    // detects three identical characters in a row
    private func hasTripleRepeat(_ s: String) -> Bool
    {
        guard s.count >= 3 else { return false }
        var _last: Character? = nil
        var _streak = 0
        for _ch in s
        {
            if _ch == _last
            {
                _streak += 1
                if _streak >= 2
                {
                    return true
                }
            }
            else
            {
                _streak = 0
                _last = _ch
            }
        }
        return false
    }

    // detects short repeated substrings such as abab or abcdabcd
    private func hasRepeatedSubstring(_ s: String) -> Bool
    {
        let _arr = Array(s)
        let _n = _arr.count
        guard _n >= 4 else { return false }
        for _len in 2...4
        {
            var _i = 0
            while _i + 2 * _len <= _n
            {
                let _a = _arr[_i..<( _i + _len)]
                let _b = _arr[(_i + _len)..<(_i + 2 * _len)]
                if _a.elementsEqual(_b)
                {
                    return true
                }
                _i += 1
            }
        }
        return false
    }
}

// MARK: - Main Validator

public final class PasswordValidator
{
    private let _rules: [PasswordRule]
    private(set) var lastResult: PasswordValidationResult?

    public var minimumScore: Int
    public var requireAllRules: Bool

    public init(
        rules: [PasswordRule]? = nil,
        minimumScore: Int = 10,
        requireAllRules: Bool = true
    )
    {
        self._rules = rules ??
        [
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

    // validates a password against all rules and aggregates a score
    @discardableResult
    public func validate(password: String) -> PasswordValidationResult
    {
        let _trimmed = password
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if _trimmed.isEmpty
        {
            let _maxScore = _rules.reduce(0)
            {
                $0 + $1.weight
            }
            let _aggregate = PasswordValidationResult(
                score: 0,
                maxScore: _maxScore,
                passed: false,
                failedMessages: [],
                details: [:]
            )
            self.lastResult = _aggregate
            return _aggregate
        }

        let _results = _rules.map
        {
            $0.validate(password)
        }
        let _score = _results.filter
        {
            $0.passed
        }
        .reduce(0)
        {
            $0 + $1.weight
        }
        let _maxScore = _rules.reduce(0)
        {
            $0 + $1.weight
        }
        let _failed = _results.compactMap
        {
            $0.passed ? nil : ($0.message ?? $0.ruleName)
        }
        let _details = Dictionary(
            uniqueKeysWithValues: _results.map
            {
                ($0.ruleName, $0.passed)
            }
        )

        let _passed: Bool
        if requireAllRules
        {
            _passed = _failed.isEmpty
        }
        else
        {
            _passed = _score >= minimumScore
        }

        let _aggregate = PasswordValidationResult(
            score: _score,
            maxScore: _maxScore,
            passed: _passed,
            failedMessages: _failed,
            details: _details
        )
        self.lastResult = _aggregate
        return _aggregate
    }

    // returns the last validation result if available
    public func getLastResult() -> PasswordValidationResult?
    {
        lastResult
    }

    // returns the maximum achievable score across all rules
    public func getMaxScore() -> Int
    {
        _rules.reduce(0)
        {
            $0 + $1.weight
        }
    }

    // returns the set of rules used by the validator
    public func getRules() -> [PasswordRule]
    {
        _rules
    }
}
