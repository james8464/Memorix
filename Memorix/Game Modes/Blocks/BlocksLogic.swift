
import SwiftUI
import SQLite



// creates a block shape without colour
func createBlock(ofType type: BlockShapeType) -> BlockShape
{
    // selects the correct block shape for the given type
    switch type
    {
        case .single:
            return SingleBlock()
            
        case .twoHorizontal:
            return TwoBlockShape()
            
        case .threeHorizontal:
            return ThreeBlockShape()
            
        case .fourHorizontal:
            return FourBlockShape()
            
        case .fiveHorizontal:
            return FiveBlockShape()
            
        case .lShape:
            return LBlockShape()
            
        case .tShape:
            return TBlockShape()
            
        case .square:
            return SquareBlockShape()
            
        case .zShape:
            return ZBlockShape()
            
        case .plusShape:
            return PlusBlockShape()
            
        case .corner:
            return CornerBlockShape()
            
        case .step:
            return StepBlockShape()
    }
}


// creates a coloured block shape
func createBlockWithColor(ofType type: BlockShapeType, color: Color) -> BlockShape
{
    // selects the correct coloured block shape for the given type
    switch type
    {
        case .single:
            return SingleBlockWithColor(color: color)
            
        case .twoHorizontal:
            return TwoBlockShapeWithColor(color: color)
            
        case .threeHorizontal:
            return ThreeBlockShapeWithColor(color: color)
            
        case .fourHorizontal:
            return FourBlockShapeWithColor(color: color)
            
        case .fiveHorizontal:
            return FiveBlockShapeWithColor(color: color)
            
        case .lShape:
            return LBlockShapeWithColor(color: color)
            
        case .tShape:
            return TBlockShapeWithColor(color: color)
            
        case .square:
            return SquareBlockShapeWithColor(color: color)
            
        case .zShape:
            return ZBlockShapeWithColor(color: color)
            
        case .plusShape:
            return PlusBlockShapeWithColor(color: color)
            
        case .corner:
            return CornerBlockShapeWithColor(color: color)
            
        case .step:
            return StepBlockShapeWithColor(color: color)
    }
}
    

// builds a random selection of block shapes
func generateRandomBlocks(count: Int = 3) -> [BlockShape]
{
    let _allTypes = BlockShapeType.allCases
    let _shuffledTypes = _allTypes.shuffled()
    let _selectedTypes = Array(_shuffledTypes.prefix(count))

    var _result: [BlockShape] = []

    // creates a block for each selected type
    for _type in _selectedTypes
    {
        let _block = createBlock(ofType: _type)
        _result.append(_block)
    }

    return _result
}

// builds random blocks with evenly distributed colours
func generateRandomBlocksWithUniqueColors(count: Int = 3) -> [BlockShape]
{
    let _allTypes = BlockShapeType.allCases
    let _selectedTypes = Array(_allTypes.shuffled().prefix(count))

    let _availableColors = AppColors.blockColors.shuffled()

    var _selectedColors: [Color] = []
    let _maxCount = min(count, _availableColors.count)

    // assigns unique colours where possible
    for _i in 0..<_maxCount
    {
        _selectedColors.append(_availableColors[_i])
    }

    // reuses colours if more blocks are needed
    while _selectedColors.count < count
    {
        let _colorIndex = _selectedColors.count % _availableColors.count
        _selectedColors.append(_availableColors[_colorIndex])
    }

    var _result: [BlockShape] = []
    var _index = 0

    for _type in _selectedTypes
    {
        let _color = _selectedColors[_index]
        let _block = createBlockWithColor(ofType: _type, color: _color)
        _result.append(_block)
        _index += 1
    }

    return _result
}

