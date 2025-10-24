import SwiftUI
import Foundation
import SQLite3

fileprivate let sqlLiteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)


struct BlocksView : View
{
    // main state and flashcard/game objects
    let set: FlashcardSet
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var _dismiss
    @State private var _grid: [[Color?]] = Array(repeating: Array(repeating: nil, count: 10), count: 10)
    @State private var _availableBlocks: [BlockShape?] = Array(repeating: nil, count: 3)
    @State private var _shakeBlockHolder = false
    @State private var _clearingCells: Set<GridPosition> = []
    @StateObject private var _gameState = GameStateManager.shared
    @State private var _showResults = false
    @State private var _gameOver = false
    @State private var _blocksPlaced = 0
    @State private var _linesCleared = 0
    @State private var _sessionStarted = false
    @State private var _sessionUserId: Int? = nil
    @State private var _sessionSetId: Int? = nil
    @State private var _sessionEnded = false
    @State private var _gameStartTime: Date = Date()
    @State private var _summaryData: BlocksSummary? = nil
    private let _scheduler = SM2Scheduler()
    @State private var _database: OpaquePointer?
    @State private var _answeredQuestions: [(question: Flashcard, isCorrect: Bool)] = []
    @State private var _showQuestionPopup = false
    @State private var _currentQuestion: Flashcard?
    @State private var _userAnswer = ""
    @State private var _isAnswerCorrect: Bool?
    @State private var _isAnswerAlmost = false
    @State private var _isWaitingForDelay = false
    @State private var _isAnimatingOut = false
    @State private var _isAnimatingIn = false
    @State private var _matchResult: EvaluationResult?
    @State private var _showAlmostModal = false
    @State private var _almostModalProcessed = false
    

    // returns board background colour
    private var backgroundColor : Color
    {
        AppColors.background
    }

    // returns inference for board
    private var boardColor : Color
    {
        AppColors.lightBackground
    }

    // returns empty cell colour
    private var cellEmptyColor : Color
    {
        AppColors.subtleBackground
    }

    // returns filled cell colour
    private var cellFilledColor : Color
    {
        .accentColor
    }

    // generates new block shapes as required
    // counts empty block slots, generates for empty slots only
    private func generateNewBlocks( )
    {
        let _emptySlots = _availableBlocks.enumerated( ).compactMap
        {
            idx, block in block == nil ? idx : nil
        }
        if _emptySlots.count == 3
        {
            let _newBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
            for ( idx, block ) in _newBlocks.enumerated( )
            {
                _availableBlocks[ idx ] = block
            }
        }
        else
        {
            var _existingColors = _availableBlocks.compactMap { $0?.color }
            for idx in _emptySlots
            {
                let _newBlock = generateBlockWithUniqueColor( excluding : _existingColors )
                _availableBlocks[ idx ] = _newBlock
                _existingColors.append( _newBlock.color )
            }
        }
    }

    // shows question popup when all blocks placed
    private func checkIfAllBlocksUsed( )
    {
        if _availableBlocks.allSatisfy( { $0 == nil } )
        {
            displayQuestionPopup( )
        }
    }

    // loads all flashcards for current set
    private func loadCardsFromSet( ) -> [ Flashcard ]
    {
        guard let _setUrl = UserSession.getSetURL( for : set.name )
        else { return [ ] }
        return MarkupParser.loadFlashcardsFromJSON( fileURL : _setUrl )
    }

    // fetches a random flashcard for quiz
    private func getRandomFlashcard( ) -> Flashcard?
    {
        let _cards = loadCardsFromSet( )
        guard !_cards.isEmpty
        else { return nil }
        let _index = Int.random( in : 0..<_cards.count )
        return _cards[ _index ]
    }

    // shows the short popup quiz
    private func displayQuestionPopup( )
    {
        guard let _question = getRandomFlashcard( )
        else { return }
        _currentQuestion = _question
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isAnswerAlmost = false
        _isWaitingForDelay = false
        _isAnimatingOut = false
        _isAnimatingIn = false
        _showQuestionPopup = true
        withAnimation( .easeOut( duration : 0.3 ) )
        {
            _isAnimatingIn = true
        }
    }

