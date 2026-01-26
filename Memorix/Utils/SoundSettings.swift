
import Foundation

// sound settings management
public enum SoundSettings 
{
    // main toggle for all sound effects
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

    // check if sound should play for game mode
    public static func shouldPlaySound(for gameMode: SoundGameMode) -> Bool 
    {
        if !soundEffectsEnabled 
        {
            return false
        }
        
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

    // check if app sounds should play
    public static func shouldPlayAppSound() -> Bool 
    {
        return soundEffectsEnabled
    }
}

// game modes for sound settings
public enum SoundGameMode: String, CaseIterable 
{
    case flashcardReview = "Flashcard Review"
    case quiz = "Quiz"
    case blocks = "Blocks"
    case memoryLadder = "Memory Ladder"
    case ticTacToe = "TicTacToe"
    
    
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
