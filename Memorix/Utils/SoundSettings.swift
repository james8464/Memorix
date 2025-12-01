import Foundation

// manages sound effect settings and preferences
public enum SoundSettings 
{
    
    // MARK: - legacy stuff (no longer used)
    // all sound settings now use UserSettings JSON file instead of UserDefaults
    
    // MARK: - sound toggles
    
    // master toggle for all sound effects
    public static var soundEffectsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.soundEffectsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.soundEffectsEnabled = newValue
        }
    }
    
    // system sounds (move, copy, paste, etc.)
    public static var systemSoundsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.systemSoundsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.systemSoundsEnabled = newValue
        }
    }
    
    // quiz game mode sounds
    public static var quizSoundsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.quizSoundsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.quizSoundsEnabled = newValue
        }
    }
    
    // blocks game mode sounds
    public static var blocksSoundsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.blocksSoundsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.blocksSoundsEnabled = newValue
        }
    }
    
    // tic tac toe game mode sounds
    public static var ticTacToeSoundsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.ticTacToeSoundsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.ticTacToeSoundsEnabled = newValue
        }
    }
    
    // memory ladder game mode sounds
    public static var memoryLadderSoundsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.memoryLadderSoundsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.memoryLadderSoundsEnabled = newValue
        }
    }
    
    // flashcard review game mode sounds
    public static var flashcardReviewSoundsEnabled: Bool 
    {
        get 
        {
            let settings = UserSettingsManager.shared.settings
            return settings.flashcardReviewSoundsEnabled
        }
        set 
        {
            UserSettingsManager.shared.settings.flashcardReviewSoundsEnabled = newValue
        }
    }
    
    
    // MARK: - helper methods
    
    // check if a specific game mode sound should play
    public static func shouldPlaySound(for gameMode: SoundGameMode) -> Bool 
    {
        // if master toggle is off, no sounds play
        if !soundEffectsEnabled 
        {
            return false
        }
        
        // check the specific game mode setting
        switch gameMode 
        {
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
        }
    }
    
    // check if general app sounds should play
    public static func shouldPlayAppSound() -> Bool 
    {
        return soundEffectsEnabled
    }
}


// MARK: - game mode enum

public enum SoundGameMode: String, CaseIterable 
{
    case quiz = "Quiz"
    case blocks = "Blocks"
    case ticTacToe = "TicTacToe"
    case memoryLadder = "Memory Ladder"
    case flashcardReview = "Flashcard Review"
    
    
    public var displayName: String 
    {
        return self.rawValue
    }
    
    public var icon: String 
    {
        switch self 
        {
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
        }
    }
}