// creates a block with a colour not already used
func generateBlockWithUniqueColor(excluding excludedColors: [Color]) -> BlockShape
{
    let _allTypes = BlockShapeType.allCases

    let _randomType: BlockShapeType
    if let _type = _allTypes.randomElement()
    {
        _randomType = _type
    }
    else
    {
        _randomType = .single
    }

    let _allColors = AppColors.blockColors

    var _selectedColor: Color
    if let _color = _allColors.randomElement()
    {
        _selectedColor = _color
    }
    else
    {
        _selectedColor = AppColors.defaultBlockColor
    }

    // retries colour selection until an unused colour is found
    var _attempts = 0
    while excludedColors.contains(_selectedColor) && _attempts < 10
    {
        if let _newColor = _allColors.randomElement()
        {
            _selectedColor = _newColor
        }
        else
        {
            _selectedColor = AppColors.defaultBlockColor
        }
        _attempts += 1
    }

    return createBlockWithColor(ofType: _randomType, color: _selectedColor)
}

// resolves or inserts a flashcard row and returns its id
func ensureBlocksFlashcardId(
    question: Flashcard,
    database: Connection?,
    setId: Int?
) -> Int64?
{
    guard let _db = database, let _setId = setId
    else
    {
        return nil
    }

    let _term = question.plainTerm
    let _definition = question.plainDefinition

    guard !_term.isEmpty, !_definition.isEmpty
    else
    {
        return nil
    }

    var _flashcardId: Int64 = 0

    // checks whether the flashcard already exists
    let _sqlFind =
    """
    SELECT id
    FROM flashcards
    WHERE set_id=? AND term=? AND definition=?
    LIMIT 1;
    """

    let _findStmt = try? _db.prepare(_sqlFind, _setId, _term, _definition)

    if let _row = _findStmt?.makeIterator().next()
    {
        if let _id = _row[0] as? Int64
        {
            _flashcardId = _id
        }
        else if let _id = _row[0] as? Int
        {
            _flashcardId = Int64(_id)
        }
    }

    // inserts a new flashcard when none is found
    if _flashcardId == 0
    {
        let _nextIdOption = DatabaseManager.nextAvailableId(
            db: _db,
            table: "flashcards"
        )

        let _nextId = _nextIdOption ?? 1

        let _insertSql =
        """
        INSERT INTO flashcards (id, set_id, term, definition)
        VALUES (?,?,?,?);
        """

        do
        {
            try _db.run(_insertSql, _nextId, _setId, _term, _definition)
            _flashcardId = Int64(_nextId)
        }
        catch
        {
            return nil
        }
    }

    if _flashcardId == 0
    {
        return nil
    }

    return _flashcardId
}

// records answered questions and updates spaced repetition data
func commitBlocksAnsweredQuestions(
    answeredQuestions: [(question: Flashcard, isCorrect: Bool)],
    database: Connection?,
    userId: Int?,
    setId: Int?,
    scheduler: SM2Scheduler,
    onComplete: @escaping () -> Void
)
{
    guard let _userId = userId, let _setId = setId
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

        if let _flashcardId = ensureBlocksFlashcardId(
            question: _question,
            database: database,
            setId: _setId
        ),
        let _db = database
        {
            scheduler.updateProgressWithConnection(
                db: _db,
                for: Int(_flashcardId),
                userId: _userId,
                evaluation: _evaluation
            )
        }
    }

    onComplete()
}

