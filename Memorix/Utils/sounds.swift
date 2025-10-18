import Foundation
import AppKit

// Centralised sound effects for common app actions
// Tries to match familiar macOS sounds where possible
public enum Sound
{
    // MARK: - Public API (Swift-style)
    public static func duplicate() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Glass") 
    }
    public static func move() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Glass") 
    }
    public static func delete() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Submarine") 
    }
    public static func newFolder() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Glass") 
    }
    public static func newSet() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Ping") 
    }
    public static func createAccount() { playMacSound(named: "Hero") } // Always play - not a system sound
    public static func save() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Ping") 
    }
    public static func success() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Ping") 
    }
    public static func warning() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Sosumi") 
    }
    public static func error() { 
        guard shouldPlaySystemSound() else { return }
        playMacSound(named: "Basso") 
    }

    // MARK: - Private Helper Functions
    
    /// Checks if system sounds should be played based on user settings
    private static func shouldPlaySystemSound() -> Bool {
        // Check if user is logged in (system sounds only apply when logged in)
        guard UserSession.currentUsername != nil else { return true }
        
        // Check if sound effects are enabled and system sounds are enabled
        return SoundSettings.soundEffectsEnabled && SoundSettings.systemSoundsEnabled
    }

    // plays a mac sound by name with a fallback to system beep for errors
    @inline(__always)
    private static func playMacSound(named name: String)
    {
        if let _sound = NSSound(named: NSSound.Name(name))
        {
            _sound.stop()
            _sound.play()
            return
        }
        if name == "Basso" || name == "Sosumi"
        {
            NSSound.beep()
        }
    }
}