    // evaluates the answer for current question
    private func checkAnswer( )
    {
        guard let _question = _currentQuestion
        else { return }
        let _given = _userAnswer.trimmingCharacters( in : .whitespacesAndNewlines )
        let _correct = _question.plainDefinition
        
        // Use semantic similarity for answer evaluation
        let result = AnswerEvaluator.evaluate(
            userAnswer: _given,
            canonicalAnswers: [_correct]
        )
        _matchResult = result
        
        // Handle different evaluation results
        switch result.decision
        {
        case .correct:
            _isAnswerCorrect = true
            _answeredQuestions.append( ( question : _question, isCorrect : true ) )
            proceedWithCorrectAnswer()
            
        case .almost:
            // Show blocking modal for user to Accept/Reject
            _isAnswerCorrect = nil
            _almostModalProcessed = false
            _showAlmostModal = true
            return
            
        case .incorrect:
            _isAnswerCorrect = false
            _answeredQuestions.append( ( question : _question, isCorrect : false ) )
            proceedWithIncorrectAnswer()
        }
    }
    
    // Proceed with correct answer animation and logic
    private func proceedWithCorrectAnswer() {
        Sound.correctAnswerBlocks( )
        _isWaitingForDelay = true
        DispatchQueue.main.asyncAfter(
            deadline : .now( ) + 0.5
        )
        {
            withAnimation( .easeInOut( duration : 0.3 ) )
            {
                _isAnimatingOut = true
            }
            DispatchQueue.main.asyncAfter(
                deadline : .now( ) + 0.3
            )
            {
                _showQuestionPopup = false
                _isAnimatingOut = false
                generateNewBlocks( )
                _isWaitingForDelay = false
            }
        }
    }
    
    // Proceed with incorrect answer flow
    private func proceedWithIncorrectAnswer() {
        _isWaitingForDelay = true
        DispatchQueue.main.asyncAfter(
            deadline : .now( ) + 1.0
        )
        {
            showNewQuestion( )
            _isWaitingForDelay = false
        }
    }
    
    // loads a fresh question for popup after incorrect answer
    private func showNewQuestion( )
    {
        guard let _question = getRandomFlashcard( )
        else
        {
            _showQuestionPopup = false
            checkForGameOver( )
            return
        }
        _currentQuestion = _question
        _userAnswer = ""
        _isAnswerCorrect = nil
        _isAnswerAlmost = false
        _isAnimatingIn = false
        withAnimation( .easeOut( duration : 0.3 ) )
        {
            _isAnimatingIn = true
        }
    }
    
    // Handle user accepting "Almost" answer
    private func acceptAlmostAnswer() {
        guard _almostModalProcessed == false else { return }
        guard let _question = _currentQuestion else { return }
        
        _isAnswerCorrect = true
        _isAnswerAlmost = true
        _almostModalProcessed = true
        _showAlmostModal = false
        _answeredQuestions.append((question: _question, isCorrect: true))
        
        Sound.correctAnswerBlocks()
        proceedWithCorrectAnswer()
    }
    
    // Handle user rejecting "Almost" answer
    private func rejectAlmostAnswer() {
        guard _almostModalProcessed == false else { return }
        guard let _question = _currentQuestion else { return }
        
        _isAnswerCorrect = false
        _isAnswerAlmost = false
        _almostModalProcessed = true
        _showAlmostModal = false
        _answeredQuestions.append((question: _question, isCorrect: false))
        
        proceedWithIncorrectAnswer()
    }

    // ensures card is present in DB and returns its id
    private func ensureFlashcardId( for question : Flashcard ) -> Int64?
    {
        guard let _db = self._database
        else { return nil }
        guard let _setId = self._sessionSetId
        else { return nil }
        var _stmt : OpaquePointer?
        let _term = question.plainTerm
        let _def = question.plainDefinition
        guard !_term.isEmpty, !_def.isEmpty
        else { return nil }
        var _flashcardId : Int64 = 0
        let _sqlFind = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
        if sqlite3_prepare_v2( _db, _sqlFind, -1, &_stmt, nil ) == SQLITE_OK
        {
            sqlite3_bind_int64( _stmt, 1, Int64( _setId ) )
            sqlite3_bind_text( _stmt, 2, (_term as NSString).utf8String, -1, sqlLiteTransient )
            sqlite3_bind_text( _stmt, 3, (_def as NSString).utf8String, -1, sqlLiteTransient )
            if sqlite3_step( _stmt ) == SQLITE_ROW
            {
                _flashcardId = sqlite3_column_int64( _stmt, 0 )
            }
            sqlite3_finalize( _stmt )
        }
        if _flashcardId == 0
        {
            let _nextId = DatabaseManager.nextAvailableId(
                db : _db,
                table : "flashcards"
            ) ?? 1
            let _insertSql = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
            if sqlite3_prepare_v2( _db, _insertSql, -1, &_stmt, nil ) == SQLITE_OK
            {
                sqlite3_bind_int64( _stmt, 1, sqlite3_int64( _nextId ) )
                sqlite3_bind_int64( _stmt, 2, Int64( _setId ) )
                sqlite3_bind_text( _stmt, 3, (_term as NSString).utf8String, -1, sqlLiteTransient )
                sqlite3_bind_text( _stmt, 4, (_def as NSString).utf8String, -1, sqlLiteTransient )
                if sqlite3_step( _stmt ) == SQLITE_DONE
                {
                    _flashcardId = sqlite3_int64( _nextId )
                }
                sqlite3_finalize( _stmt )
            }
        }
        return _flashcardId == 0 ? nil : _flashcardId
    }