// prepares the database and loads session data for blocks mode
func setupBlocksDatabaseAndSession(
    setName: String,
    blocksDAO: BlocksSessionDAO,
    onSetup: @escaping (Connection?, Int?, Int?, Int, [String: Int], [Int: AdaptiveCardSelector.SM2Snapshot]) -> Void
)
{
    do
    {
        _ = try DatabaseManager.ensureDatabaseExists()
    }
    catch
    {
        onSetup(nil, nil, nil, 0, [:], [:])
        return
    }

    guard let _db = try? Connection(DatabaseManager.databaseURL.path)
    else
    {
        onSetup(nil, nil, nil, 0, [:], [:])
        return
    }

    // resolves the current user id when logged in
    var _userId: Int? = nil
    if let _username = UserSession.currentUsername
    {
        _userId = SetPersistence.dbUserId(for: _username, db: _db)
    }

    // resolves the set id for the provided set name
    var _setId: Int? = nil

    let _sql =
    """
    SELECT id
    FROM flashcard_sets
    WHERE name=?
    LIMIT 1;
    """

    let _stmt = try? _db.prepare(_sql, setName)

    if let _row = _stmt?.makeIterator().next()
    {
        if let _id = _row[0] as? Int64
        {
            _setId = Int(_id)
        }
        else if let _id = _row[0] as? Int
        {
            _setId = _id
        }
    }

    var _highScore = 0

    // starts a session when both user and set are available
    if let _userId = _userId, let _setId = _setId
    {
        _ = blocksDAO.startSession(userId: _userId, setId: _setId)
        _highScore = blocksDAO.getHighScore(userId: _userId, setId: _setId)

        // loads set flashcards so ids and sm2 data can be preloaded
        guard let _setURL = UserSession.getSetURL(for: setName)
        else
        {
            onSetup(_db, _userId, _setId, _highScore, [:], [:])
            return
        }

        let _allCards = MarkupParser.loadFlashcardsFromJSON(fileURL: _setURL)

        let _flashcardIdMapping = AdaptiveCardSelector.createFlashcardIdMapping(
            userId: _userId,
            setId: _setId,
            flashcards: _allCards
        )

        let _sm2Snapshots = AdaptiveCardSelector.prefetchSM2Data(
            userId: _userId,
            setId: _setId
        )

        onSetup(_db, _userId, _setId, _highScore, _flashcardIdMapping, _sm2Snapshots)
        return
    }

    onSetup(_db, _userId, _setId, _highScore, [:], [:])
}

// finalises the session and persists game results
func finishBlocksGame(
    answeredQuestions: [(question: Flashcard, isCorrect: Bool)],
    database: Connection?,
    userId: Int?,
    setId: Int?,
    sessionStarted: Bool,
    sessionEnded: Bool,
    finalScore: Int,
    blocksPlaced: Int,
    linesCleared: Int,
    hintsRemaining: Int,
    placementJSON: String,
    blocksDAO: BlocksSessionDAO,
    scheduler: SM2Scheduler,
    onComplete: @escaping (Bool, Int) -> Void
)
{
    guard let userId = userId, let setId = setId
    else
    {
        onComplete(false, 0)
        return
    }
    // updates flashcard progress based on answers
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

        if let _flashcardId = ensureBlocksFlashcardId(
            question: _question,
            database: database,
            setId: setId
        ),
        let _db = database
        {
            scheduler.updateProgressWithConnection(
                db: _db,
                for: Int(_flashcardId),
                userId: userId,
                evaluation: _evaluation
            )
        }
    }
    // ensures the session is valid before saving results
    guard sessionStarted, !sessionEnded
    else
    {
        onComplete(false, 0)
        return
    }
    do
    {
        _ = try DatabaseManager.ensureDatabaseExists()
    }
    catch
    {
        onComplete(false, 0)
        return
    }
    guard let db = try? Connection(DatabaseManager.databaseURL.path) else
    {
        onComplete(false, 0)
        return
    }
    _ = try? db.run("PRAGMA foreign_keys = ON;")
    var questionsCorrect = 0
    for item in answeredQuestions
    {
        if item.isCorrect
        {
            questionsCorrect += 1
        }
    }
    let result = blocksDAO.completeSessionWithConnection(
        db: db,
        userId: userId,
        setId: setId,
        finalScore: finalScore,
        blocksPlaced: blocksPlaced,
        linesCleared: linesCleared,
        hintsUsed: 3 - hintsRemaining,
        questionsCorrect: questionsCorrect,
        questionsTotal: answeredQuestions.count,
        placementData: placementJSON
    )
    switch result
    {
        case .success(_):
            GameSessionTracker.shared.endSessionWithConnection(
                db: db,
                userId: userId,
                setId: setId,
                mode: .blocks
            )
            onComplete(true, finalScore)
        case .failure(_):
            onComplete(false, 0)
    }
}

