import Foundation
import CryptoKit

public struct PasswordHash
{
    private static let separatorCharacter: Character = ":"
    private static let saltByteCount: Int = 16

    // makes salted hash text
    public static func hash(password: String) -> String //OBJECTIVE UA-1.4, UA-3.4, FS-3.6
    {
        // gets a new random salt
        let _saltBytesData: Data = getSaltData()

        // hashes password with that salt
        let _saltedPasswordHashHex: String = hashHex(password: password, saltData: _saltBytesData)

        // stores as base64Salt:hexHash
        let _saltBase64Text: String = _saltBytesData.base64EncodedString()
        return _saltBase64Text + String(separatorCharacter) + _saltedPasswordHashHex
    }

    // checks if password matches salted hash thats stored
    public static func verify(password: String, stored: String) -> Bool //OBJECTIVE UA-2.1, FS-3.5
    {
        // reads split parts from stored hash text
        let _storedParts: [Substring] = stored.split(separator: separatorCharacter, maxSplits: 1, omittingEmptySubsequences: false)

        // extracts stored salt and hash text
        let _storedSaltBase64Text: String
        if _storedParts.isEmpty
        {
            _storedSaltBase64Text = ""
        }
        else
        {
            _storedSaltBase64Text = String(_storedParts[0])
        }

        let _storedHashHex: String
        if _storedParts.count > 1
        {
            _storedHashHex = String(_storedParts[1])
        }
        else
        {
            _storedHashHex = ""
        }

        // decodes salt before rehashing
        let _storedSaltData: Data
        if let _value = Data(base64Encoded: _storedSaltBase64Text)
        {
            _storedSaltData = _value
        }
        else
        {
            _storedSaltData = Data()
        }

        // recalculates hash and compares to stored hash
        let _recomputedHashHex: String = hashHex(password: password, saltData: _storedSaltData)
        return _storedHashHex == _recomputedHashHex
    }

    // generates random bytes for salt
    private static func getSaltData() -> Data
    {
        var _randomSaltBytes: [UInt8] = [UInt8](repeating: 0, count: saltByteCount)
        let _ = SecRandomCopyBytes(kSecRandomDefault, _randomSaltBytes.count, &_randomSaltBytes)
        return Data(_randomSaltBytes)
    }

    // makes lowercase hex hash from salt + password
    private static func hashHex(password: String, saltData: Data) -> String
    {
        var _saltedPasswordData: Data = Data()
        _saltedPasswordData.append(saltData)
        _saltedPasswordData.append(contentsOf: Array(password.utf8))

        let _hashDigest: SHA256.Digest = SHA256.hash(data: _saltedPasswordData)
        return digestToHexString(_hashDigest)
    }

    // converts digest bytes into hex text
    private static func digestToHexString(_ digest: SHA256.Digest) -> String
    {
        var _hexString: String = ""
        for _byte in digest
        {
            let _hexPair: String = String(format: "%02x", _byte)
            _hexString = _hexString + _hexPair
        }
        return _hexString
    }
}
