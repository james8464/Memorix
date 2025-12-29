// humanised

import Foundation
import AppKit

public enum Sound
{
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

    // play sound for creating new set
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

    // play special sound for creating account
    public static func createAccount()
    {
        playMacSound(
            name: "Hero"
        )
    }

    // play sound for save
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

    // play sound when there is success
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

    // play warning sound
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

    // play error sound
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

    // play sound for block placed in blocks game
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

    // play sound for correct answer in blocks game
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

    // play sound when hint is activated in blocks game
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

    // play sound for move in tic tac toe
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

     // play sound for correct answer in tic tac toe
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

     // play sound for correct answer in quiz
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

     // play sound for wrong answer in quiz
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

     // play sound when flashcard review session ends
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

     // play sound for memory ladder game events
     public static func memoryLadderCorrect()
     {
         guard shouldPlayMemoryLadderSound()
         else
         {
             return
         }
         playMacSound(
             name: "Glass"
         )
     }

     // play sound for memory ladder wrong answer
     public static func memoryLadderWrong()
     {
         guard shouldPlayMemoryLadderSound()
         else
         {
             return
         }
         playMacSound(
             name: "Morse"
         )
     }

     // play sound when memory ladder round completes
     public static func memoryLadderRoundComplete()
     {
         guard shouldPlayMemoryLadderSound()
         else
         {
             return
         }
         playMacSound(
             name: "Hero"
         )
     }


    // check if system sounds should be played
    private static func shouldPlaySystemSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and system sounds toggle
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _systemEnabled = SoundSettings.systemSoundsEnabled
        return _masterEnabled && _systemEnabled
    }

    // check if blocks game sounds should be played
    private static func shouldPlayBlocksSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and blocks sounds toggle
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _blocksEnabled = SoundSettings.blocksSoundsEnabled
        return _masterEnabled && _blocksEnabled
    }

    // check if tic tac toe game sounds should be played
    private static func shouldPlayTicTacToeSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and tic tac toe sounds toggle
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _tttEnabled = SoundSettings.ticTacToeSoundsEnabled
        return _masterEnabled && _tttEnabled
    }

    // check if quiz game sounds should be played
    private static func shouldPlayQuizSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and quiz sounds toggle
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _quizEnabled = SoundSettings.quizSoundsEnabled
        return _masterEnabled && _quizEnabled
    }

    // check if flashcard review game sounds should be played
    private static func shouldPlayFlashcardReviewSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and flashcard review sounds toggle
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _reviewEnabled = SoundSettings.flashcardReviewSoundsEnabled
        return _masterEnabled && _reviewEnabled
    }

    // check if memory ladder game sounds should be played
    private static func shouldPlayMemoryLadderSound() -> Bool
    {
        // if no user logged in, always play sounds
        if UserSession.currentUsername == nil
        {
            return true
        }
        
        // check both master toggle and memory ladder sounds toggle
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _mlEnabled = SoundSettings.memoryLadderSoundsEnabled
        return _masterEnabled && _mlEnabled
    }


    // play a sound by name with fallback to system beep for errors
    private static func playMacSound(name: String)
    {
        // try to create the sound object
        let _soundName = NSSound.Name(name)
        if let _sound = NSSound(named: _soundName)
        {
            // stop any existing playback and start fresh
            _sound.stop()
            _sound.play()
            return
        }

        // fallback to system beep for error/warning sounds
        if name == "Basso" || name == "Sosumi"
        {
            NSSound.beep()
        }
    }
}