    // commits flashcard progress to DB
    private func commitAnsweredQuestions( )
    {
        guard let _userId = _sessionUserId else { return }
        for ( _question, _isCorrect ) in _answeredQuestions
        {
            let _score : Score = _isCorrect ? .good : .blackout
            let _evaluation = Evaluation( score : _score )
            if let _flashcardId = ensureFlashcardId( for : _question )
            {
                _scheduler.updateProgress(
                    for : Int( _flashcardId ),
                    userId : _userId,
                    evaluation : _evaluation
                )
            }
        }
        _answeredQuestions.removeAll( )
    }

    // detects if there is any way to place a block
    private func canPlaceAnyBlock( ) -> Bool
    {
        for _block in _availableBlocks
        {
            if let _block = _block
            {
                for _row in 0..<10
                {
                    for _col in 0..<10
                    {
                        for _cell in _block.cells
                        {
                            let _canPlace = canPlaceBlockAtPosition(
                                block : _block,
                                targetRow : _row,
                                targetCol : _col,
                                anchorRow : _cell.row,
                                anchorCol : _cell.col
                            )
                            if _canPlace
                            {
                                return true
                            }
                        }
                    }
                }
            }
        }
        return false
    }

    // checks if block fits on the grid at given anchor
    private func canPlaceBlockAtPosition(
        block : BlockShape,
        targetRow : Int,
        targetCol : Int,
        anchorRow : Int,
        anchorCol : Int
    ) -> Bool
    {
        for _cell in block.cells
        {
            let _finalRow = targetRow + (_cell.row - anchorRow)
            let _finalCol = targetCol + (_cell.col - anchorCol)
            if _finalRow >= 10 || _finalCol >= 10 || _finalRow < 0 || _finalCol < 0
            {
                return false
            }
            if _grid[ _finalRow ][ _finalCol ] != nil
            {
                return false
            }
        }
        return true
    }

    // checks for game end, displays result if needed
    private func checkForGameOver( )
    {
        if !canPlaceAnyBlock( ) && !_showQuestionPopup
        {
            _gameOver = true
            finishGame( )
        }
    }

