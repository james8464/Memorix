import Foundation
import AppKit

// Centralized sound effects for common app actions
// Tries to match familiar macOS sounds where possible.
public enum Sound {
    // MARK: - Public API (Swift-style)
    public static func duplicate() { playMacSound(named: "Pop") }
    public static func move() { playMacSound(named: "Pop") }
    public static func delete() { playMacSound(named: "Submarine") }
    public static func newFolder() { playMacSound(named: "Glass") }
    public static func newSet() { playMacSound(named: "Ping") }
    public static func createAccount() { playMacSound(named: "Hero") }
    public static func save() { playMacSound(named: "Ping") }
    public static func success() { playMacSound(named: "Ping") }
    public static func warning() { playMacSound(named: "Sosumi") }
    public static func error() { playMacSound(named: "Basso") }

    // MARK: - Implementation
    @inline(__always)
    private static func playMacSound(named name: String) {
        // Try system sound by name
        if let sound = NSSound(named: NSSound.Name(name)) {
            sound.stop() // ensure it restarts if triggered rapidly
            sound.play()
            return
        }
        // Fallback to system beep for errors/warnings; otherwise no-op
        if name == "Basso" || name == "Sosumi" {
            NSSound.beep()
        }
    }
}
