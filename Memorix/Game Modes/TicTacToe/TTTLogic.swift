
import Foundation
import SQLite


// card loading logic

// loads cards from the flashcard set
func loadTicTacToeCardsFromSet(setName: String) -> [Flashcard]
{
    guard let _setURL = UserSession.getSetURL(for: setName)
    else
    {
        return []
    }
    let _cards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setURL)

    // preload all media for cards
    var _allMediaPaths: [String] = []
    for _card in _cards
    {
        if let _termPath = _card.termMediaPath, !_termPath.isEmpty
        {
            _allMediaPaths.append(_termPath)
        }
        if let _defPath = _card.definitionMediaPath, !_defPath.isEmpty
        {
            _allMediaPaths.append(_defPath)
        }
    }
    MediaCache.shared.preloadMedia(paths: _allMediaPaths)

    return _cards
}

// gets a random flashcard from the set
func getRandomTicTacToeFlashcard(setName: String) -> Flashcard?
{
    let _cards = loadTicTacToeCardsFromSet(setName: setName)
    guard !_cards.isEmpty
    else
    {
        return nil
    }
    let _randomIndex = Int.random(in: 0..<_cards.count)
    return _cards[_randomIndex]
}

// question selection logic

// selects flashcard based on tactical score and adaptive selection
func selectTicTacToeQuestion(
    position: TicTacToePosition,
    board: [[TicTacToeCellState]],
    currentPlayer: TicTacToePlayer,
    questionSelector: TTTQuestionSelector,
    flashcardIdMapping: [String: Int],
    sm2Snapshots: [Int: SM2Snapshot],
    userTheta: Double,
    allFlashcards: [Flashcard],
    onSelected: @escaping (Flashcard, Bool) -> Void
)
{
    // calculate tactical score for this position
    let _tacticalScore = questionSelector.calculateTacticalScore(
        board: board,
        position: position,
        player: currentPlayer
    )

    // create flashcard-id tuples
    var _allCandidates: [(flashcard: Flashcard, flashcardId: Int)] = []
    for _flashcard in allFlashcards
    {
        if let _flashcardId = questionSelector.getFlashcardId(
            flashcard: _flashcard,
            mapping: flashcardIdMapping
        )
        {
            _allCandidates.append((flashcard: _flashcard, flashcardId: _flashcardId))
        }
    }

    // get remediation cards
    let _remediationCandidates = questionSelector.getRemediationCards(
        allCards: _allCandidates,
        sm2Data: sm2Snapshots
    )

    // determine question selection strategy
    let _selectedCandidate: (flashcard: Flashcard, flashcardId: Int)?
    let _wasRemediationRequired: Bool

    // high value squares require remediation first
    if _tacticalScore >= 2 && !_remediationCandidates.isEmpty
    {
        // remediation mode select from struggle cards
        _selectedCandidate = questionSelector.selectFlashcard(
            candidates: _remediationCandidates,
            sm2Data: sm2Snapshots,
            userTheta: userTheta,
            targetP: 0.55
        )
        _wasRemediationRequired = true
    }
    else
    {
        // normal adaptive selection based on tactical score
        let targetP = questionSelector.tacticalScoreToTargetP(tacticalScore: _tacticalScore)
        _selectedCandidate = questionSelector.selectFlashcard(
            candidates: _allCandidates,
            sm2Data: sm2Snapshots,
            userTheta: userTheta,
            targetP: targetP
        )
        _wasRemediationRequired = false
    }

    // fallback to random if adaptive selection fails
    if let candidate = _selectedCandidate
    {
        onSelected(candidate.flashcard, _wasRemediationRequired)
    }
    else
    {
        // try to get a random flashcard from the loaded set
        if !allFlashcards.isEmpty
        {
            let _randomIndex = Int.random(in: 0..<allFlashcards.count)
            onSelected(allFlashcards[_randomIndex], false)
        }
    }
}

// answer evaluation logic

