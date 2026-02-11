import Foundation
import AppKit


public enum Sound { //OBJECTIVE SP-2.1
    // processes duplicate
    public static func duplicate() {
        playMacSound(name: "Glass")
    }

    // processes move
    public static func move() {
        playMacSound(name: "Glass")
    }


    // deletes this section
    public static func delete() {
        playMacSound(name: "Submarine")
    }


    // processes new folder
    public static func newFolder() {
        playMacSound(name: "Glass")
    }

    // processes new set
    public static func newSet() {
        playMacSound(name: "Ping")
    }

    // creates account
    public static func createAccount() {
        playMacSound(name: "Hero")
    }


    // saves this section
    public static func save() {
        playMacSound(name: "Ping")
    }

    // processes success
    public static func success() {
        playMacSound(name: "Ping")
    }

    // processes warning
    public static func warning() {
        playMacSound(name: "Sosumi")
    }


    // processes error
    public static func error() {
        playMacSound(name: "Basso")
    }


    // processes block placed
    public static func blockPlaced() {
        playMacSound(name: "Purr")
    }

    // processes correct answer blocks
    public static func correctAnswerBlocks() {
        playMacSound(name: "Glass")
    }

    // processes hint activated
    public static func hintActivated() {
        playMacSound(name: "Ping")
    }


    // processes tic tac toe move
    public static func ticTacToeMove() {
        playMacSound(name: "Bottle")
    }


    // processes correct answer tic tac toe
    public static func correctAnswerTicTacToe() {
        playMacSound(name: "Glass")
    }


    // processes correct answer quiz
    public static func correctAnswerQuiz() {
        playMacSound(name: "Frog")
    }

    // processes wrong answer quiz
    public static func wrongAnswerQuiz() {
        playMacSound(name: "Morse")
    }

    // processes flashcard review complete
    public static func flashcardReviewComplete() {
        playMacSound(name: "Hero")
    }

    // processes memory ladder correct
    public static func memoryLadderCorrect() {
        playMacSound(name: "Glass")
    }


    // processes memory ladder wrong
    public static func memoryLadderWrong() {
        playMacSound(name: "Morse")
    }

    // processes memory ladder round complete
    public static func memoryLadderRoundComplete() {
        playMacSound(name: "Hero")
    }


    // checks whether should play system sound
    private static func shouldPlaySystemSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _systemEnabled = SoundSettings.systemSoundsEnabled
        return _masterEnabled && _systemEnabled
    }


    // checks whether should play blocks sound
    private static func shouldPlayBlocksSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _blocksEnabled = SoundSettings.blocksSoundsEnabled
        return _masterEnabled && _blocksEnabled
    }

    // checks whether should play tic tac toe sound
    private static func shouldPlayTicTacToeSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _tttEnabled = SoundSettings.ticTacToeSoundsEnabled
        return _masterEnabled && _tttEnabled
    }

    // checks whether should play quiz sound
    private static func shouldPlayQuizSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _quizEnabled = SoundSettings.quizSoundsEnabled
        return _masterEnabled && _quizEnabled
    }

    // checks whether should play flashcard review sound
    private static func shouldPlayFlashcardReviewSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _reviewEnabled = SoundSettings.flashcardReviewSoundsEnabled
        return _masterEnabled && _reviewEnabled
    }


    // checks whether should play memory ladder sound
    private static func shouldPlayMemoryLadderSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let _masterEnabled = SoundSettings.soundEffectsEnabled
        let _mlEnabled = SoundSettings.memoryLadderSoundsEnabled
        return _masterEnabled && _mlEnabled
    }

    // processes play mac sound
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
