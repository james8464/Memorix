import Foundation

// overall password validation result struct
public struct PasswordValidationResult
{
    public let score: Int
    public let maxScore: Int
    public let passed: Bool
    public let failedMessages: [String]
}

// main password validator
public final class PasswordValidaton
{
    public var minimumScore: Int
    public var requireAllRules: Bool

    private let _minLength: Int = 12
    private let _minEntropyBits: Double = 28.0

    // score value for each check
    private let _lengthWeight: Int = 2
    private let _uppercaseWeight: Int = 1
    private let _lowercaseWeight: Int = 1
    private let _digitWeight: Int = 1
    private let _specialWeight: Int = 1
    private let _commonWeight: Int = 3
    private let _entropyWeight: Int = 3
    private let _repeatWeight: Int = 2

    private let _specialSet: CharacterSet
    private let _commonPasswords: Set<String>

    // constructor
    public init(minimumScore: Int = 10, requireAllRules: Bool = true)
    {
        self.minimumScore = minimumScore
        self.requireAllRules = requireAllRules

        var _specials: CharacterSet = CharacterSet.punctuationCharacters
        _specials = _specials.union(CharacterSet.symbols)
        _specials = _specials.union(CharacterSet(charactersIn: "_"))
        _specialSet = _specials

        // list of common passwords
        _commonPasswords = ["123456", "password", "12345678", "qwerty", "123456789", "12345", "1234", "111111", "1234567", "dragon", "123123", "baseball", "abc123", "football", "monkey", "letmein", "696969", "shadow", "master", "666666", "qwertyuiop", "123321", "mustang", "1234567890", "michael", "654321", "pussy", "superman", "1qaz2wsx", "7777777", "fuckyou", "121212", "000000", "qazwsx", "123qwe", "killer", "trustno1", "jordan", "jennifer", "zxcvbnm", "asdfgh", "hunter", "buster", "soccer", "harley", "batman", "andrew", "tigger", "sunshine", "iloveyou"]
        // taken from https://www.kaggle.com/datasets/joebeachcapital/top-10-million-passwords
    }

    // validate password
    public func validate(password: String) -> PasswordValidationResult //OBJECTIVE UA-1.3, UA-3.3
    {
        // cleans input
        let _trimmed: String = password.trimmingCharacters(in: .whitespacesAndNewlines)
        // total possible points
        let _maxScore: Int = getMaxScore()

        // if its empty
        if _trimmed.isEmpty
        {
            return PasswordValidationResult(score: 0, maxScore: _maxScore, passed: false, failedMessages: [])
        }

        //  score and feedback
        var _score: Int = 0
        var _failed: [String] = []

        // length check
        if _trimmed.count >= _minLength
        {
            _score += _lengthWeight
        }
        else
        {
            _failed.append("Use at least \(_minLength) characters")
        }

        // uppercase check
        if containsCharacter(in: _trimmed, set: CharacterSet.uppercaseLetters)
        {
            _score += _uppercaseWeight
        }
        else
        {
            _failed.append("Add at least one uppercase letter")
        }

        // lowercase check
        if containsCharacter(in: _trimmed, set: CharacterSet.lowercaseLetters)
        {
            _score += _lowercaseWeight
        }
        else
        {
            _failed.append("Add at least one lowercase letter")
        }

        // digit check
        if containsCharacter(in: _trimmed, set: CharacterSet.decimalDigits)
        {
            _score += _digitWeight
        }
        else
        {
            _failed.append("Add at least one number")
        }

        // special character check
        if containsCharacter(in: _trimmed, set: _specialSet)
        {
            _score += _specialWeight
        }
        else
        {
            _failed.append("Add at least one special character (e.g. !@#$%)")
        }

        // common password check
        if !_commonPasswords.contains(_trimmed.lowercased())
        {
            _score += _commonWeight
        }
        else
        {
            _failed.append("Avoid common passwords ")
        }

        // entropy check
        let _bits: Double = shannonEntropyBits(_trimmed)
        if _bits >= _minEntropyBits
        {
            _score += _entropyWeight
        }
        else
        {
            let _formatted = String(format: "%.1f", _bits)
            _failed.append("Increase randomness/length (entropy \(_formatted) < \(Int(_minEntropyBits)) bits)")
        }

        // check for repeated patterns
        if !hasRepeatedPattern(_trimmed)
        {
            _score += _repeatWeight
        }
        else
        {
            _failed.append("Avoid repeated characters or sequences (eg aaa, abcabc).")
        }

        let _passed: Bool
        if requireAllRules
        {
            _passed = _failed.isEmpty
        }
        else
        {
            // score based pass mode
            _passed = _score >= minimumScore
        }

        return PasswordValidationResult(score: _score, maxScore: _maxScore, passed: _passed, failedMessages: _failed)
    }

    // calculates max score
    public func getMaxScore() -> Int
    {
        return _lengthWeight + _uppercaseWeight + _lowercaseWeight + _digitWeight + _specialWeight + _commonWeight + _entropyWeight + _repeatWeight
    }

    // checks if text contains a char from a set
    private func containsCharacter(in text: String, set: CharacterSet) -> Bool
    {
        for _scalar in text.unicodeScalars
        {
            if set.contains(_scalar)
            {
                // finds first match then stops
                return true
            }
        }
        return false
    }

    // calculates the shannon entropy
    private func shannonEntropyBits(_ text: String) -> Double
    {
        if text.isEmpty
        {
            return 0
        }

        var _counts: [Character: Int] = [:]
        for _ch in text
        {
            //  frequency of each character
            _counts[_ch, default: 0] += 1
        }

        let _total: Double = Double(text.count)
        var _entropyPerSymbol: Double = 0

        for _count in _counts.values
        {
            // adds each character contribution
            let _p: Double = Double(_count) / _total
            _entropyPerSymbol -= _p * log2(_p)
        }

        return _entropyPerSymbol * _total
    }

    // checks repeated character patterns
    private func hasRepeatedPattern(_ text: String) -> Bool
    {
        let _chars: [Character] = Array(text)

        // triple repeat
        var _last: Character? = nil
        var _sameCount: Int = 0
        for _ch in _chars
        {
            if _ch == _last
            {
                _sameCount += 1
                if _sameCount >= 2
                {
                    return true
                }
            }
            else
            {
                _sameCount = 0
                _last = _ch
            }
        }

        // repeated chunks
        if _chars.count < 4
        {
            return false
        }

        for _len in 2...4
        {
            let _maxStart = _chars.count - (2 * _len)
            if _maxStart < 0
            {
                continue
            }

            for _start in 0..._maxStart
            {
                // compares chunk with following chunk
                var _same: Bool = true
                for _offset in 0..<_len
                {
                    if _chars[_start + _offset] != _chars[_start + _len + _offset]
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
        }

        return false
    }
}