// evaluates a user's answer and returns the result
func evaluateTicTacToeAnswer(
    userAnswer: String,
    question: Flashcard,
    position: TicTacToePosition,
    board: [[TicTacToeCellState]],
    currentPlayer: TicTacToePlayer,
    questionSelector: TTTQuestionSelector,
    flashcardIdMapping: [String: Int],
    sm2Snapshots: [Int: SM2Snapshot],
    userTheta: Double,
    wasRemediationRequired: Bool,
    responseTime: TimeInterval,
    gameMode: TicTacToeGameMode,
    onResult: @escaping (EvaluationResult, TTTMove?, Bool) -> Void
)
{
    let _userAnswerTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
    let _correctAnswer = question.plainDefinition

    // use semantic similarity for answer evaluation
    let _result = ManualEvaluator.evaluate(
        userAnswer: _userAnswerTrimmed,
        canonicalAnswers: [_correctAnswer]
    )

    // get flashcard ID for tracking
    let _flashcardId = questionSelector.getFlashcardId(flashcard: question, mapping: flashcardIdMapping)

    // calculate tactical score for this position
    let _tacticalScore = questionSelector.calculateTacticalScore(
        board: board,
        position: position,
        player: currentPlayer
    )

    // track answered question for database updates
    let _shouldTrackQuestion = (gameMode == .playerVsComputer) ||
        (gameMode == .playerVsPlayer && currentPlayer == .x)

    var move: TTTMove? = nil
    if _shouldTrackQuestion
    {
        let isCorrect = _result.decision == .correct
        move = TTTMove(
            position: position,
            flashcardId: _flashcardId,
            isCorrect: isCorrect,
            responseTime: responseTime,
            tacticalScore: _tacticalScore,
            predictedP: _flashcardId.flatMap { sm2Snapshots[$0] }.map { questionSelector.predictedProbability(theta: userTheta, difficulty: $0.avgDifficulty) },
            targetP: wasRemediationRequired ? 0.55 : questionSelector.tacticalScoreToTargetP(tacticalScore: _tacticalScore)
        )
    }

    onResult(_result, move, _shouldTrackQuestion)
}

// database setup logic

// sets up database connection and session tracking
func setupTicTacToeDatabaseAndSession(
    setName: String,
    onSetup: @escaping (Connection?, Int?, Int?, Double, [Int: SM2Snapshot], [String: Int], TTTAIConfig) -> Void
)
{
    do
    {
        _ = try DatabaseManager.ensureDatabaseExists()
    }
    catch
    {
        onSetup(nil, nil, nil, 0.0, [:], [:], TTTAIConfig(depth: 4, tau: 0.5))
        return
    }

    // open database connection
    guard let _db = try? Connection(DatabaseManager.databaseURL.path)
    else
    {
        onSetup(nil, nil, nil, 0.0, [:], [:], TTTAIConfig(depth: 4, tau: 0.5))
        return
    }

    // enable foreign keys
    _ = try? _db.run("PRAGMA foreign_keys = ON;")

    var userId: Int? = nil
    // get user ID from UserSession
    if let username = UserSession.currentUsername
    {
        userId = SetPersistence.dbUserId(for: username, db: _db)
    }

    var setId: Int? = nil
    // read set id from database
    let _sql = """
    SELECT id
    FROM flashcard_sets
    WHERE name = ?
    LIMIT 1;
    """
    let _stmt = try? _db.prepare(_sql, setName)
    if let _row = _stmt?.makeIterator().next()
    {
        // read first column
        if let id = _row[0] as? Int64
        {
            setId = Int(id)
        }
        else if let id = _row[0] as? Int
        {
            setId = id
        }
    }

    var userTheta: Double = 0.0
    var sm2Snapshots: [Int: SM2Snapshot] = [:]
    var flashcardIdMapping: [String: Int] = [:]
    var aiConfig = TTTAIConfig(depth: 4, tau: 0.5)

    // fetch user theta for adaptive AI
    if let userId = userId, let setId = setId
    {
        let _thetaSQL = """
        SELECT user_theta
        FROM set_progress
        WHERE user_id = ?
          AND set_id = ?
        LIMIT 1;
        """
        let _thetaStmt = try? _db.prepare(_thetaSQL, userId, setId)
        if let _row = _thetaStmt?.makeIterator().next()
        {
            // read first column
            if let theta = _row[0] as? Double
            {
                userTheta = theta
            }
            else if let theta = _row[0] as? Int64
            {
                userTheta = Double(theta)
            }
            else if let theta = _row[0] as? Int
            {
                userTheta = Double(theta)
            }
        }

        // configure AI based on user theta
        aiConfig = TTTAIConfig.adaptive(userTheta: userTheta)

        // prefetch SM2 data for adaptive question selection
        let questionSelector = TTTQuestionSelector()
        sm2Snapshots = questionSelector.prefetchFlashcardData(userId: userId, setId: setId)

        // load flashcards and create ID mapping
        let flashcards = loadTicTacToeCardsFromSet(setName: setName)
        flashcardIdMapping = questionSelector.createFlashcardIdMapping(userId: userId, setId: setId, flashcards: flashcards)
    }

    onSetup(_db, userId, setId, userTheta, sm2Snapshots, flashcardIdMapping, aiConfig)
}

// game completion logic

