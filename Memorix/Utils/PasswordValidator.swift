import Foundation

// MARK: - rule protocols and results

public protocol PasswordRule
{
    // human-readable name of the rule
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
        let _passLength = password.count
        let _pass = _passLength >= _minLength
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Use at least \(_minLength) characters."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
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
        var _pass = false
        let _uppercaseSet = CharacterSet.uppercaseLetters
        
        for _char in password.unicodeScalars
        {
            if _uppercaseSet.contains(_char)
            {
                _pass = true
                break
            }
        }
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one uppercase letter (A–Z)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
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
        var _pass = false
        let _lowercaseSet = CharacterSet.lowercaseLetters
        
        for _char in password.unicodeScalars
        {
            if _lowercaseSet.contains(_char)
            {
                _pass = true
                break
            }
        }
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one lowercase letter (a–z)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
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
        var _pass = false
        let _digitSet = CharacterSet.decimalDigits
        
        for _char in password.unicodeScalars
        {
            if _digitSet.contains(_char)
            {
                _pass = true
                break
            }
        }
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one number (0–9)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
        )
    }
}

public struct SpecialCharacters: PasswordRule
{
    public let name = "Special Character"
    public let weight: Int

    private let _specials: CharacterSet

    public init(weight: Int = 1)
    {
        self.weight = weight
        
        // build the set of special characters
        var _tempSet = CharacterSet.punctuationCharacters
        _tempSet = _tempSet.union(CharacterSet.symbols)
        _tempSet = _tempSet.union(CharacterSet(charactersIn: "_"))
        self._specials = _tempSet
    }

    // checks the password contains at least one special character
    public func validate(_ password: String) -> PasswordRuleResult
    {
        var _pass = false
        
        for _char in password.unicodeScalars
        {
            if _specials.contains(_char)
            {
                _pass = true
                break
            }
        }
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one special character (e.g. !@#$%)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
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
        
        // default list of weak passwords
        let _defaults: Set<String> =
        [
            "password", "123456", "123456789", "qwerty", "abc123",
            "111111", "123123", "letmein", "welcome", "iloveyou",
            "admin", "monkey", "dragon", "baseball", "football",
            "princess", "sunshine", "login", "starwars", "hello",
            "freedom", "whatever", "qazwsx", "trustno1"
        ]
        
        if commonList != nil
        {
            self._weakPasswords = commonList!
        }
        else
        {
            self._weakPasswords = _defaults
        }
    }

    // checks the password is not in a list of common weak passwords
    public func validate(_ password: String) -> PasswordRuleResult
    {
        let _lowered = password.lowercased()
        let _pass = !_weakPasswords.contains(_lowered)
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Avoid common passwords (easily guessable)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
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
        let _minBitsInt = Int(_minBits)
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Increase randomness/length (entropy \(_formatted) < \(_minBitsInt) bits)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
        )
    }

    // computes an estimate of shannon entropy measured in bits
    private static func shannonEntropyBits(_ s: String) -> Double
    {
        if s.isEmpty
        {
            return 0
        }
        
        // count how many times each character appears
        var _counts: [Character: Int] = [:]
        for _ch in s
        {
            if _counts[_ch] == nil
            {
                _counts[_ch] = 0
            }
            _counts[_ch] = _counts[_ch]! + 1
        }
        
        // calculate entropy
        let _n = Double(s.count)
        var _h: Double = 0
        
        for _count in _counts.values
        {
            let _probability = Double(_count) / _n
            let _logValue = log2(_probability)
            _h = _h - (_probability * _logValue)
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
        let _hasTriple = hasTripleRepeat(password)
        let _hasRepeated = hasRepeatedSubstring(password)
        let _pass = !(_hasTriple || _hasRepeated)
        
        var _message: String? = nil
        if !_pass
        {
            _message = "Avoid repeated characters or sequences (e.g., aaa, abcabc)."
        }
        
        return PasswordRuleResult(
            ruleName: name,
            passed: _pass,
            weight: weight,
            message: _message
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
        
        if _n < 4
        {
            return false
        }
        
        // check for patterns of length 2, 3, and 4
        for _len in 2...4
        {
            var _i = 0
            let _maxStart = _n - (2 * _len)
            
            while _i <= _maxStart
            {
                // get first substring
                var _a: [Character] = []
                for _j in _i..<(_i + _len)
                {
                    _a.append(_arr[_j])
                }
                
                // get second substring
                var _b: [Character] = []
                for _j in (_i + _len)..<(_i + 2 * _len)
                {
                    _b.append(_arr[_j])
                }
                
                // check if they're the same
                if _a.count == _b.count
                {
                    var _same = true
                    for _k in 0..<_a.count
                    {
                        if _a[_k] != _b[_k]
                        {
                            _same = false
                            break
                        }
                    }
                    if _same
                    {
                        return true
                    }
                }
                
                _i += 1
            }
        }
        
        return false
    }
}

// MARK: - main validator

public final class PasswordValidator
{
    private let _rules: [PasswordRule]
    private(set) var lastResult: PasswordValidationResult?

    public var minimumScore: Int
    public var requireAllRules: Bool

    public init(rules: [PasswordRule]? = nil, minimumScore: Int = 10, requireAllRules: Bool = true)
    {
        if rules != nil
        {
            self._rules = rules!
        }
        else
        {
            // default set of rules
            self._rules = 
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
        }
        self.minimumScore = minimumScore
        self.requireAllRules = requireAllRules
    }

    // validates a password against all rules and aggregates a score
    @discardableResult
    public func validate(password: String) -> PasswordValidationResult
    {
        let _trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if _trimmed.isEmpty
        {
            // calculate max score
            var _maxScore = 0
            for _rule in _rules
            {
                _maxScore = _maxScore + _rule.weight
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

        // run all rules and collect results
        var _results: [PasswordRuleResult] = []
        for _rule in _rules
        {
            let _result = _rule.validate(password)
            _results.append(_result)
        }
        
        // calculate score from passed rules
        var _score = 0
        for _result in _results
        {
            if _result.passed
            {
                _score = _score + _result.weight
            }
        }
        
        // calculate max possible score
        var _maxScore = 0
        for _rule in _rules
        {
            _maxScore = _maxScore + _rule.weight
        }
        
        // collect failed messages
        var _failed: [String] = []
        for _result in _results
        {
            if !_result.passed
            {
                if _result.message != nil
                {
                    _failed.append(_result.message!)
                }
                else
                {
                    _failed.append(_result.ruleName)
                }
            }
        }
        
        // build details dictionary
        var _details: [String: Bool] = [:]
        for _result in _results
        {
            _details[_result.ruleName] = _result.passed
        }

        // determine if password passed
        var _passed: Bool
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
        var _maxScore = 0
        for _rule in _rules
        {
            _maxScore = _maxScore + _rule.weight
        }
        return _maxScore
    }

    // returns the set of rules used by the validator
    public func getRules() -> [PasswordRule]
    {
        _rules
    }
}
