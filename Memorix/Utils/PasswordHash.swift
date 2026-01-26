import Foundation
import CryptoKit

// password hashing utilities
public struct PasswordHash
{
    private static let separator = ":"

    public static func hash(password: String) -> String
    {
        // generate random salt
        var _saltBytes: [UInt8] = [UInt8](repeating: 0, count: 16)
        // fill salt with secure random bytes
        let _result: Int32 = SecRandomCopyBytes(
            kSecRandomDefault,
            _saltBytes.count,
            &_saltBytes
        )
        // abort if random generation fails
        if _result != errSecSuccess
        {
            preconditionFailure("Failed to generate secure random bytes for salt")
        }
        // convert password to bytes
        let _passwordBytes: [UInt8] = Array(password.utf8)
        // combine salt and password
        var _combined: [UInt8] = _saltBytes
        _combined.append(contentsOf: _passwordBytes)
        // hash combined data
        let _digest: SHA256.Digest = SHA256.hash(data: Data(_combined))
        // encode salt for storage
        let _saltB64: String = Data(_saltBytes).base64EncodedString()
        // convert hash to hex string
        var _hashHex: String = ""
        for _byte in _digest
        {
            let _hexByte: String = String(format: "%02x", _byte)
            _hashHex = _hashHex + _hexByte
        }
        // return salt and hash
        return _saltB64 + separator + _hashHex
    }

    public static func verify(password: String, stored: String) -> Bool
    {
        // split stored value
        let _separatorChar: Character = Character(separator)
        let _parts: [Substring] = stored.split(
            separator: _separatorChar,
            maxSplits: 1,
            omittingEmptySubsequences: false
        )
        // ensure correct format
        if _parts.count != 2
        {
            return false
        }
        // extract salt and expected hash
        let _saltB64: String = String(_parts[0])
        let _expectedHashHex: String = String(_parts[1])
        // decode stored salt
        guard let _saltData: Data = Data(base64Encoded: _saltB64) else
        {
            return false
        }
        let _saltBytes: [UInt8] = [UInt8](_saltData)
        // convert password to bytes
        let _passwordBytes: [UInt8] = Array(password.utf8)
        // rebuild salted password
        var _combined: [UInt8] = _saltBytes
        _combined.append(contentsOf: _passwordBytes)
        // hash combined data
        let _digest: SHA256.Digest = SHA256.hash(data: Data(_combined))
        // convert hash to hex string
        var _computedHashHex: String = ""
        for _byte in _digest
        {
            let _hexByte: String = String(format: "%02x", _byte)
            _computedHashHex = _computedHashHex + _hexByte
        }
        // compare hashes
        return _expectedHashHex == _computedHashHex
    }
}
