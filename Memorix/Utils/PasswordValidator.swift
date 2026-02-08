import Foundation


// rule for checking passwords
public protocol PasswordRule
{
    var name: String { get }
    var weight: Int { get }
    // handles
    func validate(_ password: String) -> PasswordRuleResult
}


// result of password rule check
public struct PasswordRuleResult
{
    public let ruleName: String
    public let passed: Bool
    public let weight: Int
    public let message: String?
}


// overall password validation result
public struct PasswordValidationResult
{
    public let score: Int
    public let maxScore: Int
    public let passed: Bool
    public let failedMessages: [String]
    public let details: [String: Bool]
}

// length rule
public struct Length: PasswordRule
{
    public let name = "Minimum Length"
    public let weight: Int
    private let _minLength: Int

    // sets up instance
    public init(minLength: Int = 12, weight: Int = 2)
    {
        _minLength = minLength
        self.weight = weight
    }


    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // check length requirement
        let _passLength: Int = password.count
        let _pass: Bool = _passLength >= _minLength
        var _message: String? = nil
        if !_pass
        {
            _message = "Use at least \(_minLength) characters."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }
}

// uppercase rule
public struct Uppercase: PasswordRule
{
    public let name = "Uppercase Letter"
    public let weight: Int

    // sets up instance
    public init(weight: Int = 1)
    {
        self.weight = weight
    }

    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // scan for uppercase character
        var _pass: Bool = false
        var _index: Int = 0
        let _uppercaseSet: CharacterSet = CharacterSet.uppercaseLetters
        let _scalars: [UnicodeScalar] = Array(password.unicodeScalars)
        while !_pass && _index < _scalars.count
        {
            if _uppercaseSet.contains(_scalars[_index])
            {
                _pass = true
            }
            _index += 1
        }
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one uppercase letter (A–Z)."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }
}

// lowercase rule
public struct Lowercase: PasswordRule
{
    public let name = "Lowercase Letter"
    public let weight: Int

    // sets up instance
    public init(weight: Int = 1)
    {
        self.weight = weight
    }


    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // scan for lowercase character
        var _pass: Bool = false
        var _index: Int = 0
        let _lowercaseSet: CharacterSet = CharacterSet.lowercaseLetters
        let _scalars: [UnicodeScalar] = Array(password.unicodeScalars)
        while !_pass && _index < _scalars.count
        {
            if _lowercaseSet.contains(_scalars[_index])
            {
                _pass = true
            }
            _index += 1
        }
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one lowercase letter (a–z)."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }
}


// digit rule
public struct Digits: PasswordRule
{
    public let name = "Digit"
    public let weight: Int

    // sets up instance
    public init(weight: Int = 1)
    {
        self.weight = weight
    }

    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // scan for digit character
        var _pass: Bool = false
        var _index: Int = 0
        let _digitSet: CharacterSet = CharacterSet.decimalDigits
        let _scalars: [UnicodeScalar] = Array(password.unicodeScalars)
        while !_pass && _index < _scalars.count
        {
            if _digitSet.contains(_scalars[_index])
            {
                _pass = true
            }
            _index += 1
        }
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one number (0–9)."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }
}


// special character rule
public struct SpecialCharacters: PasswordRule
{
    public let name = "Special Character"
    public let weight: Int

    private let _specials: CharacterSet

    // sets up instance
    public init(weight: Int = 1)
    {
        self.weight = weight

        var _tempSet: CharacterSet = CharacterSet.punctuationCharacters
        _tempSet = _tempSet.union(CharacterSet.symbols)
        _tempSet = _tempSet.union(CharacterSet(charactersIn: "_"))
        _specials = _tempSet
    }

    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // scan for special character
        var _pass: Bool = false
        var _index: Int = 0
        let _scalars: [UnicodeScalar] = Array(password.unicodeScalars)
        while !_pass && _index < _scalars.count
        {
            if _specials.contains(_scalars[_index])
            {
                _pass = true
            }
            _index += 1
        }
        var _message: String? = nil
        if !_pass
        {
            _message = "Add at least one special character (e.g. !@#$%)."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }
}


// common password rule
public struct IsCommon: PasswordRule
{
    public let name = "Common Password Check"
    public let weight: Int
    private let _weakPasswords: Set<String>

    // sets up instance
    public init(commonList: Set<String>? = nil, weight: Int = 3)
    {
        self.weight = weight

        let _defaults: Set<String> = [
            "123456", "password", "12345678", "qwerty", "123456789", "12345", "1234", "111111", "1234567", "dragon",
            "123123", "baseball", "abc123", "football", "monkey", "letmein", "696969", "shadow", "master", "666666",
            "qwertyuiop", "123321", "mustang", "1234567890", "michael", "654321", "pussy", "superman", "1qaz2wsx",
            "7777777", "fuckyou", "121212", "000000", "qazwsx", "123qwe", "killer", "trustno1", "jordan", "jennifer",
            "zxcvbnm", "asdfgh", "hunter", "buster", "soccer", "harley", "batman", "andrew", "tigger", "sunshine", "iloveyou"
        ]

        if commonList != nil
        {
            _weakPasswords = commonList!
        }
        else
        {
            _weakPasswords = _defaults
        }
    }

    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // check against common list
        let _lowered: String = password.lowercased()
        let _pass: Bool = !_weakPasswords.contains(_lowered)
        var _message: String? = nil
        if !_pass
        {
            _message = "Avoid common passwords (easily guessable)."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }
}

// entropy rule
public struct Entropy: PasswordRule
{
    public let name = "Entropy Threshold"
    public let weight: Int
    private let _minBits: Double

