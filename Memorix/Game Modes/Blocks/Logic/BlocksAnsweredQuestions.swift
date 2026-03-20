import SwiftUI
import SQLite

// records answered questions and updates spaced repetition data
func commitBlocksAnsweredQuestions(answeredQuestions: [(question: Flashcard, isCorrect: Bool)], database: Connection?, userId: Int?, setId: Int?, scheduler: SM2Scheduler, onComplete: @escaping () -> Void) //OBJECTIVE GM-3.5, GM-3.9
{
    guard let _userId = userId, let _setId = setId
    else
    {
        onComplete()
        return
    }
    guard let _database = database
    else
    {
        onComplete()
        return
    }

    // processes each answered question
    for _answeredQuestion in answeredQuestions
    {
        let _question = _answeredQuestion.question
        let _isCorrect = _answeredQuestion.isCorrect

        let _score: Score
        if _isCorrect
        {
            _score = .good
        }
        else
        {
            _score = .blackout
        }

        let _evaluation = Evaluation(score: _score)

        if let _flashcardId = findOrCreateBlocksFlashcard(question: _question, setId: _setId, database: _database)
        {
            scheduler.updateProgress(database: _database, for: Int(_flashcardId), userId: _userId, evaluation: _evaluation)
        }
    }

    onComplete()
}
