import Foundation
import AppKit


public enum Sound {
    // handles
    public static func duplicate() {
        playMacSound(name: "Glass")
    }

    // handles
    public static func move() {
        playMacSound(name: "Glass")
    }


    // handles
    public static func delete() {
        playMacSound(name: "Submarine")
    }


    // handles
    public static func newFolder() {
        playMacSound(name: "Glass")
    }

    // handles
    public static func newSet() {
        playMacSound(name: "Ping")
    }

    // handles
    public static func createAccount() {
        playMacSound(name: "Hero")
    }


    // handles
    public static func save() {
        playMacSound(name: "Ping")
    }

    // handles
    public static func success() {
        playMacSound(name: "Ping")
    }

    // handles
    public static func warning() {
        playMacSound(name: "Sosumi")
    }


    // handles
    public static func error() {
        playMacSound(name: "Basso")
    }


    // handles
    public static func blockPlaced() {
        playMacSound(name: "Purr")
    }

    // handles
    public static func correctAnswerBlocks() {
        playMacSound(name: "Glass")
    }

    // handles
    public static func hintActivated() {
        playMacSound(name: "Ping")
    }


    // handles
    public static func ticTacToeMove() {
        playMacSound(name: "Bottle")
    }


    // handles
    public static func correctAnswerTicTacToe() {
        playMacSound(name: "Glass")
    }


    // handles
    public static func correctAnswerQuiz() {
        playMacSound(name: "Frog")
    }

    // handles
    public static func wrongAnswerQuiz() {
        playMacSound(name: "Morse")
    }

    // handles
    public static func flashcardReviewComplete() {
        playMacSound(name: "Hero")
    }

    // handles
    public static func memoryLadderCorrect() {
        playMacSound(name: "Glass")
    }


    // handles
    public static func memoryLadderWrong() {
        playMacSound(name: "Morse")
    }

    // handles
    public static func memoryLadderRoundComplete() {
        playMacSound(name: "Hero")
    }


    // handles
    private static func shouldPlaySystemSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _systemEnabled = SoundSettings.systemSoundsEnabled
        return _masterEnabled && _systemEnabled
    }


    // handles
    private static func shouldPlayBlocksSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _blocksEnabled = SoundSettings.blocksSoundsEnabled
        return _masterEnabled && _blocksEnabled
    }

    // handles
    private static func shouldPlayTicTacToeSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _tttEnabled = SoundSettings.ticTacToeSoundsEnabled
        return _masterEnabled && _tttEnabled
    }

    // handles
    private static func shouldPlayQuizSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _quizEnabled = SoundSettings.quizSoundsEnabled
        return _masterEnabled && _quizEnabled
    }

    // handles
    private static func shouldPlayFlashcardReviewSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _reviewEnabled = SoundSettings.flashcardReviewSoundsEnabled
        return _masterEnabled && _reviewEnabled
    }


    // handles
    private static func shouldPlayMemoryLadderSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _mlEnabled = SoundSettings.memoryLadderSoundsEnabled
        return _masterEnabled && _mlEnabled
    }

    // handles
    private static func playMacSound(name: String) {
        let soundName = NSSound.Name(name)
        if let sound = NSSound(named: soundName) {
            sound.stop()
            sound.play()
            return
        }

        if name == "Basso" || name == "Sosumi" {
            NSSound.beep()
        }
    }
}