// loads aggregated performance data for blocks mode
func loadBlocksSummary(
    userId: Int,
    setId: Int,
    blocksPlaced: Int,
    linesCleared: Int,
    finalScore: Int,
    onComplete: @escaping (BlocksSummary) -> Void
)
{
    do
    {
        _ = try DatabaseManager.ensureDatabaseExists()
    }
    catch
    {
        onComplete(BlocksSummary(
            totalBlocksPlaced: blocksPlaced,
            totalLinesCleared: linesCleared,
            finalScore: finalScore,
            sessionsCountBlocks: 0,
            avgTimeTakenBlocks: 0.0
        ))
        return
    }
    guard let db = try? Connection(DatabaseManager.databaseURL.path) else
    {
        onComplete(BlocksSummary(
            totalBlocksPlaced: blocksPlaced,
            totalLinesCleared: linesCleared,
            finalScore: finalScore,
            sessionsCountBlocks: 0,
            avgTimeTakenBlocks: 0.0
        ))
        return
    }
    _ = try? db.run("PRAGMA foreign_keys = ON;")
    var _sessionsCountBlocks: Int = 0
    var _avgTimeTakenBlocks: Double = 0.0
    // fetches stored summary values for the set
    let sql =
    """
    SELECT sessions_count_blocks, avg_time_taken_blocks
    FROM set_progress
    WHERE user_id=? AND set_id=?
    LIMIT 1;
    """
    let stmt = try? db.prepare(sql, userId, setId)
    if let row = stmt?.makeIterator().next()
    {
        if let count = row[0] as? Int64
        {
            _sessionsCountBlocks = Int(count)
        }
        else if let count = row[0] as? Int
        {
            _sessionsCountBlocks = count
        }
        if let avg = row[1] as? Double
        {
            _avgTimeTakenBlocks = avg
        }
        else if let avg = row[1] as? Int64
        {
            _avgTimeTakenBlocks = Double(avg)
        }
        else if let avg = row[1] as? Int
        {
            _avgTimeTakenBlocks = Double(avg)
        }
    }
    onComplete(BlocksSummary(
        totalBlocksPlaced: blocksPlaced,
        totalLinesCleared: linesCleared,
        finalScore: finalScore,
        sessionsCountBlocks: _sessionsCountBlocks,
        avgTimeTakenBlocks: _avgTimeTakenBlocks
    ))
}

// looks up a flashcard id using term and definition
func findBlocksFlashcard(term: String, definition: String, setId: Int, database: Connection) -> Int64?
{
    let sql =
    """
    SELECT id
    FROM flashcards
    WHERE set_id=? AND term=? AND definition=?
    LIMIT 1;
    """
    let stmt = try? database.prepare(sql, setId, term, definition)
    if let row = stmt?.makeIterator().next()
    {
        if let id = row[0] as? Int64
        {
            return id
        }
        else if let id = row[0] as? Int
        {
            return Int64(id)
        }
    }
    return nil
}

// inserts a new flashcard row
func createBlocksFlashcard(term: String, definition: String, setId: Int, database: Connection) -> Int64?
{
    guard let nextId = DatabaseManager.nextAvailableId(db: database, table: "flashcards")
    else
    {
        return nil
    }
    let sql =
    """
    INSERT INTO flashcards (id, set_id, term, definition)
    VALUES (?,?,?,?);
    """
    do
    {
        try database.run(sql, nextId, setId, term, definition)
        return nextId
    }
    catch
    {
        return nil
    }
}

// finds an existing flashcard or creates a new one
func findOrCreateBlocksFlashcard(question: Flashcard, setId: Int?, database: Connection?) -> Int64?
{
    guard let database = database, let setId = setId
    else
    {
        return nil
    }
    let term = question.plainTerm
    let definition = question.plainDefinition
    if let existingId = findBlocksFlashcard(term: term, definition: definition, setId: setId, database: database)
    {
        return existingId
    }
    return createBlocksFlashcard(term: term, definition: definition, setId: setId, database: database)
}


