import Foundation
import AppKit

// centralised sound effects for common app actions
public enum Sound
{

    // plays sound when duplicating something
    public static func duplicate()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Glass"
        )
    }

    // plays sound when moving something
    public static func move()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Glass"
        )
    }

    // plays sound when deleting something
    public static func delete()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Submarine"
        )
    }

    // plays sound for creating new folder
    public static func newFolder()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Glass"
        )
    }

    // plays sound for creating new set
    public static func newSet()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Ping"
        )
    }

    // plays special sound for creating account
    public static func createAccount()
    {
        playMacSound(
            name: "Hero"
        )
    }

    // plays sound for save
    public static func save()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Ping"
        )
    }

    // plays sound when there is success
    public static func success()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Ping"
        )
    }

    // plays warning sound
    public static func warning()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Sosumi"
        )
    }

    // plays error sound
    public static func error()
    {
        guard shouldPlaySystemSound()
        else
        {
            return
        }
        playMacSound(
            name: "Basso"
        )
    }

    // plays sound for block placed in blocks game
    public static func blockPlaced()
    {
        guard shouldPlayBlocksSound()
        else
        {
            return
        }
        playMacSound(
            name: "Purr"
        )
    }

    // plays sound for correct answer in blocks game
    public static func correctAnswerBlocks()
    {
        guard shouldPlayBlocksSound()
        else
        {
            return
        }
        playMacSound(
            name: "Glass"
        )
    }

    // plays sound when hint is activated in blocks game
    public static func hintActivated()
    {
        guard shouldPlayBlocksSound()
        else
        {
            return
        }
        playMacSound(
            name: "Ping"
        )
    }

    // plays sound for move in tic tac toe
    public static func ticTacToeMove()
    {
        guard shouldPlayTicTacToeSound()
        else
        {
            return
        }
        playMacSound(
            name: "Bottle"
        )
    }

     // plays sound for correct answer in tic tac toe
     public static func correctAnswerTicTacToe()
     {
         guard shouldPlayTicTacToeSound()
         else
         {
             return
         }
         playMacSound(
             name: "Glass"
         )
     }

     // plays sound for correct answer in quiz
     public static func correctAnswerQuiz()
     {
         guard shouldPlayQuizSound()
         else
         {
             return
         }
         playMacSound(
             name: "Frog"
         )
     }

     // plays sound for wrong answer in quiz
     public static func wrongAnswerQuiz()
     {
         guard shouldPlayQuizSound()
         else
         {
             return
         }
         playMacSound(
             name: "Morse"
         )
     }

     // plays sound when flashcard review session ends
     public static func flashcardReviewComplete()
     {
         guard shouldPlayFlashcardReviewSound()
         else
         {
             return
         }
         playMacSound(
             name: "Hero"
         )
     }


    // checks if system sounds should be played
    private static func shouldPlaySystemSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and system sounds toggle
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let systemEnabled = SoundSettings.systemSoundsEnabled
        return masterEnabled && systemEnabled
    }

    // checks if blocks game sounds should be played
    private static func shouldPlayBlocksSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and blocks sounds toggle
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let blocksEnabled = SoundSettings.blocksSoundsEnabled
        return masterEnabled && blocksEnabled
    }

    // checks if tic tac toe game sounds should be played
    private static func shouldPlayTicTacToeSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and tic tac toe sounds toggle
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let tttEnabled = SoundSettings.ticTacToeSoundsEnabled
        return masterEnabled && tttEnabled
    }

    // checks if quiz game sounds should be played
    private static func shouldPlayQuizSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and quiz sounds toggle
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let quizEnabled = SoundSettings.quizSoundsEnabled
        return masterEnabled && quizEnabled
    }

    // checks if flashcard review game sounds should be played
    private static func shouldPlayFlashcardReviewSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and flashcard review sounds toggle
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let reviewEnabled = SoundSettings.flashcardReviewSoundsEnabled
        return masterEnabled && reviewEnabled
    }


    // plays a sound by name with fallback to system beep for errors
    private static func playMacSound(name: String)
    {
        // try to create the sound object
        let soundName = NSSound.Name(name)
        if let sound = NSSound(named: soundName)
        {
            // stop any existing playback and start fresh
            sound.stop()
            sound.play()
            return
        }

        // fallback to system beep for error/warning sounds
        if name == "Basso" || name == "Sosumi"
        {
            NSSound.beep()
        }
    }
}