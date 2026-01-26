import Foundation
import AppKit

public enum Sound {
    public static func duplicate() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Glass")
    }

    public static func move() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Glass")
    }

    public static func delete() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Submarine")
    }

    public static func newFolder() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Glass")
    }

    public static func newSet() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Ping")
    }

    public static func createAccount() {
        playMacSound(name: "Hero")
    }

    public static func save() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Ping")
    }

    public static func success() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Ping")
    }

    public static func warning() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Sosumi")
    }

    public static func error() {
        guard shouldPlaySystemSound() else { return }
        playMacSound(name: "Basso")
    }

    public static func blockPlaced() {
        guard shouldPlayBlocksSound() else { return }
        playMacSound(name: "Purr")
    }

    public static func correctAnswerBlocks() {
        guard shouldPlayBlocksSound() else { return }
        playMacSound(name: "Glass")
    }

    public static func hintActivated() {
        guard shouldPlayBlocksSound() else { return }
        playMacSound(name: "Ping")
    }

    public static func ticTacToeMove() {
        guard shouldPlayTicTacToeSound() else { return }
        playMacSound(name: "Bottle")
    }

    public static func correctAnswerTicTacToe() {
        guard shouldPlayTicTacToeSound() else { return }
        playMacSound(name: "Glass")
    }

    public static func correctAnswerQuiz() {
        guard shouldPlayQuizSound() else { return }
        playMacSound(name: "Frog")
    }

    public static func wrongAnswerQuiz() {
        guard shouldPlayQuizSound() else { return }
        playMacSound(name: "Morse")
    }

    public static func flashcardReviewComplete() {
        guard shouldPlayFlashcardReviewSound() else { return }
        playMacSound(name: "Hero")
    }

    public static func memoryLadderCorrect() {
        guard shouldPlayMemoryLadderSound() else { return }
        playMacSound(name: "Glass")
    }

    public static func memoryLadderWrong() {
        guard shouldPlayMemoryLadderSound() else { return }
        playMacSound(name: "Morse")
    }

    public static func memoryLadderRoundComplete() {
        guard shouldPlayMemoryLadderSound() else { return }
        playMacSound(name: "Hero")
    }

    private static func shouldPlaySystemSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let systemEnabled = SoundSettings.systemSoundsEnabled
        return masterEnabled && systemEnabled
    }

    private static func shouldPlayBlocksSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let blocksEnabled = SoundSettings.blocksSoundsEnabled
        return masterEnabled && blocksEnabled
    }

    private static func shouldPlayTicTacToeSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let tttEnabled = SoundSettings.ticTacToeSoundsEnabled
        return masterEnabled && tttEnabled
    }

    private static func shouldPlayQuizSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let quizEnabled = SoundSettings.quizSoundsEnabled
        return masterEnabled && quizEnabled
    }

    private static func shouldPlayFlashcardReviewSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let reviewEnabled = SoundSettings.flashcardReviewSoundsEnabled
        return masterEnabled && reviewEnabled
    }

    private static func shouldPlayMemoryLadderSound() -> Bool {
        if UserSession.currentUsername == nil { return true }
        let masterEnabled = SoundSettings.soundEffectsEnabled
        let mlEnabled = SoundSettings.memoryLadderSoundsEnabled
        return masterEnabled && mlEnabled
    }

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