import Foundation
import SwiftUI
import SQLite


// ai verification
extension QuizViewModel //OBJECTIVE GM-2.1
{
    // processes verify with ai
    func verifyWithAI()
    {

        guard let _question = currentQuestion
        else
        {
            return
        }
        if !(isAnswerCorrect == false)
        {
            return
        }


        isVerifyingWithAI = true

        // start observing download progress
        startObservingDownloadProgress()

        Task
        {
            // quiz shows term and expects definition back
            let _storedAnswer = _question.plainDefinition

            // use MLX Swift for verification
            let _result = await AIEvaluator.shared.verify(userAnswer: userAnswer, storedAnswers: [_storedAnswer])

            await MainActor.run
            {
                self.aiVerificationResult = _result
                self.isVerifyingWithAI = false
                self.isDownloadingAI = false
                self.aiDownloadProgress = 1.0

                // if AI says it's correct, update the answer correctness
                if _result.isCorrect
                {
                    self.isAnswerCorrect = true
                    self.score += 1
                    // clear matchResult to prevent almost modal from reappearing
                    self.matchResult = nil
                    self.almostModalProcessed = true
                    // update the stored correctness
                    if currentQuestionIndex < answerCorrectness.count
                    {
                        answerCorrectness[currentQuestionIndex] = true
                    }
                }
            }
        }
    }

    // observes download progress from AIEvaluator and updates published properties
    private func startObservingDownloadProgress()
    {
        Task
        {
            @MainActor in
            let _evaluator = AIEvaluator.shared

            // check initial state immediately
            self.aiDownloadProgress = _evaluator.downloadProgress
            self.isDownloadingAI = _evaluator.isDownloading

            // only observe if actually downloading
            if !_evaluator.isDownloading && _evaluator.downloadProgress >= 1.0
            {
                return
            }

            while isVerifyingWithAI
            {
                // update progress from evaluator
                self.aiDownloadProgress = _evaluator.downloadProgress
                self.isDownloadingAI = _evaluator.isDownloading

                // check every 50ms for progress updates (more responsive)
                do {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch {
                    // if sleep fails, just continue
                }
                // stop observing if verification is complete or download is done
                if !isVerifyingWithAI || (!_evaluator.isDownloading && _evaluator.downloadProgress >= 1.0)
                {
                    // final update
                    self.aiDownloadProgress = _evaluator.downloadProgress
                    self.isDownloadingAI = _evaluator.isDownloading
                    break
                }
            }
        }
    }
}
