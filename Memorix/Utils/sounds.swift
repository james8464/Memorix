// humanised
import Foundation
import AppKit

public enum Sound
{
    // plays a duplicate sound
    public static func duplicate()
    {
        playSystemSound(name: "Glass")
    }

    // plays a move sound
    public static func move()
    {
        playSystemSound(name: "Glass")
    }

    // plays a delete sound
    public static func delete()
    {
        playSystemSound(name: "Submarine")
    }

    // plays a folder sound
    public static func newFolder()
    {
        playSystemSound(name: "Glass")
    }

    // plays a set sound
    public static func newSet()
    {
        playSystemSound(name: "Ping")
    }

    // plays an account sound
    public static func createAccount()
    {
        playSystemSound(name: "Hero")
    }

    // plays a save sound
    public static func save()
    {
        playSystemSound(name: "Ping")
    }

    // plays a success sound
    public static func success()
    {
        playSystemSound(name: "Ping")
    }

    // plays a warning sound
    public static func warning()
    {
        playSystemSound(name: "Sosumi")
    }

    // plays an error sound
    public static func error()
    {
        playSystemSound(name: "Basso")
    }

    // plays a blocks placement sound
    public static func blockPlaced()
    {
        playBlocksSound(name: "Purr")
    }

    // plays a blocks answer sound
    public static func correctAnswerBlocks()
    {
        playBlocksSound(name: "Glass")
    }

    // plays a blocks hint sound
    public static func hintActivated()
    {
        playBlocksSound(name: "Ping")
    }

    // plays a tic tac toe move sound
    public static func ticTacToeMove()
    {
        playTicTacToeSound(name: "Bottle")
    }

    // plays a tic tac toe answer sound
    public static func correctAnswerTicTacToe()
    {
        playTicTacToeSound(name: "Glass")
    }

    // plays a quiz correct sound
    public static func correctAnswerQuiz()
    {
        playQuizSound(name: "Frog")
    }

    // plays a quiz wrong sound
    public static func wrongAnswerQuiz()
    {
        playQuizSound(name: "Morse")
    }

    // plays a quiz completion sound
    public static func quizComplete()
    {
        playQuizSound(name: "Hero")
    }

    // plays a review completion sound
    public static func flashcardReviewComplete()
    {
        playFlashcardReviewSound(name: "Hero")
    }

    // plays a memory ladder correct sound
    public static func memoryLadderCorrect()
    {
        playMemoryLadderSound(name: "Glass")
    }

    // plays a memory ladder wrong sound
    public static func memoryLadderWrong()
    {
        playMemoryLadderSound(name: "Morse")
    }

    // plays a memory ladder round sound
    public static func memoryLadderRoundComplete()
    {
        playMemoryLadderSound(name: "Hero")
    }

    // routes system level sounds
    private static func playSystemSound(name: String)
    {
        if shouldPlaySystemSound()
        {
            playMacSound(name: name)
        }
    }

    // routes blocks sounds
    private static func playBlocksSound(name: String)
    {
        if shouldPlayBlocksSound()
        {
            playMacSound(name: name)
        }
    }

    // routes tic tac toe sounds
    private static func playTicTacToeSound(name: String)
    {
        if shouldPlayTicTacToeSound()
        {
            playMacSound(name: name)
        }
    }

    // routes quiz sounds
    private static func playQuizSound(name: String)
    {
        if shouldPlayQuizSound()
        {
            playMacSound(name: name)
        }
    }

    // routes review sounds
    private static func playFlashcardReviewSound(name: String)
    {
        if shouldPlayFlashcardReviewSound()
        {
            playMacSound(name: name)
        }
    }

    // routes memory ladder sounds
    private static func playMemoryLadderSound(name: String)
    {
        if shouldPlayMemoryLadderSound()
        {
            playMacSound(name: name)
        }
    }

    // checks whether should play system sound
    private static func shouldPlaySystemSound() -> Bool
    {
        if UserSession.currentUsername == nil
        {
            return true
        }

        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _systemEnabled = SoundSettings.systemSoundsEnabled
        return _masterEnabled && _systemEnabled
    }

    // checks whether should play blocks sound
    private static func shouldPlayBlocksSound() -> Bool
    {
        if UserSession.currentUsername == nil
        {
            return true
        }

        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _blocksEnabled = SoundSettings.blocksSoundsEnabled
        return _masterEnabled && _blocksEnabled
    }

    // checks whether should play tic tac toe sound
    private static func shouldPlayTicTacToeSound() -> Bool
    {
        if UserSession.currentUsername == nil
        {
            return true
        }

        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _ticTacToeEnabled = SoundSettings.ticTacToeSoundsEnabled
        return _masterEnabled && _ticTacToeEnabled
    }

    // checks whether should play quiz sound
    private static func shouldPlayQuizSound() -> Bool
    {
        if UserSession.currentUsername == nil
        {
            return true
        }

        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _quizEnabled = SoundSettings.quizSoundsEnabled
        return _masterEnabled && _quizEnabled
    }

    // checks whether should play flashcard review sound
    private static func shouldPlayFlashcardReviewSound() -> Bool
    {
        if UserSession.currentUsername == nil
        {
            return true
        }

        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _reviewEnabled = SoundSettings.flashcardReviewSoundsEnabled
        return _masterEnabled && _reviewEnabled
    }

    // checks whether should play memory ladder sound
    private static func shouldPlayMemoryLadderSound() -> Bool
    {
        if UserSession.currentUsername == nil
        {
            return true
        }

        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _memoryLadderEnabled = SoundSettings.memoryLadderSoundsEnabled
        return _masterEnabled && _memoryLadderEnabled
    }

    // plays a mac sound
    private static func playMacSound(name: String)
    {
        let _soundName = NSSound.Name(name)

        if let _sound = NSSound(named: _soundName)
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
