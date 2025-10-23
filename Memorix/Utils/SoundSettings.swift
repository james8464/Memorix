import Foundation

/// Manages sound effect settings and preferences
public enum SoundSettings {
    
    // MARK: - UserDefaults Keys (Legacy - no longer used)
    // All sound settings now use UserSettings JSON file instead of UserDefaults
    
    // MARK: - Public Properties
    
    /// Master toggle for all sound effects
    public static var soundEffectsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.soundEffectsEnabled
        }
        set {
            UserSettingsManager.shared.settings.soundEffectsEnabled = newValue
        }
    }
    
    /// System sounds (move, copy, paste, etc.)
    public static var systemSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.systemSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.systemSoundsEnabled = newValue
        }
    }
    
    /// Quiz game mode sounds
    public static var quizSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.quizSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.quizSoundsEnabled = newValue
        }
    }
    
    /// Blocks game mode sounds
    public static var blocksSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.blocksSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.blocksSoundsEnabled = newValue
        }
    }
    
    /// TicTacToe game mode sounds
    public static var ticTacToeSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.ticTacToeSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.ticTacToeSoundsEnabled = newValue
        }
    }
    
    /// Memory Ladder game mode sounds
    public static var memoryLadderSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.memoryLadderSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.memoryLadderSoundsEnabled = newValue
        }
    }
    
    /// Flashcard Review game mode sounds
    public static var flashcardReviewSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.flashcardReviewSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.flashcardReviewSoundsEnabled = newValue
        }
    }
    
    /// Testing game mode sounds
    public static var testingSoundsEnabled: Bool {
        get {
            return UserSettingsManager.shared.settings.testingSoundsEnabled
        }
        set {
            UserSettingsManager.shared.settings.testingSoundsEnabled = newValue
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
        case .memoryLadder:
            return memoryLadderSoundsEnabled
        case .flashcardReview:
            return flashcardReviewSoundsEnabled
        case .testing:
            return testingSoundsEnabled
        }
    }
    
    /// Check if general app sounds should play
    public static func shouldPlayAppSound() -> Bool {
        return soundEffectsEnabled
    }
}


// MARK: - Sound Game Mode Enum

public enum SoundGameMode: String, CaseIterable {
    case quiz = "Quiz"
    case blocks = "Blocks"
    case ticTacToe = "TicTacToe"
    case memoryLadder = "Memory Ladder"
    case flashcardReview = "Flashcard Review"
    case testing = "Testing"
    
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
        case .memoryLadder:
            return "brain.head.profile"
        case .flashcardReview:
            return "rectangle.stack"
        case .testing:
            return "pencil.and.outline"
        }
    }
}