    // sets up instance
    public init(minBits: Double = 28.0, weight: Int = 3)
    {
        _minBits = minBits
        self.weight = weight
    }


    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // estimate randomness
        let _bits: Double = Self.shannonEntropyBits(password)
        let _pass: Bool = _bits >= _minBits
        let _formatted: String = String(format: "%.1f", _bits)
        let _minBitsInt: Int = Int(_minBits)
        var _message: String? = nil
        if !_pass
        {
            _message = "Increase randomness/length (entropy \(_formatted) < \(_minBitsInt) bits)."
        }
        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }


    // shannon entropy calculation
    private static func shannonEntropyBits(_ s: String) -> Double
    {
        if s.isEmpty
        {
            return 0
        }
        var _counts: [Character: Int] = [:]
        for _ch in s
        {
            if _counts[_ch] == nil
            {
                _counts[_ch] = 0
            }
            _counts[_ch] = _counts[_ch]! + 1
        }
        let _n: Double = Double(s.count)
        var _h: Double = 0
        for _count in _counts.values
        {
            let _probability: Double = Double(_count) / _n
            let _logValue: Double = log2(_probability)
            _h = _h - (_probability * _logValue)
        }
        return _h * _n
    }
}

// repeated sequence rule
public struct RepeatedSequences: PasswordRule
{
    public let name = "Repeated Sequences"
    public let weight: Int

    // sets up instance
    public init(weight: Int = 2)
    {
        self.weight = weight
    }

    // handles
    public func validate(_ password: String) -> PasswordRuleResult
    {
        // detect repeated patterns
        let _hasTriple: Bool = hasTripleRepeat(password)
        let _hasRepeated: Bool = hasRepeatedSubstring(password)
        let _pass: Bool = !(_hasTriple || _hasRepeated)

        var _message: String? = nil
        if !_pass
        {
            _message = "Avoid repeated characters or sequences (e.g., aaa, abcabc)."
        }

        return PasswordRuleResult(ruleName: name, passed: _pass, weight: weight, message: _message)
    }

    // handles
    private func hasTripleRepeat(_ s: String) -> Bool
    {
        var _last: Character? = nil
        var _streak: Int = 0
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

    // handles
    private func hasRepeatedSubstring(_ s: String) -> Bool
    {
        let _arr: [Character] = Array(s)
        let _n: Int = _arr.count
        if _n < 4
        {
            return false
        }
        for _len in 2...4
        {
            var _i: Int = 0
            let _maxStart: Int = _n - (2 * _len)
            while _i <= _maxStart
            {
                var _a: [Character] = []
                for _j in _i..<(_i + _len)
                {
                    _a.append(_arr[_j])
                }
                var _b: [Character] = []
                for _j in (_i + _len)..<(_i + 2 * _len)
                {
                    _b.append(_arr[_j])
                }
                if _a == _b
                {
                    return true
                }
                _i += 1
            }
        }
        return false
    }
}

// password validator
public final class PasswordValidator
{
    // active rule list
    private let _rules: [PasswordRule]

    // last validation output
    private(set) var lastResult: PasswordValidationResult?

    public var minimumScore: Int
    public var requireAllRules: Bool

    // build validator
    public init(rules: [PasswordRule]? = nil, minimumScore: Int = 10, requireAllRules: Bool = true)
    {
        if rules != nil
        {
            _rules = rules!
        }
        else
        {
            _rules = [Length(minLength: 12, weight: 2), Uppercase(weight: 1), Lowercase(weight: 1), Digits(weight: 1), SpecialCharacters(weight: 1), IsCommon(weight: 3), Entropy(minBits: 28.0, weight: 3), RepeatedSequences(weight: 2)]
        }
        self.minimumScore = minimumScore
        self.requireAllRules = requireAllRules
    }


    // validate password
    @discardableResult
    public func validate(password: String) -> PasswordValidationResult
    {
        // trim input
        let _trimmed: String = password.trimmingCharacters(in: .whitespacesAndNewlines)
        // handle empty password
        if _trimmed.isEmpty
        {
            // total possible score
            var _maxScore: Int = 0
            for _rule in _rules
            {
                _maxScore = _maxScore + _rule.weight
            }
            let _aggregate = PasswordValidationResult(score: 0, maxScore: _maxScore, passed: false, failedMessages: [], details: [:])
            lastResult = _aggregate
            return _aggregate
        }
        // run each rule
        var _results: [PasswordRuleResult] = []
        for _rule in _rules
        {
            let _result: PasswordRuleResult = _rule.validate(password)
            _results.append(_result)
        }
        // total passed score
        var _score: Int = 0
        for _result in _results
        {
            if _result.passed
            {
                _score = _score + _result.weight
            }
        }
        // total possible score
        var _maxScore: Int = 0
        for _rule in _rules
        {
            _maxScore = _maxScore + _rule.weight
        }
        // build failure list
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
        // build pass map
        var _details: [String: Bool] = [:]
        for _result in _results
        {
            _details[_result.ruleName] = _result.passed
        }
        // decide final pass state
        var _passed: Bool
        if requireAllRules
        {
            _passed = _failed.isEmpty
        }
        else
        {
            _passed = _score >= minimumScore
        }
        // build final result
        let _aggregate = PasswordValidationResult(score: _score, maxScore: _maxScore, passed: _passed, failedMessages: _failed, details: _details)
        lastResult = _aggregate
        return _aggregate
    }


    // handles
    public func getLastResult() -> PasswordValidationResult?
    {
        // return cached result
        lastResult
    }


    // compute max score
    public func getMaxScore() -> Int
    {
        var _maxScore: Int = 0
        for _rule in _rules
        {
            _maxScore = _maxScore + _rule.weight
        }
        return _maxScore
    }

    // return rules
    public func getRules() -> [PasswordRule]
    {
        _rules
    }
}
