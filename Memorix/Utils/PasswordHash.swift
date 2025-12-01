import Foundation
import CryptoKit

public struct PasswordHash
{
    // simple separator between salt and hash in the stored string
    private static let separator = ":"

    // creates a salted SHA256 hash for the given password
    public static func hash(password: String) -> String
    {
        // generate random salt bytes
        var _saltBytes = [UInt8](repeating: 0, count: 16)
        let _result = SecRandomCopyBytes(
            kSecRandomDefault,
            _saltBytes.count,
            &_saltBytes
        )
        
        // make sure we got good random bytes
        if _result != errSecSuccess
        {
            preconditionFailure("Failed to generate secure random bytes for salt")
        }

        // combine salt with password
        let _passwordBytes = Array(password.utf8)
        var _combined = _saltBytes
        _combined.append(contentsOf: _passwordBytes)

        // hash the combined salt+password
        let _digest = SHA256.hash(data: Data(_combined))
        
        // encode salt as base64
        let _saltB64 = Data(_saltBytes).base64EncodedString()
        
        // convert hash to hex string
        var _hashHex = ""
        for _byte in _digest
        {
            let _hexByte = String(format: "%02x", _byte)
            _hashHex = _hashHex + _hexByte
        }

        // return salt:hash format
        return _saltB64 + separator + _hashHex
    }

    // verifies a plaintext password against a previously stored salted hash string
    public static func verify(password: String, stored: String) -> Bool
    {
        // split the stored string into salt and hash parts
        let _separatorChar = Character(separator)
        let _parts = stored.split(
            separator: _separatorChar,
            maxSplits: 1,
            omittingEmptySubsequences: false
        )
        
        // must have exactly 2 parts (salt and hash)
        if _parts.count != 2
        {
            return false
        }

        let _saltB64 = String(_parts[0])
        let _expectedHashHex = String(_parts[1])

        // decode the salt from base64
        guard let _saltData = Data(base64Encoded: _saltB64) else 
        {
            return false
        }
        let _saltBytes = [UInt8](_saltData)

        // combine salt with password (same as in hash function)
        let _passwordBytes = Array(password.utf8)
        var _combined = _saltBytes
        _combined.append(contentsOf: _passwordBytes)

        // hash the combined salt+password
        let _digest = SHA256.hash(data: Data(_combined))
        
        // convert computed hash to hex string
        var _computedHashHex = ""
        for _byte in _digest
        {
            let _hexByte = String(format: "%02x", _byte)
            _computedHashHex = _computedHashHex + _hexByte
        }

        // compare with stored hash
        return _expectedHashHex == _computedHashHex
    }
}


