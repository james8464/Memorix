import Foundation

/// Manages sound effect settings and preferences
public enum SoundSettings {
    
    // MARK: - UserDefaults Keys
    private static let soundEffectsEnabledKey = "SoundSettings.soundEffectsEnabled"
    private static let quizSoundsEnabledKey = "SoundSettings.quizSoundsEnabled"
    private static let blocksSoundsEnabledKey = "SoundSettings.blocksSoundsEnabled"
    private static let ticTacToeSoundsEnabledKey = "SoundSettings.ticTacToeSoundsEnabled"
    private static let memoryMazeSoundsEnabledKey = "SoundSettings.memoryMazeSoundsEnabled"
    private static let flashcardReviewSoundsEnabledKey = "SoundSettings.flashcardReviewSoundsEnabled"
    
    // MARK: - Public Properties
    
    /// Master toggle for all sound effects
    public static var soundEffectsEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: soundEffectsEnabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: soundEffectsEnabledKey)
        }
    }
    
    /// Quiz game mode sounds
    public static var quizSoundsEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: quizSoundsEnabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: quizSoundsEnabledKey)
        }
    }
    
    /// Blocks game mode sounds
    public static var blocksSoundsEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: blocksSoundsEnabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: blocksSoundsEnabledKey)
        }
    }
    
    /// TicTacToe game mode sounds
    public static var ticTacToeSoundsEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: ticTacToeSoundsEnabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: ticTacToeSoundsEnabledKey)
        }
    }
    
    /// Memory Maze game mode sounds
    public static var memoryMazeSoundsEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: memoryMazeSoundsEnabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: memoryMazeSoundsEnabledKey)
        }
    }
    
    /// Flashcard Review game mode sounds
    public static var flashcardReviewSoundsEnabled: Bool {
        get {
            UserDefaults.standard.object(forKey: flashcardReviewSoundsEnabledKey) as? Bool ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: flashcardReviewSoundsEnabledKey)
        }
    }
    
    // MARK: - Helper Methods
    
    /// Check if a specific game mode sound should play
    public static func shouldPlaySound(for gameMode: SoundGameMode) -> Bool {
        guard soundEffectsEnabled else { return false }
        
        switch gameMode {
        case .quiz:
            return quizSoundsEnabled
        case .blocks:
            return blocksSoundsEnabled
        case .ticTacToe:
            return ticTacToeSoundsEnabled
        case .memoryMaze:
            return memoryMazeSoundsEnabled
        case .flashcardReview:
            return flashcardReviewSoundsEnabled
        }
    }
    
    /// Check if general app sounds should play
    public static func shouldPlayAppSound() -> Bool {
        return soundEffectsEnabled
    }
}

// MARK: - Usage Examples
/*
 
 Example usage in game modes:
 
 // In Quiz.swift or other game mode files:
 
 // Play a sound only if sound effects are enabled and quiz sounds are enabled
 if SoundSettings.shouldPlaySound(for: .quiz) {
     Sound.success() // or other sound
 }
 
 // Play general app sounds (like button clicks, notifications)
 if SoundSettings.shouldPlayAppSound() {
     Sound.duplicate() // or other app sound
 }
 
 // Check individual game mode settings
 if SoundSettings.quizSoundsEnabled {
     Sound.success()
 }
 
 */

// MARK: - Sound Game Mode Enum

public enum SoundGameMode: String, CaseIterable {
    case quiz = "Quiz"
    case blocks = "Blocks"
    case ticTacToe = "TicTacToe"
    case memoryMaze = "Memory Maze"
    case flashcardReview = "Flashcard Review"
    
    public var displayName: String {
        return self.rawValue
    }
    
    public var icon: String {
        switch self {
        case .quiz:
            return "questionmark.circle"
        case .blocks:
            return "square.grid.3x3"
        case .ticTacToe:
            return "grid"
        case .memoryMaze:
            return "brain.head.profile"
        case .flashcardReview:
            return "rectangle.stack"
        }
    }
}