    // initialises database access and session
    private func setupDatabaseAndSession( )
    {
        let _setName = set.name
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists( )
        }
        catch
        {
            return
        }
        var _db : OpaquePointer?
        guard sqlite3_open( DatabaseManager.databaseURL.path, &_db ) == SQLITE_OK
        else { return }
        self._database = _db
        if let _username = UserSession.currentUsername
        {
            _sessionUserId = SetPersistence.dbUserId(
                for : _username,
                db : _db
            )
        }
        var _stmt : OpaquePointer?
        let _sql = "SELECT id FROM flashcard_sets WHERE name=? LIMIT 1;"
        if sqlite3_prepare_v2( _database, _sql, -1, &_stmt, nil ) == SQLITE_OK
        {
            sqlite3_bind_text( _stmt, 1, ( _setName as NSString ).utf8String, -1, sqlLiteTransient )
            if sqlite3_step( _stmt ) == SQLITE_ROW
            {
                _sessionSetId = Int( sqlite3_column_int64( _stmt, 0 ) )
            }
            sqlite3_finalize( _stmt )
        }
        if let _userId = _sessionUserId, let _setId = _sessionSetId
        {
            GameSessionTracker.shared.startSession(
                userId : _userId,
                setId : _setId,
                mode : .blocks
            )
            _sessionStarted = true
            _gameStartTime = Date( )
        }
    }

    // wraps up session, saves results and shows summary
    private func finishGame( )
    {
        commitAnsweredQuestions( )
        if _sessionStarted, !_sessionEnded, let _userId = _sessionUserId, let _setId = _sessionSetId
        {
            GameSessionTracker.shared.endSession(
                userId : _userId,
                setId : _setId,
                mode : .blocks
            )
            _sessionEnded = true
        }
        loadAndPresentSummary( )
        _showResults = true
    }

    // queries DB for user statistics and populates summary
    private func loadAndPresentSummary( )
    {
        guard let _userId = _sessionUserId, let _setId = _sessionSetId
        else
        {
            showBasicSummary( )
            return
        }
        do
        {
            _ = try DatabaseManager.ensureDatabaseExists( )
        }
        catch
        {
            showBasicSummary( )
            return
        }
        var _db : OpaquePointer?
        guard sqlite3_open( DatabaseManager.databaseURL.path, &_db ) == SQLITE_OK
        else
        {
            showBasicSummary( )
            return
        }
        defer
        {
            if let _db
            {
                sqlite3_close( _db )
            }
        }
        _ = sqlite3_exec( _db, "PRAGMA foreign_keys = ON;", nil, nil, nil )
        var _sessionsCountBlocks : Int = 0
        var _avgTimeTakenBlocks : Double = 0.0
        var _stmt : OpaquePointer?
        let _sql = "SELECT sessions_count_blocks, avg_time_taken_blocks FROM set_progress WHERE user_id=? AND set_id=? LIMIT 1;"
        if sqlite3_prepare_v2( _db, _sql, -1, &_stmt, nil ) == SQLITE_OK
        {
            sqlite3_bind_int64( _stmt, 1, sqlite3_int64( _userId ) )
            sqlite3_bind_int64( _stmt, 2, sqlite3_int64( _setId ) )
            if sqlite3_step( _stmt ) == SQLITE_ROW
            {
                _sessionsCountBlocks = Int( sqlite3_column_int64( _stmt, 0 ) )
                _avgTimeTakenBlocks = sqlite3_column_double( _stmt, 1 )
            }
            sqlite3_finalize( _stmt )
        }
        DispatchQueue.main.async
        {
            self._summaryData = BlocksSummary(
                totalBlocksPlaced : self._blocksPlaced,
                totalLinesCleared : self._linesCleared,
                finalScore : self._gameState.getScore( ),
                sessionsCountBlocks : _sessionsCountBlocks,
                avgTimeTakenBlocks : _avgTimeTakenBlocks
            )
        }
    }

    // fallback summary for when DB unavailable
    private func showBasicSummary( )
    {
        DispatchQueue.main.async
        {
            self._summaryData = BlocksSummary(
                totalBlocksPlaced : self._blocksPlaced,
                totalLinesCleared : self._linesCleared,
                finalScore : self._gameState.getScore( ),
                sessionsCountBlocks : 0,
                avgTimeTakenBlocks : 0.0
            )
        }
    }
    
    private func formatSessionDuration() -> String
    {
        let duration = Date().timeIntervalSince(_gameStartTime)
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
    
    private func endSession( )
    {
        guard _sessionStarted, !_sessionEnded else { return }
        guard let _userId = _sessionUserId, let _setId = _sessionSetId else { return }
        
        DispatchQueue.global( qos : .userInitiated ).async
        {
            // Commit all answered questions
            for ( _question, _isCorrect ) in _answeredQuestions
            {
                let _score : Score = _isCorrect ? .good : .blackout
                guard let _db = self._database else { continue }
                
                // Find or create flashcard
                var _stmt : OpaquePointer?
                var _flashcardId : Int64 = 0
                
                let _plainTerm = _question.plainTerm
                let _plainDef = _question.plainDefinition
                
                let _findSQL = "SELECT id FROM flashcards WHERE set_id=? AND term=? AND definition=? LIMIT 1;"
                if sqlite3_prepare_v2( _db, _findSQL, -1, &_stmt, nil ) == SQLITE_OK
                {
                    sqlite3_bind_int64( _stmt, 1, sqlite3_int64( _setId ) )
                    sqlite3_bind_text( _stmt, 2, ( _plainTerm as NSString ).utf8String, -1, sqlLiteTransient )
                    sqlite3_bind_text( _stmt, 3, ( _plainDef as NSString ).utf8String, -1, sqlLiteTransient )
                    if sqlite3_step( _stmt ) == SQLITE_ROW
                    {
                        _flashcardId = sqlite3_column_int64( _stmt, 0 )
                    }
                    sqlite3_finalize( _stmt )
                }
                
                if _flashcardId == 0
                {
                    let _nextFlashId = DatabaseManager.nextAvailableId( db : _db, table : "flashcards" ) ?? 1
                    let _insFlash = "INSERT INTO flashcards (id, set_id, term, definition) VALUES (?,?,?,?);"
                    if sqlite3_prepare_v2( _db, _insFlash, -1, &_stmt, nil ) == SQLITE_OK
                    {
                        sqlite3_bind_int64( _stmt, 1, _nextFlashId )
                        sqlite3_bind_int64( _stmt, 2, sqlite3_int64( _setId ) )
                        sqlite3_bind_text( _stmt, 3, ( _plainTerm as NSString ).utf8String, -1, sqlLiteTransient )
                        sqlite3_bind_text( _stmt, 4, ( _plainDef as NSString ).utf8String, -1, sqlLiteTransient )
                        if sqlite3_step( _stmt ) == SQLITE_DONE { _flashcardId = _nextFlashId }
                        sqlite3_finalize( _stmt )
                    }
                }
                
                if _flashcardId != 0
                {
                    _scheduler.updateProgress(
                        for : Int( _flashcardId ),
                        userId : _userId,
                        evaluation : Evaluation( score : _score )
                    )
                }
            }
            
            GameSessionTracker.shared.endSession(
                userId : _userId,
                setId : _setId,
                mode : .blocks
            )
            
            DispatchQueue.main.async
            {
                self._sessionEnded = true
            }
        }
        
        loadAndPresentSummary( )
    }

    // builds main game UI
    var body : some View
    {
        ZStack
        {
            backgroundColor.ignoresSafeArea()
            VStack( spacing : 18 )
            {
                HStack( spacing : 12 )
                {
                    Button(
                        action :
                        {
                            if let onBack
                            { onBack( ) }
                            else
                            { _dismiss( ) }
                        }
                    )
                    {
                        Image( systemName : "xmark" )
                            .font( .system( size : 16, weight : .semibold ) )
                            .foregroundStyle( .white )
                            .frame( width : 34, height : 34 )
                    }
                    .buttonStyle( .plain )
                    Text( set.name )
                        .font( .system( size : 24, weight : .semibold ) )
                        .foregroundStyle( .white )
                    Spacer( )
                    Text( "Score: \( _gameState.getScore( ) )" )
                        .font( .system( size : 18, weight : .semibold ) )
                        .foregroundStyle( .white.opacity( 0.85 ) )
                        .padding( .vertical, 6 )
                        .padding( .horizontal, 10 )
                        .background(
                            RoundedRectangle(
                                cornerRadius : 10,
                                style : .continuous
                            )
                                .fill( Color.clear )
                                .glassEffect( .regular, in : .rect( cornerRadius : 10 ) )
                        )
                    Button( "End Session" )
                    {
                        if _sessionStarted && !_sessionEnded
                        {
                            endSession( )
                        }
                        _showResults = true
                    }
                    .buttonStyle( .plain )
                    .padding( .horizontal, 12 )
                    .padding( .vertical, 6 )
                    .background(
                        RoundedRectangle( cornerRadius : 8, style : .continuous )
                            .fill( AppColors.errorColor.opacity( 0.2 ) )
                    )
                    .overlay(
                        RoundedRectangle( cornerRadius : 8, style : .continuous )
                            .stroke( AppColors.errorColor, lineWidth : 1 )
                    )
                }
                Spacer( minLength : 8 )
                BoardView(
                    grid: $_grid,
                    availableBlocks: $_availableBlocks,
                    boardColor: boardColor,
                    cellEmptyColor: cellEmptyColor,
                    cellFilledColor: cellFilledColor,
                    onPlacementFailed: { _shakeBlockHolder = true },
                    clearingCells: $_clearingCells,
                    onBlockPlaced: {
                        _blocksPlaced += 1
                        checkIfAllBlocksUsed()
                        checkForGameOver()
                    },
                    onLinesCleared: { count in
                        _linesCleared += count
                    }
                )
                    .frame( width : 520, height : 520 )
                    .padding( .horizontal, 0 )
                BlockHolder(
                    cellCornerRadius: 6,
                    availableBlocks: $_availableBlocks,
                    shake: $_shakeBlockHolder
                )
                    .padding( .top, 8 )
                    .frame( width : 520 )
                Spacer( minLength : 8 )
            }
            .padding( 20 )
        }
        .navigationTitle( "Blocks" )
        .onAppear
        {
            setupDatabaseAndSession( )
            let _allEmpty = _availableBlocks.allSatisfy { $0 == nil }
            if _allEmpty
            {
                let _initialBlocks = generateRandomBlocksWithUniqueColors( count : 3 )
                for ( idx, block ) in _initialBlocks.enumerated( )
                {
                    _availableBlocks[ idx ] = block
                }
            }
        }
        .sheet( isPresented : $_showResults )
        {
            resultsSheetView
        }
        .onDisappear
        {
            if _sessionStarted, !_sessionEnded, let _userId = _sessionUserId, let _setId = _sessionSetId
            {
                GameSessionTracker.shared.endSession(
                    userId : _userId,
                    setId : _setId,
                    mode : .blocks
                )
                _sessionEnded = true
            }
            if let _db = _database {
                sqlite3_close(_db)
                self._database = nil
            }
        }
        .overlay(
            Group
            {
                if _showAlmostModal
                {
                    almostModalView
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                
                if _showQuestionPopup
                {
                    questionPopupView
                        .scaleEffect(
                            _isAnimatingOut
                                ? 0.8
                                : (
                                    _isAnimatingIn
                                        ? 1.0
                                        : 0.8
                                )
                        )
                        .opacity(
                            _isAnimatingOut
                                ? 0.0
                                : (
                                    _isAnimatingIn
                                        ? 1.0
                                        : 0.0
                                )
                        )
                        .animation( .easeInOut( duration : 0.3 ), value : _isAnimatingOut )
                        .animation( .easeOut( duration : 0.3 ), value : _isAnimatingIn )
                }
            }
        )
    }

    // renders game results/summary popup
    @ViewBuilder
    private var resultsSheetView : some View
    {
        let _totalBlocksPlaced = _summaryData?.totalBlocksPlaced ?? _blocksPlaced
        let _totalLinesCleared = _summaryData?.totalLinesCleared ?? _linesCleared
        let _finalScore = _summaryData?.finalScore ?? _gameState.getScore( )
        VStack( spacing : 12 )
        {
            Text( "Game Over" )
                .font( .title2.weight( .semibold ) )
                .foregroundStyle( AppColors.primaryText )
            HStack
            {
                Text( "Final Score" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(_finalScore)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Blocks Placed" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(_totalBlocksPlaced)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Lines Cleared" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(_totalLinesCleared)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Blocks Remaining" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( "\(_availableBlocks.compactMap { $0 }.count)" )
                    .foregroundStyle( AppColors.primaryText )
            }
            HStack
            {
                Text( "Session Duration" )
                    .foregroundStyle( AppColors.secondaryText )
                Spacer( )
                Text( formatSessionDuration() )
                    .foregroundStyle( AppColors.primaryText )
            }
            Button( "Done" )
            {
                _showResults = false
                if let onBack
                { onBack( ) }
                else
                { _dismiss( ) }
            }
            .buttonStyle( .plain )
            .padding( .top, 8 )
        }
        .padding( 20 )
        .background(
            RoundedRectangle( cornerRadius : 20, style : .continuous )
                .fill( Color.clear )
                .glassEffect( .regular, in : .rect( cornerRadius : 20 ) )
        )
        .overlay(
            RoundedRectangle( cornerRadius : 20, style : .continuous )
                .stroke( AppColors.borderColor, lineWidth : 1 )
        )
    }

    // renders question popup quiz for extra block generation
    @ViewBuilder
    private var questionPopupView : some View
    {
        ZStack
        {
            VStack( spacing : 0 )
            {
                if let _question = _currentQuestion
                {
                    VStack( spacing : 16 )
                    {
                        VStack( spacing : 8 )
                        {
                            Image( systemName : "brain.head.profile" )
                                .font( .system( size : 32, weight : .medium ) )
                                .foregroundStyle( AppColors.tertiaryText )
                            Text( "Quick Quiz" )
                                .font( .title2.weight( .semibold ) )
                                .foregroundStyle( AppColors.primaryText )
                        }
                        VStack( spacing : 12 )
                        {
                            Text( "What is the definition of:" )
                                .font( .subheadline.weight( .medium ) )
                                .foregroundStyle( AppColors.tertiaryText )
                            Text( _question.formattedTerm )
                                .multilineTextAlignment( .center )
                                .lineLimit( 4 )
                                .minimumScaleFactor( 0.7 )
                                .padding( .horizontal, 16 )
                                .fixedSize( horizontal : false, vertical : true )
                        }
                    }
                    .padding( .top, 24 )
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 16 )
                    VStack( spacing : 20 )
                    {
                        VStack( spacing : 8 )
                        {
                            TextField(
                                "Type your answer here...",
                                text: $_userAnswer
                            )
                                .textFieldStyle( .plain )
                                .font( .body )
                                .foregroundStyle( .white )
                                .padding( .horizontal, 16 )
                                .padding( .vertical, 14 )
                                .background(
                                    RoundedRectangle(
                                        cornerRadius : 14,
                                        style : .continuous
                                    )
                                        .fill( answerFieldBackgroundColor )
                                        .overlay(
                                            RoundedRectangle(
                                                cornerRadius : 14,
                                                style : .continuous
                                            )
                                                .stroke( answerFieldBorderColor, lineWidth : 1.5 )
                                        )
                                )
                                .disabled(
                                    _isAnswerCorrect != nil
                                    || _isWaitingForDelay
                                )
                                .onSubmit
                                {
                                    if _isAnswerCorrect == nil
                                        && !_isWaitingForDelay
                                    {
                                        checkAnswer( )
                                    }
                                }
                                .animation(
                                    .easeInOut( duration : 0.2 ),
                                    value : _isAnswerCorrect
                                )
                            if let _isCorrect = _isAnswerCorrect
                            {
                                HStack( spacing : 6 )
                                {
                                    Image(
                                        systemName : _isCorrect
                                            ? "checkmark.circle.fill"
                                            : "xmark.circle.fill"
                                    )
                                        .font( .caption.weight( .semibold ) )
                                        .foregroundStyle(
                                            _isCorrect && _isAnswerAlmost
                                                ? Color.orange
                                                : _isCorrect
                                                    ? AppColors.successColor
                                                    : AppColors.errorColor
                                        )
                                    Text(
                                        _isCorrect && _isAnswerAlmost
                                            ? "Close enough"
                                            : _isCorrect
                                                ? "Correct!"
                                                : "Not quite right"
                                    )
                                        .font( .caption.weight( .medium ) )
                                        .foregroundStyle(
                                            _isCorrect && _isAnswerAlmost
                                                ? Color.orange
                                                : _isCorrect
                                                    ? AppColors.successColor
                                                    : AppColors.errorColor
                                        )
                                }
                                .transition(
                                    .opacity.combined(
                                        with :
                                            .scale( scale : 0.9 )
                                    )
                                )
                            }
                        }
                        VStack( spacing : 12 )
                        {
                            Button(
                                action :
                                {
                                    if _isAnswerCorrect == nil
                                        && !_isWaitingForDelay
                                    {
                                        checkAnswer( )
                                    }
                                }
                            )
                            {
                                HStack( spacing : 8 )
                                {
                                    Image( systemName : submitButtonIcon )
                                        .font( .system( size : 16, weight : .semibold ) )
                                    Text( submitButtonText )
                                        .font( .body.weight( .semibold ) )
                                }
                                .foregroundStyle( AppColors.primaryText )
                                .frame( maxWidth : .infinity )
                                .padding( .vertical, 14 )
                                .background(
                                    RoundedRectangle(
                                        cornerRadius : 14,
                                        style : .continuous
                                    )
                                        .fill( submitButtonBackgroundColor )
                                )
                            }
                            .buttonStyle( .plain )
                            .disabled(
                                _isAnswerCorrect != nil
                                || _isWaitingForDelay
                            )
                            .opacity(
                                _isAnswerCorrect == nil
                                    || _isWaitingForDelay
                                    ? 1.0 : 0.6
                            )
                            .animation(
                                .easeInOut( duration : 0.2 ),
                                value : _isAnswerCorrect
                            )
                        }
                    }
                    .padding( .horizontal, 24 )
                    .padding( .bottom, 24 )
                }
            }
            .background(
                RoundedRectangle(
                    cornerRadius : 24,
                    style : .continuous
                )
                    .fill( Color.clear )
                    .glassEffect( .regular, in : .rect( cornerRadius : 24 ) )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius : 24,
                    style : .continuous
                )
                    .stroke( AppColors.strongBorderColor, lineWidth : 1 )
            )
            .frame( maxWidth : 420 )
            .shadow(
                color : AppColors.shadowColor,
                radius : 20,
                x : 0,
                y : 10
            )
        }
        .animation(
            .spring(
                response : 0.4,
                dampingFraction : 0.8
            ),
            value : _showQuestionPopup
        )
    }

    // returns popup background colour based on answer
    private var answerFieldBackgroundColor : Color
    {
        if let _isCorrect = _isAnswerCorrect
        {
            if _isCorrect && _isAnswerAlmost
            {
                return Color.orange.opacity(0.15)
            }
            return _isCorrect
                ? AppColors.successBackground
                : AppColors.errorBackground
        }
        return AppColors.inputBackground
    }

    // returns popup border colour based on answer
    private var answerFieldBorderColor : Color
    {
        if let _isCorrect = _isAnswerCorrect
        {
            if _isCorrect && _isAnswerAlmost
            {
                return Color.orange
            }
            return _isCorrect
                ? AppColors.successColor
                : AppColors.errorColor
        }
        return AppColors.subtleText
    }

    // returns button background colour according to answer correctness
    private var submitButtonBackgroundColor : Color
    {
        if let _isCorrect = _isAnswerCorrect
        {
            if _isCorrect && _isAnswerAlmost
            {
                return Color.orange.opacity(0.8)
            }
            return _isCorrect
                ? AppColors.successBorder
                : AppColors.errorBorder
        }
        return AppColors.buttonBackground
    }

    // decides popup button label
    private var submitButtonText : String
    {
        if _isWaitingForDelay
        {
            if _isAnswerCorrect == true
            {
                if _isAnswerAlmost
                {
                    return "Close enough! Getting new blocks..."
                }
                return "Correct! Getting new blocks..."
            }
            else
            {
                return "Submit Answer"
            }
        }
        else if let _isCorrect = _isAnswerCorrect
        {
            if _isCorrect && _isAnswerAlmost
            {
                return "Close enough!"
            }
            return _isCorrect ? "Correct!" : "Submit Answer"
        }
        return "Submit Answer"
    }

    // decides popup button icon
    private var submitButtonIcon : String
    {
        if _isWaitingForDelay
        {
            if _isAnswerCorrect == true
            {
                return "checkmark.circle.fill"
            }
            else
            {
                return "paperplane.fill"
            }
        }
        else if let _isCorrect = _isAnswerCorrect
        {
            return _isCorrect ? "checkmark.circle.fill" : "paperplane.fill"
        }
        return "paperplane.fill"
    }
    
    // MARK: - Almost Modal View
    
    /// Blocking modal for "Almost" decision (user must Accept or Reject)
    @ViewBuilder private var almostModalView: some View
    {
        ZStack
        {
            // Dimmed background
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { /* Prevent dismissal by tapping outside */ }
            
            VStack(spacing: 0)
            {
                VStack(spacing: 16)
                {
                    // Icon and title
                    VStack(spacing: 8)
                    {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(Color.orange)
                        Text("Almost Correct")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                    }
                    
                    // Explanation
                    VStack(spacing: 12)
                    {
                        Text("Your answer is close to the expected answer.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.tertiaryText)
                            .multilineTextAlignment(.center)
                        
                        // Show user answer
                        VStack(spacing: 8)
                        {
                            Text("Your answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.tertiaryText)
                            Text(_userAnswer)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppColors.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.orange.opacity(0.15))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                                )
                        }
                        
                        // Show expected answer
                        VStack(spacing: 8)
                        {
                            Text("Expected answer:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.tertiaryText)
                            if let _question = _currentQuestion
                            {
                                Text(_question.plainDefinition)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppColors.primaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(AppColors.successBackground)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(AppColors.successColor.opacity(0.3), lineWidth: 1)
                                    )
                            }
                        }
                        
                        // Show similarity score
                        if let result = _matchResult
                        {
                            VStack(spacing: 8) {
                                // User-friendly similarity display
                                let similarityPercent = Int(result.score * 100)
                                let thresholdCrossed = result.score >= 0.72 ? "Correct" : result.score >= 0.62 ? "Almost" : "Incorrect"
                                Text("Similarity: \(similarityPercent)% (\(thresholdCrossed))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColors.tertiaryText)
                            }
                        }
                    }
                }
                .padding(.top, 24)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                
                // Action buttons
                VStack(spacing: 12)
                {
                    // Accept button
                    Button(action: { acceptAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Accept as Correct")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.successColor)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    // Reject button
                    Button(action: { rejectAlmostAnswer() })
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("This is Wrong")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(AppColors.errorColor)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppColors.strongBorderColor, lineWidth: 1)
            )
            .frame(maxWidth: 440)
            .shadow(color: AppColors.shadowColor, radius: 20, x: 0, y: 10)
        }
    }

}