// finishes the game and persists results
func finishTicTacToeGame(
    gameState: TicTacToeGameState,
    gameStats: TTTGameStats,
    gameMoves: [TTTMove],
    aiConfig: TTTAIConfig,
    userId: Int?,
    setId: Int?,
    sessionStarted: Bool,
    sessionEnded: Bool,
    onComplete: @escaping (String?, String?) -> Void
)
{
    // determine result
    let result: String
    switch gameState
    {
    case .won(let player, _):
        result = (player == .x) ? "win" : "loss"
    case .draw:
        result = "draw"
    default:
        result = "draw"
    }

    // persist game using DAO
    if let userId = userId, let setId = setId
    {
        let persistResult = TTTSessionDAO.shared.persistGame(
            userId: userId,
            setId: setId,
            gameStats: gameStats,
            moves: gameMoves,
            result: result,
            aiDepth: aiConfig.depth,
            aiTau: aiConfig.tau
        )

        switch persistResult
        {
        case .success(_):
            // end session tracking
            if sessionStarted, !sessionEnded
            {
                do
                {
                    _ = try DatabaseManager.ensureDatabaseExists()
                }
                catch
                {
                    onComplete("success", nil)
                    return
                }

                // open database connection
                guard let _db = try? Connection(DatabaseManager.databaseURL.path)
                else
                {
                    onComplete("success", nil)
                    return
                }
                // enable foreign keys
                _ = try? _db.run("PRAGMA foreign_keys = ON;")

                // end the session in the database first
                guard TTTSessionDAO.shared.endActiveSessionWithConnection(
                    db: _db,
                    userId: userId,
                    setId: setId
                ) != nil
                else
                {
                    // no active session to end - user likely exited without starting
                    onComplete("success", nil)
                    return
                }

                // then call GameSessionTracker which will check achievements
                GameSessionTracker.shared.endSessionWithConnection(
                    db: _db,
                    userId: userId,
                    setId: setId,
                    mode: GameMode.ticTacToe
                )
            }
            onComplete("success", nil)
        case .failure(let error):
            onComplete("failed", error.message)
        }
    }
    else
    {
        onComplete("success", nil)
    }
}

// almost answer handling logic

// creates a TTTMove for an "almost" answer that was accepted
func createTTTMoveForAlmostAnswer(
    question: Flashcard,
    position: TicTacToePosition,
    board: [[TicTacToeCellState]],
    currentPlayer: TicTacToePlayer,
    questionSelector: TTTQuestionSelector,
    flashcardIdMapping: [String: Int],
    sm2Snapshots: [Int: SM2Snapshot],
    userTheta: Double,
    wasRemediationRequired: Bool,
    responseTime: TimeInterval,
    gameMode: TicTacToeGameMode,
    isAccepted: Bool
) -> (move: TTTMove?, shouldTrack: Bool)
{
    // get flashcard ID for tracking
    let _flashcardId = questionSelector.getFlashcardId(flashcard: question, mapping: flashcardIdMapping)

    // calculate tactical score for this position
    let _tacticalScore = questionSelector.calculateTacticalScore(
        board: board,
        position: position,
        player: currentPlayer
    )

    // track answered question for database updates
    let _shouldTrackQuestion = (gameMode == .playerVsComputer) ||
        (gameMode == .playerVsPlayer && currentPlayer == .x)

    guard _shouldTrackQuestion
    else
    {
        return (nil, false)
    }

    let move = TTTMove(
        position: position,
        flashcardId: _flashcardId,
        isCorrect: isAccepted,
        responseTime: responseTime,
        tacticalScore: _tacticalScore,
        predictedP: _flashcardId.flatMap { sm2Snapshots[$0] }.map { questionSelector.predictedProbability(theta: userTheta, difficulty: $0.avgDifficulty) },
        targetP: wasRemediationRequired ? 0.55 : questionSelector.tacticalScoreToTargetP(tacticalScore: _tacticalScore)
    )

    return (move, true)
}

// session cleanup logic

// handles session cleanup on view disappear
func cleanupTicTacToeSession(
    database: Connection?,
    userId: Int?,
    setId: Int?,
    sessionStarted: Bool,
    sessionEnded: Bool
)
{
    guard let userId = userId, let setId = setId
    else
    {
        return
    }

    if let database = database
    {
        // check if session has any finished games
        let _hasGames = TTTSessionDAO.shared.hasSessionWithGames(db: database, userId: userId, setId: setId)

        if !_hasGames
        {
            // no games finished, delete any empty session
            _ = TTTSessionDAO.shared.deleteEmptySessionWithConnection(db: database, userId: userId, setId: setId)
        }
        else
        {
            // games were finished, end the session normally
            _ = TTTSessionDAO.shared.endActiveSessionWithConnection(db: database, userId: userId, setId: setId)

            // end GameSessionTracker session since games were finished
            if sessionStarted, !sessionEnded
            {
                GameSessionTracker.shared.endSessionWithConnection(db: database, userId: userId, setId: setId, mode: GameMode.ticTacToe)
            }
        }
    }
    else
    {
        // no database connection, use async endSession
        TTTSessionDAO.shared.endSession(userId: userId, setId: setId)
    }
}
