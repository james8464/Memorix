// humanised

import Foundation
import CryptoKit

public struct PasswordHash
{
    private static let separator = ":"

    public static func hash(password: String) -> String
    {
        var _saltBytes = [UInt8](repeating: 0, count: 16)
        let _result = SecRandomCopyBytes(
            kSecRandomDefault,
            _saltBytes.count,
            &_saltBytes
        )
        
        if _result != errSecSuccess
        {
            preconditionFailure("Failed to generate secure random bytes for salt")
        }

        let _passwordBytes = Array(password.utf8)
        var _combined = _saltBytes
        _combined.append(contentsOf: _passwordBytes)

        let _digest = SHA256.hash(data: Data(_combined))
        
        let _saltB64 = Data(_saltBytes).base64EncodedString()
        
        var _hashHex = ""
        for _byte in _digest
        {
            let _hexByte = String(format: "%02x", _byte)
            _hashHex = _hashHex + _hexByte
        }

        return _saltB64 + separator + _hashHex
    }

    public static func verify(password: String, stored: String) -> Bool
    {
        let _separatorChar = Character(separator)
        let _parts = stored.split(
            separator: _separatorChar,
            maxSplits: 1,
            omittingEmptySubsequences: false
        )
        
        if _parts.count != 2
        {
            return false
        }

        let _saltB64 = String(_parts[0])
        let _expectedHashHex = String(_parts[1])

        guard let _saltData = Data(base64Encoded: _saltB64) else 
        {
            return false
        }
        let _saltBytes = [UInt8](_saltData)

        let _passwordBytes = Array(password.utf8)
        var _combined = _saltBytes
        _combined.append(contentsOf: _passwordBytes)

        let _digest = SHA256.hash(data: Data(_combined))
        
        var _computedHashHex = ""
        for _byte in _digest
        {
            let _hexByte = String(format: "%02x", _byte)
            _computedHashHex = _computedHashHex + _hexByte
        }

        return _expectedHashHex == _computedHashHex
    }
}


