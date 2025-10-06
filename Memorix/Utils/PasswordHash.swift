import Foundation
import CryptoKit

/// A tiny helper for hashing and verifying passwords using SHA256 with a random salt
///
/// This is intentionally simple and beginner‑friendly:
/// - `hash(password:)` creates a random salt, hashes (salt + password), and returns
///   a single string in the format: "<base64Salt>:<hexHash>"
/// - `verify(password:stored:)` splits the stored string back into salt and hash,
///   recomputes the hash with the provided password and the stored salt, and compares
///
/// Storage format (hand-coded, clearly documented):
/// - salt is 16 random bytes, Base64-encoded for storage
/// - hash is hex(SHA256( salt || passwordUTF8 ))
/// - stored string is: base64(salt) + ":" + hex(hash)
///
/// Why this is safer than storing plaintext:
/// - Each password uses a unique random salt, which defeats rainbow tables and makes
///   identical passwords look different in the database
/// - We never compare the password in SQL We fetch the stored salted-hash and verify in Swift
/// - We use a simple constant-time comparison for the final check to avoid timing leaks
///
/// Notes:
/// - This is a minimal example for learning Real apps often use a slow password hashing
///   algorithm (e.g. scrypt, Argon2, PBKDF2) to better resist brute force attacks
/// - For this project, you asked for a straightforward implementation using SHA256
public struct PasswordHash
{
    /// A simple separator between salt and hash in the stored string
    private static let separator = ":"

    // creates a salted SHA256 hash for the given password
    public static func hash(password: String) -> String
    {
        var _saltBytes = [UInt8](repeating: 0, count: 16)
        let _result = SecRandomCopyBytes(
            kSecRandomDefault,
            _saltBytes.count,
            &_saltBytes
        )
        precondition(
            _result == errSecSuccess,
            "Failed to generate secure random bytes for salt"
        )

        let _passwordBytes = Array(password.utf8)
        var _combined = _saltBytes
        _combined.append(contentsOf: _passwordBytes)

        let _digest = SHA256.hash(data: Data(_combined))
        let _saltB64 = Data(_saltBytes).base64EncodedString()
        let _hashHex = _digest.map
        {
            String(format: "%02x", $0)
        }
        .joined()

        return _saltB64 + separator + _hashHex
    }

    // verifies a plaintext password against a previously stored salted hash string
    public static func verify(password: String, stored: String) -> Bool
    {
        let _parts = stored.split(
            separator: Character(separator),
            maxSplits: 1,
            omittingEmptySubsequences: false
        )
        guard _parts.count == 2 else { return false }

        let _saltB64 = String(_parts[0])
        let _expectedHashHex = String(_parts[1])

        guard let _saltData = Data(base64Encoded: _saltB64) else { return false }
        let _saltBytes = [UInt8](_saltData)

        let _passwordBytes = Array(password.utf8)
        var _combined = _saltBytes
        _combined.append(contentsOf: _passwordBytes)

        let _digest = SHA256.hash(data: Data(_combined))
        let _computedHashHex = _digest.map
        {
            String(format: "%02x", $0)
        }
        .joined()

        return subtleConstantTimeCompare(
            _expectedHashHex,
            _computedHashHex
        )
    }

    // compares two short strings using a tiny constant-time approach
    private static func subtleConstantTimeCompare(_ a: String, _ b: String) -> Bool
    {
        let _aBytes = Array(a.utf8)
        let _bBytes = Array(b.utf8)
        let _count = max(_aBytes.count, _bBytes.count)
        var _diff: UInt8 = 0
        for _i in 0..<_count
        {
            let _x = _i < _aBytes.count ? _aBytes[_i] : 0
            let _y = _i < _bBytes.count ? _bBytes[_i] : 0
            _diff |= _x ^ _y
        }
        return _diff == 0 && _aBytes.count == _bBytes.count
    }
}

// MARK: - Quick examples (can be removed or kept for reference)
// let stored = PasswordHash.hash(password: "hunter2")
// let ok = PasswordHash.verify(password: "hunter2", stored: stored)
// let nope = PasswordHash.verify(password: "wrong", stored: stored)
