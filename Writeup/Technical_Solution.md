# 5. Technical Solution

The Memorix application is implemented in Swift for macOS, using SQLite3 for persistent data storage and MLX (Machine Learning eXchange) for AI-assisted answer verification. This section provides detailed evidence of the technical implementation, focusing on the algorithms, data structures, and programming techniques that demonstrate sophisticated technical complexity. The solution implements advanced algorithms, sophisticated data structures, a well-designed database model, effective abstraction and modularity, and comprehensive robustness measures.

## 5.1 Technical Complexity and Skills

Below is a table of technical complexity and skills from an object-oriented programming perspective demonstrated within Memorix.

**TABLE FORMAT:**
**Column 1: Name | Column 2: Evidence of use**

• **Object-Oriented Programming** | The entire solution is implemented in Swift, an object-oriented language, and follows this paradigm throughout. Almost all functionality is organised into classes, structs, and protocols, with core business logic encapsulated in classes such as `SM2Scheduler` (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`), `TTTAIEngine` (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`), and `SearchIndex` (`Memorix/Search/SearchIndex.swift`). This object-oriented approach enables code reuse, maintainability, and clear separation of concerns.

• **Encapsulation** | Almost all classes in the solution are fully encapsulated, meaning internal data and implementation details are kept private and accessed only through public methods or properties. This design choice prevents variables from being unexpectedly modified and ensures data integrity. For example, `TTTAIEngine._transpositionCache` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift` cannot be directly accessed from outside the class. Similarly, helper methods such as `computeDueScore()` and `parseISO(_:)` in `Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift` hide implementation details while exposing only the necessary public interface.

• **Access Specifiers** | The solution makes extensive use of Swift's access control modifiers such as `private` and `public` to control how classes, methods, and properties can be accessed. For example, in the `QuizViewModel` class in `Memorix/Game Modes/Quiz/Logic/QuizState.swift`, private helper methods such as `setupDatabaseAndSession()` and `finishQuizSessionSetup(userId:setId:)` restrict internal setup logic so it cannot be called from unrelated parts of the program. Public interfaces expose only the functionality that external code needs, creating a clear contract between different parts of the system.

• **Abstraction** | Protocols are used extensively to create abstractions without requiring inheritance. This approach allows different implementations to be used interchangeably while maintaining a consistent interface. The `SpacedRepetitionAlgorithm` protocol in `Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift` defines the interface for spaced repetition implementations, enabling the system to support different algorithms in the future. Similarly, the `EvaluateMove` protocol in `Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift` enables different evaluation strategies to be used in the Blocks game hint system without modifying the core hint logic.

• **Polymorphism** | Protocol-based polymorphism allows different implementations to be used interchangeably at runtime. The `SM2` class conforms to the `SpacedRepetitionAlgorithm` protocol, meaning it can be used anywhere the protocol is expected. In the Blocks hint system, multiple `EvaluateMove` implementations (`LineClearingEvaluator`, `SpaceEfficiencyEvaluator`, `FutureMovesEvaluator`) can all be used polymorphically because they conform to the same protocol. This design enables the hint system to combine different evaluation strategies without knowing their specific implementations.

• **Classes** | Core business logic is implemented in classes, which provide reference semantics and enable shared state. Key classes include `SM2Scheduler` (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`) for managing spaced repetition scheduling, `ManualEvaluator` (`Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`) for semantic similarity evaluation, `TTTAIEngine` (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`) for game AI logic, and `MediaCache` (`Memorix/Utils/MediaCache.swift`) for media caching. These classes encapsulate complex algorithms and maintain state across method calls.

• **Structs** | Value types implemented as structs are used for data models and stateless utilities where value semantics are appropriate. The `PasswordHash` struct (`Memorix/Utils/PasswordHash.swift`) provides static methods for password hashing without maintaining any state. The `AdaptiveCardSelector` struct (`Memorix/Game Modes/AdaptiveCardSelector.swift`) performs card selection calculations without storing instance data. The `ItemLockManager` struct (`Memorix/Utils/ItemLockManager.swift`) provides utility functions for item locking. Using structs for these purposes ensures that data is copied rather than shared, preventing unexpected mutations.

• **Composition** | Composition is demonstrated through strong ownership relationships where contained data is managed through the lifecycle of a container object. `TTTAIEngine` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift` stores a `_transpositionCache` dictionary containing cached `TranspositionEntry` values, and this cache is created, updated, and cleared through the engine itself. This composition approach provides greater flexibility than inheritance and avoids deep class hierarchies.


• **Static Methods** | Utility functions that don't require instance state are implemented as static methods, allowing them to be called without creating an object. The `PasswordHash` struct provides static methods `hash(password:)` and `verify(password:stored:)` (`Memorix/Utils/PasswordHash.swift`) for password operations. The `MarkupParser` class uses the static method `parseSavedMarkup(_:)` (`Memorix/Utils/MarkupParser.swift`) to parse markup text. Using static methods for utilities makes it clear that no instance state is required and prevents unnecessary object creation.


• **Instantiation** | Objects are created through initialiser methods (`init`) that set up the initial state of instances. Every class and struct in the solution defines one or more initialisers to ensure objects are properly configured when created. For example, the `SM2` class in `Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift` defines `public init()`, and the `BlockCell` struct in `Memorix/Game Modes/Blocks/Logic/BlockShapes.swift` uses `init(_:_:)` to set row and column values. Initialisers ensure that objects are always in a valid state when created, preventing errors from uninitialised properties.

• **Inheritance** | Class inheritance is used to create specialised classes that extend base classes, inheriting their properties and methods while adding or modifying functionality. The `BaseEvaluator` class in `Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift` serves as a base class for evaluation strategies, and specialised evaluators such as `LineClearingEvaluator`, `SpaceEfficiencyEvaluator`, and `FutureMovesEvaluator` inherit from it. Similarly, the `BaseBlockShape` class in `Memorix/Game Modes/Blocks/Logic/BlockShapes.swift` is inherited by specific block shape classes like `SingleBlock`, `TwoBlockShape`, and `ThreeBlockShape`. Inheritance enables code reuse by allowing child classes to inherit common functionality from parent classes while specialising behaviour for specific use cases.


• **Aggregation** | Aggregation is demonstrated through relationships where objects are stored in collections but can exist independently of their container. The `HintEngine` class in `Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift` stores an array of `EvaluateMove` instances in its `evaluators` property. These evaluator objects can exist independently and are created separately before being added to the array. Aggregation allows objects to be shared and reused across different contexts, providing flexibility in how objects are organised and managed.

• **Private Methods** | Private methods are used to encapsulate implementation details and helper functions that should not be part of the public interface. `TTTAIEngine` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift` uses private methods such as `minimaxScore()`, `selectMoveWithTemperature()`, and `staticEvaluation()` to hide the complexity of the AI algorithm from external code. `SM2Scheduler` in `Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift` similarly uses helper methods such as `computeDueScore()` and `parseISO(_:)` to encapsulate internal logic. Private methods improve code organisation by separating public interfaces from internal implementation details, making the codebase easier to understand and maintain.

• **Overriding** | Method and property overriding is used extensively in inheritance hierarchies to provide specialised implementations in child classes. The `LineClearingEvaluator` class in `Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift` overrides both the `name` property and the `evaluate()` method from its parent `BaseEvaluator` class. Similarly, the `SingleBlock` class in `Memorix/Game Modes/Blocks/Logic/BlockShapes.swift` overrides the `cells` property from `BaseBlockShape` to provide its specific cell configuration. Overriding allows child classes to customise inherited behaviour while maintaining the same interface, enabling polymorphism and code reuse.

• **Random Number Generation** | Random number generation is used throughout the solution for various purposes, including game mechanics, cryptographic operations, and probabilistic algorithms. `generateRandomBlocks()` in `Memorix/Game Modes/Blocks/Logic/BlocksRandomGeneration.swift` uses `shuffled()` and `randomElement()` to generate random block shapes for gameplay. `selectMoveWithTemperature()` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift` uses `Double.random(in: 0.0..<1.0)` for temperature-based probabilistic move selection. `PasswordHash.hash(password:)` in `Memorix/Utils/PasswordHash.swift` uses `SecRandomCopyBytes()` to generate cryptographically secure random salt values for password hashing. Random number generation enables non-deterministic behaviour, game variety, and security features.

• **Exception Handling** | Exception handling using Swift's `throws`, `try`, and `catch` keywords is used extensively to manage errors and ensure robust operation. `FlashcardLLMGenerator.generateFlashcards(from:)` and `load()` in `Memorix/Utils/FlashcardGenerator/FlashcardLLMGenerator.swift` both use `throws` to propagate errors that may occur during AI model loading or flashcard generation. `MemorixApp` in `Memorix/MemorixApp.swift` uses a `do-catch` block during database initialisation. Exception handling ensures that errors are properly managed and reported, preventing crashes and allowing the application to recover from unexpected conditions.

### 5.1.1 Complex User-Defined Algorithms

Below is a table of complex user-defined algorithms within Memorix which carry out non-trivial tasks.

**TABLE FORMAT:**
**Column 1: Name | Column 2: Evidence of use**

• **`nextEaseFactor()`** | This method implements the core mathematical formula for adjusting the ease factor in the SM-2 spaced repetition algorithm. When a user reviews a flashcard, the ease factor is recalculated based on their performance, with higher quality scores increasing the factor and lower scores decreasing it. The calculation uses a non-linear formula that models how well the user remembers the material, ensuring that well-remembered cards are reviewed less frequently. Implemented in `SM2.nextEaseFactor(lastReview:currentEvaluation:)` in `Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — SM-2 Spaced Repetition Algorithm**.


• **`nextInterval()`** | This method calculates the next review interval for a flashcard, distinguishing between the learning phase (first few reviews) and the reviewing phase (established cards). For cards in the learning phase, fixed intervals are used to ensure frequent initial review. Once a card has been successfully reviewed multiple times, the interval grows exponentially based on the ease factor. This two-phase approach ensures that new material is reviewed frequently while well-mastered material is reviewed less often, optimising study time. Implemented in `SM2.nextInterval(lastReview:currentEvaluation:easeFactor:)` in `Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — SM-2 Spaced Repetition Algorithm**.

• **`updateProgress()`** | This method handles the complex task of persisting SM-2 algorithm state to the database, including individual flashcard progress and aggregated set-level statistics. The method includes retry logic to handle transient database locking, attempting up to three times with delays between attempts. It also performs set-level aggregation, calculating total attempts, correct attempts, and average difficulty across all cards in a set. This ensures that both individual card progress and set-level statistics remain consistent even under concurrent access. Implemented in `SM2Scheduler.updateProgress(database:for:userId:evaluation:skipSetProgressUpdate:skipDifficultyUpdate:)` in `Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — SM-2 Spaced Repetition Algorithm**.


• **`getDepths()`** | This method implements a breadth-first search algorithm to calculate the depth of each node in the hierarchical folder structure. The algorithm initialises a queue with root nodes (folders with no parent) and processes nodes level-by-level, assigning each child node a depth one greater than its parent. This depth information is essential for ranking search results, as items closer to the root are typically more relevant. The BFS approach ensures that all nodes at a given depth are processed before moving to the next level, maintaining correct depth relationships even in complex hierarchies. Implemented in `SearchIndex.getDepths(userId:)` in `Memorix/Search/SearchIndex.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Search Algorithm with BFS Graph Traversal**.

• **`search()`** | This method implements a multi-factor heuristic search system that finds folders and flashcard sets based on user queries. The method tokenises the input query, performs case-insensitive matching against node names and keywords, and scores results using a combination of match type (exact, partial, keyword) and depth penalty. Results are then sorted by score, with higher-scoring items appearing first. This approach enables users to quickly find content even when they only remember partial names or keywords, while prioritising more relevant (shallower) matches. Implemented in `SearchIndex.search(query:)` in `Memorix/Search/SearchIndex.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Search Algorithm with BFS Graph Traversal**.


• **`minimaxScore()`** | This method implements the minimax algorithm with alpha-beta pruning for optimal TicTacToe play. The algorithm recursively explores the game tree, evaluating all possible move sequences to a specified depth. Alpha-beta pruning eliminates branches that cannot improve the best move found so far, significantly reducing the search space. The method also uses transposition caching to store previously evaluated board positions, avoiding redundant calculations. For non-terminal positions at the depth limit, a heuristic evaluation function assesses the board state. This combination of techniques enables the AI to play optimally while maintaining reasonable performance. Implemented in `TTTAIEngine.minimaxScore(board:depth:alpha:beta:maximising:player:)` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — TicTacToe AI with Minimax and Alpha-Beta Pruning**.


• **`selectMoveWithTemperature()`** | This method implements temperature-based softmax selection, which converts move scores into probabilities and samples from this distribution. Lower temperature values produce deterministic play (always choosing the best move), while higher temperatures introduce controlled randomness, enabling adaptive difficulty. The softmax function ensures that moves with similar scores have similar probabilities, while moves with very different scores have very different probabilities. This approach allows the AI to play at different difficulty levels while still making reasonable moves, providing a better user experience than purely random or purely optimal play. Implemented in `TTTAIEngine.selectMoveWithTemperature(moves:tau:)` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — TicTacToe AI with Minimax and Alpha-Beta Pruning**.

• **`predictedSuccessProbability()`** | This method implements the Rasch model's logistic probability function, which predicts the probability that a user with a given ability level will correctly answer a question with a given difficulty. The function uses an exponential formula that models the relationship between ability, difficulty, and success probability. The probability is adjusted to a range between 0.05 and 0.95 to prevent division by zero or infinite values in subsequent calculations. This mathematical model enables the Memory Ladder game mode to adapt difficulty based on the user's demonstrated ability, ensuring that questions are neither too easy nor too difficult. Implemented in `predictedSuccessProbability(theta:d:)` in `Memorix/Game Modes/Memory Ladder/Logic/MLBatchSelection.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Memory Ladder Rasch Model and Adaptive Difficulty**.

• **`updateUserTheta()`** | This method implements a gradient descent-like algorithm to estimate the user's ability parameter (theta) in the Rasch model. After each round of questions, the method calculates the difference between predicted and actual performance (signed errors) and adjusts theta accordingly. If the user performed better than predicted, theta increases; if worse, theta decreases. The learning rate controls how quickly theta adapts to new information. This iterative approach allows the system to continuously refine its estimate of the user's ability, enabling increasingly accurate difficulty adaptation over time. Implemented in `LadderSessionDao.updateUserTheta(database:userId:setId:cards:currentTheta:)` in `Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Memory Ladder Rasch Model and Adaptive Difficulty**.

• **`evaluateSingleLegacy()`** | This method implements a sophisticated multi-metric semantic similarity evaluation system that combines four different string similarity algorithms with weighted composition. The method calculates normalised edit distance (for typos), token Jaccard similarity (for word-level differences), trigram cosine similarity (for character-level patterns), and key phrase coverage (for conceptual completeness). These scores are combined using tuned weights, with adaptive adjustments for short answers. The method also includes safety checks for antonym swaps and negation traps, preventing false positives. This comprehensive approach enables accurate evaluation of user answers even when worded differently from stored answers. Implemented in `ManualEvaluator.evaluateSingleLegacy(...)` in `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Semantic Similarity Evaluation with Multi-Metric Scoring**.


• **`levenshteinDistance()`** | This method implements the Levenshtein edit distance algorithm using dynamic programming with a 2D matrix. The algorithm calculates the minimum number of single-character edits (insertions, deletions, substitutions) required to transform one string into another. The dynamic programming approach builds up the solution by solving smaller subproblems, storing results in a matrix to avoid redundant calculations. This enables efficient calculation of edit distance even for longer strings, providing a measure of how similar two strings are despite minor differences in spelling or wording. Implemented in `ManualEvaluator.levenshteinDistance(_firstText:_secondText:)` in `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Semantic Similarity Evaluation with Multi-Metric Scoring**.

• **`trigramCosineSimilarity()`** | This method implements character-level similarity calculation using trigrams (3-character sequences) and cosine similarity. The method builds frequency vectors for trigrams in both strings, then calculates the cosine of the angle between these vectors. This approach captures character-level patterns that might be missed by word-level or edit distance comparisons, making it particularly effective for detecting similarities in technical terms or when words are misspelled. The cosine similarity provides a normalised score between 0 and 1, making it comparable with other similarity metrics in the composite scoring system. Implemented in `ManualEvaluator.trigramCosineSimilarity(_firstText:_secondText:)` in `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Semantic Similarity Evaluation with Multi-Metric Scoring**.

• **`calculateScore()`** | This method implements adaptive card selection by calculating a composite score for each flashcard based on three competing factors: urgency (how overdue the card is), difficulty gap (how close the card's difficulty is to the target), and stability (how well-mastered the card is). Each factor is normalised to ensure comparability, then combined using weighted composition. Cards with higher urgency, closer difficulty match, and lower stability receive higher scores. This multi-objective optimisation ensures that the system balances reviewing overdue cards, matching target difficulty, and prioritising less stable cards, maximising learning efficiency. Implemented in `AdaptiveCardSelector.calculateScore(flashcard:flashcardId:flashcardSM2Progress:targetDifficulty:)` in `Memorix/Game Modes/AdaptiveCardSelector.swift`.
Code shown later in this write-up: see section `5.3`, **Type B — Adaptive Card Selection Algorithm**.

• **`evaluate()`** | This method implements move evaluation for the Blocks game hint system using the Strategy pattern. Different evaluator classes provide different evaluation strategies: `LineClearingEvaluator` prioritises moves that complete rows or columns, `SpaceEfficiencyEvaluator` assesses space usage, and `FutureMovesEvaluator` considers remaining placement options. Each evaluator simulates placing a block and calculates a score based on its specific criteria. The hint system can combine multiple evaluators with different weights, allowing it to provide hints that balance different strategic considerations. This design enables new evaluation strategies to be added without modifying existing code. Implemented in `LineClearingEvaluator.evaluate(move:board:)` in `Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — Blocks Hint System with Strategy Pattern**.

• **`persistGame()`** | This method implements ACID transaction management for persisting complete TicTacToe games, including session creation, game statistics, and all individual moves. The method begins a database transaction, performs multiple related operations, and only commits if all operations succeed. If any operation fails, a nested rollback function is called to ensure data consistency. This all-or-nothing approach prevents partial game data from being saved, which could leave the database in an inconsistent state. The transaction ensures that either the entire game is persisted correctly, or nothing is saved, maintaining data integrity even if the application crashes mid-operation. Implemented in `TTTSessionDAO.persistGame(userId:setId:gameStats:moves:result:aiDepth:aiTau:)` in `Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — ACID Transaction Management**.


• **`persistRoundTransactionally()`** | This method implements a complex multi-table atomic transaction for Memory Ladder rounds, updating session statistics, inserting round data, inserting round items for each card, updating set progress, and updating user ability (theta) estimation. All of these operations must succeed together or fail together to maintain consistency. The method uses a nested rollback function that can be called from anywhere within the transaction to ensure proper cleanup on failure. This is the most complex transaction in the system, demonstrating sophisticated understanding of database transaction semantics and the importance of atomicity for maintaining data integrity. Implemented in `LadderSessionDao.persistRoundTransactionally(userId:setId:level:summary:cards:)` in `Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift`.
Code shown later in this write-up: see section `5.3`, **Type A — ACID Transaction Management**.

• **`hash()`** | This method implements secure password hashing using SHA-256 with cryptographically secure salt generation. The method generates 16 random bytes using `SecRandomCopyBytes`, which provides cryptographically secure random numbers suitable for security applications. The salt is combined with the password, and the result is hashed using SHA-256. The salt and hash are then encoded (base64 for salt, hexadecimal for hash) and stored together. This approach prevents rainbow table attacks by ensuring that even identical passwords produce different hashes, and provides one-way hashing that makes it computationally infeasible to recover the original password. Implemented in `PasswordHash.hash(password:)` in `Memorix/Utils/PasswordHash.swift`.
Code shown later in this write-up: see section `5.3`, **Type B — Secure Password Recovery with Hashed Recovery Code**.


• **`getStatus()`** | This logic calculates the user's current streak by gathering active study days and then counting consecutive days from today or yesterday, depending on whether the user has already studied today. The implementation handles multiple sessions on the same day by storing day keys in a set, and it correctly stops the streak when a gap is found. This date arithmetic enables accurate streak tracking across multiple game modes while also supporting the dashboard's grey versus orange streak display states. Implemented in `StreakTracker.getStatus(userId:database:)`, `buildStatus(activeDays:)`, and `countDays(activeDays:startDate:formatter:calendar:)` in `Memorix/Utils/StreakTracker.swift`.
Code shown later in this write-up: see section `5.3`, **Type B — Streak Calculation**.

• **`parseSavedMarkup()`** | This method implements a state machine-based parser that converts markdown and HTML markup into `AttributedString` with proper formatting. The parser processes characters sequentially, maintaining state for current formatting (bold, italic, underline, highlight colour, etc.). The parser handles nested tags, escaped characters, HTML entities, and attribute extraction. When formatting tags are encountered, the current text buffer is flushed with the current formatting applied, then the formatting state is updated. This character-by-character approach enables accurate parsing of complex markup with nested tags and escaped characters, producing properly formatted text for display. Implemented in `MarkupParser.parseSavedMarkup(_:)` in `Memorix/Utils/MarkupParser.swift`.
Code shown later in this write-up: see section `5.3`, **Type B — Markup Parser**.

• **`getPlacementHeatMapData()`** | This method reconstructs and aggregates spatial gameplay analytics for Blocks mode. Each saved session stores placement counts as JSON; the method deserialises each JSON payload, reconstructs per-session 10x10 heat maps, and then performs cell-by-cell accumulation into a combined matrix. This provides a compact way to persist sparse placement data while still producing full-grid analytics for trend analysis. Implemented in `BlocksSessionDAO.getPlacementHeatMapData(userId:setId:)` in `Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift`, using `RecordBlockPlacements.fromJSON(_:)` and `getHeatMapData()` in `Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift`.
Code shown later in this write-up: see section `5.3`, **Type B — Blocks Heat Map Serialisation and Aggregation**.

• **`verifyUsername()`** | This method implements secure identity verification in the password-reset flow without relying on email. User input recovery codes are normalised, format-validated, and then checked against a salted one-way hash stored in the database. Only after hash verification succeeds does the flow permit password reset. This prevents account takeover from username-only knowledge and keeps recovery credentials non-reversible at rest. Implemented in `ForgotPasswordViewModel.verifyUsername()` in `Memorix/Views/Forgot Password/Logic/ForgotPassword.swift`, using `PasswordHash.verify(password:stored:)` in `Memorix/Utils/PasswordHash.swift` and `DatabaseOperations.getUserByUsername(_:)` in `Memorix/Database/DatabaseManager.swift`.
Code shown later in this write-up: see section `5.3`, **Type B — Secure Password Recovery with Hashed Recovery Code**.

### 5.1.2 Data Structures Used

Below is a table of data structures used within Memorix and their application.

**TABLE FORMAT:**
**Column 1: Data Structure | Column 2: Example/Evidence**

• **Relational Database** | The solution uses SQLite3 as a relational database with a normalised schema (3NF) containing multiple tables with foreign key relationships. The schema is defined in `DatabaseManager.initialiseSchema(at:)` in `Memorix/Database/CreateDatabase.swift`, which creates tables for users, folders, flashcard sets, flashcards, progress tracking, and session data for each game mode. Foreign key constraints with `ON DELETE CASCADE` and `ON DELETE SET NULL` ensure referential integrity, automatically maintaining consistency when records are deleted. This relational structure enables efficient querying of related data and supports complex operations such as aggregating progress across multiple flashcards.


• **Graph** | A graph data structure is implemented using database tables `search_nodes` and `search_edges` to represent the hierarchical folder structure. Nodes in the graph represent folders and flashcard sets, while edges represent parent-child relationships. This graph structure enables efficient traversal of the folder hierarchy using graph algorithms. The breadth-first search algorithm implemented in `SearchIndex.getDepths(userId:)` in `Memorix/Search/SearchIndex.swift` traverses this graph to calculate the depth of each node from root folders, which is essential for ranking search results by relevance.

• **Hash Table/Dictionary** | Hash tables (implemented as Swift dictionaries) are used extensively throughout the solution for efficient key-value lookups. The TicTacToe AI uses `TTTAIEngine._transpositionCache` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift` to store previously evaluated board positions, avoiding redundant calculations. The media cache uses separate dictionaries for images, audio, and video in `Memorix/Utils/MediaCache.swift` to enable fast retrieval of cached media. The adaptive card selector stores SM-2 snapshots keyed by flashcard ID in `Memorix/Game Modes/AdaptiveCardSelector.swift`, and the BFS algorithm stores depth values in a dictionary inside `SearchIndex.getDepths(userId:)` in `Memorix/Search/SearchIndex.swift`. These hash table implementations provide O(1) average-case lookup time, significantly improving performance.


• **Queue** | An array-based queue is implemented for breadth-first search traversal of the folder hierarchy graph. The queue is initialised with root nodes (folders with no parent) and processed level-by-level, ensuring that all nodes at depth `d` are processed before nodes at depth `d+1`. This level-order processing is essential for correct depth calculation, as each node's depth depends on its parent's depth. The queue implementation uses a Swift array with a moving index for dequeue operations, which avoids repeatedly shifting the array contents. Implemented in `SearchIndex.getDepths(userId:)` in `Memorix/Search/SearchIndex.swift`.


• **Set** | Set data structures are used for efficient membership testing and duplicate prevention. The streak calculation system stores active day keys in a `Set<String>` while building `StreakStatus` in `Memorix/Utils/StreakTracker.swift`, ensuring that multiple sessions on the same day are counted only once. The semantic similarity evaluator uses sets to store unique tokens for Jaccard similarity calculation in `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, enabling efficient set intersection and union operations. The media cache also uses a set to track paths that are currently loading in `Memorix/Utils/MediaCache.swift`, preventing duplicate loading operations. Sets provide O(1) average-case membership testing, making them ideal for these use cases.


• **Arrays/Lists** | Single-dimensional arrays are used extensively throughout the solution for storing ordered collections of items. The Quiz game mode uses the `questionOrder` array in `Memorix/Game Modes/Quiz/Logic/QuizState.swift`, ensuring that questions are presented in a consistent sequence. TicTacToe game persistence stores all moves in the `[TTTMove]` parameter used by `persistGame(...)` in `Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift`, enabling replay and analysis. The TicTacToe AI also stores scored move options in an array of tuples before selection in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`. Arrays provide efficient sequential access and are the natural choice for ordered collections where index-based access is needed.

• **Multi-Dimensional Arrays** | Two-dimensional arrays are used to represent game boards and matrices for algorithm calculations. The TicTacToe board is represented as `[[TicTacToeCellState]]` in `TTTAIEngine.minimaxScore(board:depth:alpha:beta:maximising:player:)` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, enabling efficient access to board positions using row and column indices. The Levenshtein distance algorithm uses a 2D matrix to store intermediate calculations in `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, with each cell `[i][j]` representing the edit distance between the first `i` characters of one string and the first `j` characters of another. This matrix enables the dynamic programming approach to efficiently calculate edit distance.

• **Stack** | A stack data structure is used implicitly through recursive function calls, with the call stack managing the stack frames. The minimax algorithm uses recursion to explore the game tree in `TTTAIEngine.minimaxScore(...)` in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, with each recursive call pushing a new frame onto the call stack. The recursive folder traversal in `ItemLockManager.lockFolderRecursively(folderName:password:username:)` in `Memorix/Utils/ItemLockManager.swift` also uses the call stack to manage the traversal state. While Swift's call stack has depth limits, these are sufficient for the typical use cases in this application (TicTacToe game trees are small, and folder hierarchies are typically shallow).

• **Tuples** | Value tuples are used to group related data without creating a formal struct or class. The TicTacToe AI uses tuples to pair positions with their scores in `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, enabling easy sorting and selection. The `terminalScore` helper in the same file returns a tuple containing both a boolean and a score. The set ranking algorithm in `SM2Scheduler.rankSetsForUser(userId:)` in `Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift` also uses tuples to store aggregated set scores. Tuples provide a lightweight way to group related values without the overhead of creating a new type.

• **Result Types** | Swift's `Result` type is used for type-safe error handling, enabling methods to return either a success value or an error without using exceptions or optional values. The TicTacToe game persistence method returns `Result<(sessionId: Int64, gameId: Int64), TTTPersistenceError>` in `TTTSessionDAO.persistGame(...)` in `Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift`, allowing callers to handle success and failure cases explicitly. The Blocks session completion method returns `Result<Int64, BlocksPersistenceError>` in `completeSessionWithConnection(...)` in `Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift`, providing detailed error information when operations fail. This approach makes error handling explicit and prevents errors from being silently ignored, improving code reliability.

• **Sparse Grid Map (Dictionary-backed)** | Blocks placement analytics use a sparse dictionary representation where each occupied coordinate is keyed as `"row,col"` and mapped to a `PlacementData` struct containing counts and per-shape frequencies in `Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift`. This structure avoids storing a full matrix during gameplay, reducing memory use when only part of the board is active. It is later materialised into a 10x10 array only when heat-map output is needed.

• **Thread-safe Session Map** | Live session timing is stored in a dictionary keyed by `(userId, setId, mode)` as a composed string, with access protected by `NSLock` in `Memorix/Game Modes/GameSessionTracker.swift`. This combines O(1) average lookup/update performance with explicit synchronisation so concurrent starts and ends do not corrupt state.

• **Codable Token Structure** | Remembered-login state uses a dedicated `SimpleTokenData` struct in `Memorix/Utils/LoginPersistence.swift`, serialised to JSON. The struct stores username, timestamp, and device fingerprint, enabling deterministic validation of token age and device binding before auto-login is accepted. This provides a clear, typed persistence model rather than loosely structured key-value storage.

## 5.2 Code Complexity

To make it easier to identify complex classes, I have categorised my classes into three groups. Group A classes are the most complex classes, likely featuring skills from group A of the AQA example skills, or other skills of similar complexity. Group B classes are less complex, but still not trivial, likely featuring skills from group B of the AQA example skills, or other skills of similar complexity. Group C classes are not very complex, although still often feature skills from group B of the AQA example skills, or other skills of similar complexity.

### Group A – Technical Skill Descriptions (from AQA Table 1)

**Model:**
- Complex data structures (e.g. graphs, trees, stacks, queues, hash tables)
- Complex data model with multiple related entities
- Complex file organisation and access
- Complex validation

**Algorithms:**
- Complex user-defined algorithms (e.g. recursive algorithms, complex sorts, searches, optimisation algorithms)
- Complex standard algorithms (e.g. A* pathfinding, Dijkstra’s shortest path, binary tree traversals)
- Complex mathematical/statistical processes (e.g. normalisation, probability distributions, statistical analysis)

### Group B – Technical Skill Descriptions (from AQA Table 1)

**Model:**
- Simple data structures (e.g. arrays, lists, dictionaries)
- Simple data model with related entities
- Simple file organisation and access
- Simple validation

**Algorithms:**
- Simple user-defined algorithms (e.g. simple sorts, searches, calculations)
- Simple standard algorithms (e.g. linear search, bubble sort)
- Simple mathematical/statistical processes (e.g. averages, percentages, basic calculations)

### Group C – Technical Skill Descriptions (from AQA Table 1)

**Model:**
- Simple data structures (e.g. arrays, lists)
- Simple data model
- Simple file handling
- Basic validation

**Algorithms:**
- Simple user-defined algorithms
- Simple standard algorithms
- Simple calculations

## 5.3 Annotated Program Code (by Type)

### Type A Evidence (Most Complex)

**Type A — SM-2 Spaced Repetition Algorithm**

What it does (1 sentence): Implements the SM-2 spaced repetition algorithm to calculate optimal review intervals based on user recall performance, using mathematical formulas for ease factor adjustment and interval calculation with state machine logic distinguishing learning and reviewing phases.

Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (state-based scheduling logic), complex mathematical/statistical processes (ease factor calculations, interval scheduling), and complex data model with multiple related entities (progress tracking, set-level aggregation).

Code location to paste from: Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift (lines 114-190), Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift (lines 109-384)
This code defines the spaced repetition data model used by the scheduler.
This code updates flashcard progress and schedules the next review date after a user response.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type A — Search Algorithm with BFS Graph Traversal**

What it does (1 sentence): Implements breadth-first search to calculate node depths in hierarchical folder structures, then uses multi-factor heuristic scoring (exact/partial/keyword matching with depth penalties) to rank search results by relevance.

Why it is Type A (1 sentence referencing Group A skills): Features complex data structures (graph with nodes and edges), complex standard algorithms (BFS traversal), and complex user-defined algorithms (multi-factor heuristic scoring system).

Code location to paste from: Memorix/Search/SearchIndex.swift (lines 360-443 for getDepths, lines 59-287 for search method)
This code computes node depths using a breadth-first traversal so items can be penalised by folder depth.
This code tokenises the query and scores results using exact name, partial name, keyword matches, and a depth penalty.

Code (paste below):


[PASTE CODE SNIPPET HERE]

---

**Type A — TicTacToe AI with Minimax and Alpha-Beta Pruning**


What it does (1 sentence): Implements minimax algorithm with alpha-beta pruning for optimal TicTacToe play, using transposition caching to avoid redundant calculations and temperature-based softmax selection for adaptive difficulty.


Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (recursive minimax with pruning), complex data structures (hash tables for transposition cache), and complex mathematical/statistical processes (softmax probability distribution).

Code location to paste from: Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift (lines 126-211 for minimaxScore, lines 214-252 for selectMoveWithTemperature)
This code evaluates board positions using minimax scoring to choose strong moves.
This code selects a move using temperature to control how random the choice feels.


Code (paste below):

[PASTE CODE SNIPPET HERE]

---


**Type A — Semantic Similarity Evaluation with Multi-Metric Scoring**

What it does (1 sentence): Combines four string similarity algorithms (Levenshtein edit distance, token Jaccard, trigram cosine, key phrase coverage) with weighted composition and adaptive thresholds to evaluate user answers against stored answers.


Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (dynamic programming for Levenshtein distance), complex mathematical/statistical processes (weighted composition, cosine similarity, probability distributions), and optimisation algorithms (multi-metric scoring system).

Code location to paste from: Memorix/Utils/Semantic Similarity/ManualEvaluator.swift (lines 439-541 for evaluateSingleLegacy, lines 721-786 for levenshteinDistance, lines 790-842 for trigramCosineSimilarity)
This code calculates the semantic similarity score by combining multiple text similarity metrics into one weighted result.
This code calculates edit similarity using a Levenshtein distance matrix.
This code calculates cosine similarity using trigram token vectors.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---


**Type A — Memory Ladder Rasch Model and Adaptive Difficulty**

What it does (1 sentence): Implements Rasch model (Item Response Theory) to predict success probability based on user ability and question difficulty, with gradient descent-like parameter estimation and time-adjusted difficulty calculations.

Why it is Type A (1 sentence referencing Group A skills): Features complex mathematical/statistical processes (Rasch model logistic probability functions, gradient descent parameter estimation), complex user-defined algorithms (adaptive difficulty selection), and statistical analysis (theta estimation, probability distributions).

Code location to paste from: Memorix/Game Modes/Memory Ladder/Logic/MLBatchSelection.swift (lines 326-352 for predictedSuccessProbability), Memorix/Game Modes/Memory Ladder/Logic/MLGameplay.swift (lines 464-483 for calculateTimeAdjustedDifficulty), Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift (lines 1170-1261 for updateUserTheta)
This code calculates the predicted probability of a correct answer using the user theta and the question difficulty.
This code adjusts difficulty using response time so fast correct answers increase difficulty more than slow ones.
This code updates the stored user theta value after a round using the recorded performance.


Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type A — Blocks Hint System with Strategy Pattern**


What it does (1 sentence): Implements hint system using Strategy pattern with multiple evaluators (line clearing, space efficiency, future moves) that simulate block placements and calculate composite scores using weighted composition.


Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (move evaluation with simulation), complex data structures (board state representation), and optimisation algorithms (weighted strategy scoring to choose the best hint).


Code location to paste from: Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift (lines 35-57 for LineClearingEvaluator, lines 126-228 for HintEngine)
This code scores candidate moves based on how many lines they would clear.
This code combines evaluator scores to recommend the best move as a hint.

Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type A — ACID Transaction Management**

What it does (1 sentence): Implements atomic multi-table database transactions with rollback functions ensuring data consistency across session creation, game statistics, and individual moves.

Why it is Type A (1 sentence referencing Group A skills): Features complex data model with multiple related entities (multi-table relationships), complex file organisation and access (transaction management), and complex validation (atomicity guarantees).

Code location to paste from: Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift (lines 334-619 for persistGame), Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift (lines 604-1160 for persistRoundTransactionally)
This code persists a full TicTacToe game in one transaction, including session updates and move outcomes.
This code persists a full memory ladder round in one transaction, preventing partial round data from being written.


Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type A — Graph Data Structure Implementation**

What it does (1 sentence): Implements graph data structure using database tables (search_nodes, search_edges) to represent hierarchical folder relationships, with depth maps for BFS traversal and adjacency relationships.


Why it is Type A (1 sentence referencing Group A skills): Features complex data structures (graph with nodes and edges), complex data model with multiple related entities (hierarchical relationships), and complex file organisation and access (graph-based search index).


Code location to paste from: Memorix/Database/CreateDatabase.swift (lines 220-286 for table creation), Memorix/Search/SearchIndex.swift (lines 360-443 for getDepths)
This code creates the folder, set, and search-graph tables used by the relational database schema.
This code computes node depths in the search graph so results can be ranked using a depth penalty.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

### Type B Evidence (Medium Complexity)

**Type B — Adaptive Card Selection Algorithm**

What it does (1 sentence): Calculates composite scores for flashcards based on urgency, difficulty gap, and stability factors, using weighted composition to balance competing objectives.

Why it is Type B (1 sentence referencing Group B skills): Features simple user-defined algorithms (score calculation with weighted factors) and simple mathematical/statistical processes (normalisation and weighted averages).

Code location to paste from: Memorix/Game Modes/AdaptiveCardSelector.swift (lines 4-395)
This code shows adaptive card selection that prioritises cards using urgency, difficulty targeting, and stability measures.

Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type B — Database Schema and Table Creation**

What it does (1 sentence): Manages database initialisation, schema creation with foreign key constraints, connection handling, and ensures database exists before operations.

Why it is Type B (1 sentence referencing Group B skills): Features simple data model with related entities (foreign key relationships) and simple file organisation and access (database connection management).

Code location to paste from: Memorix/Database/CreateDatabase.swift (lines 196-608 for initialiseSchema)
This code shows the database initialisation logic that creates all required tables and constraints.

Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type B — Session DAOs for Game Modes**

What it does (1 sentence): Implements data access objects for each game mode to handle session persistence, game state storage, and database operations.

Why it is Type B (1 sentence referencing Group B skills): Features simple data model with related entities (session tables) and simple file organisation and access (CRUD operations with parameterised queries).

Code location to paste from: Memorix/Game Modes/Quiz/Logic/QuizSessionDAO.swift (lines 1-412), Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift (lines 1-1497), Memorix/Game Modes/Flashcard Review/Logic/FRSessionDAO.swift (lines 1-426)
This code saves quiz sessions and per-session metrics into the database.
This code saves blocks sessions and session metrics into the database, including placement heat maps.
This code saves flashcard review sessions and per-card outcomes into the database.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---


**Type B — Quiz State Management**

What it does (1 sentence): Manages quiz session state, question order, and scoring logic within dedicated logic files.

Why it is Type B (1 sentence referencing Group B skills): Features simple data structures (arrays, dictionaries for state) and simple user-defined algorithms (state transitions and score updates).

Code location to paste from: Memorix/Game Modes/Quiz/Logic/QuizState.swift (lines 7-290), Memorix/Game Modes/Quiz/Logic/QuizQuestions.swift (lines 9-56 and 59-172), Memorix/Game Modes/Quiz/Logic/QuizAnswering.swift (lines 9-140)
This code stores the main quiz session state, including the current question index and tracked user answers.
This code prepares the question order and loads the current question with its answer options.
This code handles multiple-choice and typed-answer marking, including score changes.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---



**Type B — Set Persistence and File Management**


What it does (1 sentence): Manages JSON file storage for flashcard sets with directory organisation, and synchronises file system changes with database metadata.

Why it is Type B (1 sentence referencing Group B skills): Features simple file organisation and access (JSON file operations) and simple data model (file path tracking).

Code location to paste from: Memorix/Utils/SetPersistence.swift (lines 1-1387)
This code shows how sets and flashcards are saved to JSON and synchronised with the relational database.

Code (paste below):


[PASTE CODE SNIPPET HERE]


---

**Type B — Streak Calculation**

What it does (1 sentence): Calculates consecutive days with completed sessions across all game modes using date arithmetic and Set-based active day collection.


Why it is Type B (1 sentence referencing Group B skills): Features simple data structures (Set for active days) and simple mathematical/statistical processes (date arithmetic, consecutive day counting).


Code location to paste from: Memorix/Utils/StreakTracker.swift (lines 1-241)
This code shows how session completion dates are aggregated to compute daily streaks across multiple game modes.


Code (paste below):


[PASTE CODE SNIPPET HERE]

---

**Type B — Markup Parser**

What it does (1 sentence): Converts markdown and HTML markup into AttributedString with proper formatting using a state machine-based parser.

Why it is Type B (1 sentence referencing Group B skills): Features simple user-defined algorithms (character-by-character parsing) and simple data structures (state tracking with variables).

Code location to paste from: Memorix/Utils/MarkupParser.swift (lines 19-615)
This code shows the markup parsing used to convert saved formatting into attributed strings for display.


Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type B — Secure Password Recovery with Hashed Recovery Code**

What it does (1 sentence): Implements password recovery by generating a one-time 9-digit recovery code at account creation, storing only its salted hash, and requiring hash-verified recovery-code input before allowing a password reset.

Why it is Type B (1 sentence referencing Group B skills): Features simple validation (input normalisation and format checks), simple data model with related entities (users table recovery hash field), and simple file organisation and access (coordinated read/update database operations).

Code location to paste from: Memorix/Views/Create Account/Logic/CreateAccount.swift (lines 125-132 and 188-210), Memorix/Views/Forgot Password/Logic/ForgotPassword.swift (lines 19-67 and 98-189), Memorix/Utils/PasswordHash.swift (lines 10-96), Memorix/Database/DatabaseManager.swift (lines 7-151)
This code generates the 9-digit recovery code, formats it, hashes it, and passes it into account creation.
This code verifies username plus recovery code hash and then writes the new password hash after validation.
This code performs salted SHA-256 hash creation and verification used for passwords and recovery codes.
This code performs the database insert, lookup, and password update queries used by the recovery flow.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type B — Blocks Heat Map Serialisation and Aggregation**

What it does (1 sentence): Stores sparse block placements as JSON, reconstructs per-session heat maps, and aggregates them into one combined 10x10 matrix for analytics.

Why it is Type B (1 sentence referencing Group B skills): Features simple data structures (dictionary-backed sparse grid and 2D arrays), simple user-defined algorithms (cell-by-cell accumulation), and simple file organisation and access (JSON serialisation/deserialisation).

Code location to paste from: Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift (lines 5-185), Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift (lines 996-1096)
This code serialises and deserialises sparse placement data between memory and JSON.
This code merges session heat maps into one aggregate grid for user-level analytics.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

### Type C Evidence (Lower Complexity)

**Type C — Core Data Models**


What it does (1 sentence): Defines core data models including Flashcard, FlashcardSet, Folder structures used throughout the application for representing hierarchical content organisation.


Why it is Type C (1 sentence referencing Group C skills): Features simple data structures (structs with basic properties) and simple data model (flat or shallow relationships).

Code location to paste from: Memorix/Utils/GeneralModels.swift (lines 4-75 for Flashcard, Folder, FlashcardSet)
This code defines the flashcard model used across game modes and saving.
This code defines folder and set models used for hierarchical set organisation.


Code (paste below):

[PASTE CODE SNIPPET HERE]


---


**Type C — Session Models**

What it does (1 sentence): Defines simple session models used to store quiz, blocks, and memory ladder session data and analytics values.


Why it is Type C (1 sentence referencing Group C skills): Features simple data structures (structs with basic properties) and simple data model (flat session records).


Code location to paste from: Memorix/Game Modes/Quiz/Logic/QuizModels.swift (lines 15-68), Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift (lines 211-239), Memorix/Game Modes/Memory Ladder/Logic/MLModels.swift (lines 166-254)
This code defines quiz model types that store per-session metrics used in analytics.
This code defines blocks session summary and detail models used in analytics.
This code defines memory ladder model types that store per-round metrics used in analytics.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type C — Basic CRUD Operations**

What it does (1 sentence): Demonstrates create, read, update, delete operations for flashcard sets and flashcards using parameterised queries.

Why it is Type C (1 sentence referencing Group C skills): Features simple file handling (basic database operations) and simple calculations (CRUD operations).

Code location to paste from: Memorix/Database/DatabaseManager.swift (lines 194-286 for createFlashcardSet, getFlashcardSets)
This code shows how flashcard sets are created and loaded from the database as part of normal app navigation and saving.

Code (paste below):


[PASTE CODE SNIPPET HERE]

---

**Type C — Remembered Login Token Validation**

What it does (1 sentence): Persists a simple login token to JSON and validates both expiry time and device id before restoring remembered login state.

Why it is Type C (1 sentence referencing Group C skills): Features simple file handling (JSON encode/decode to local storage) and basic validation (timestamp and device-id checks).

Code location to paste from: Memorix/Utils/LoginPersistence.swift (lines 46-255)
This code writes and reloads remembered-login token data from disk.
This code validates token freshness and device match before allowing automatic remembered login.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type C — Basic Validation**

What it does (1 sentence): Implements input validation for usernames, passwords, and user inputs with basic constraint checking.


Why it is Type C (1 sentence referencing Group C skills): Features basic validation (simple constraint checking) and simple calculations (validation rules).

Code location to paste from: Memorix/Utils/PasswordValidation.swift (lines 51-158)
This code shows password strength checks that enforce minimum security rules during password-related account flows.


Code (paste below):

[PASTE CODE SNIPPET HERE]

## 5.4 Table 2 Coding Style Evidence

The list below follows Table 2 from the bottom upwards, because the examiner checks the coding-style evidence cumulatively from the lower rows first. Only logic-code examples are used here.

**Annotation used effectively where required**

Example 1: `Memorix/Utils/PasswordHash.swift` (lines 9-20) uses short comments above each small step, such as generating the salt and storing the final hash text, so the reader can follow the process quickly.

Example 2: `Memorix/Utils/LoginPersistence.swift` (lines 166-180) uses short comments such as `reads raw json file data from disk`, `decodes json into token model`, and `calculates token age in seconds`, so the loading steps are easy to follow.

**Meaningful identifier names**

Example 1: `Memorix/Utils/PasswordHash.swift` (lines 26-63) uses local names such as `_storedParts`, `_storedSaltBase64Text`, `_storedHashHex`, `_storedSaltData`, and `_recomputedHashHex`, so each step of the verification process is clear.

Example 2: `Memorix/Utils/LoginPersistence.swift` (lines 74-96) uses names such as `_hostName`, `_bundleId`, `_deviceId`, and `_tokenToSave`, so each value has a clear meaning in the remembered-login flow.

**File paths parameterised**

Example 1: `Memorix/Database/CreateDatabase.swift` (lines 37-42) uses `userFolderURL(username:)` so user storage paths are created from a username parameter rather than being hardcoded.

Example 2: `Memorix/Database/CreateDatabase.swift` (lines 147-154) uses `flashcardSetFileURL(username:relativePath:setName:fileExtension:)` so set file locations are built from parameters instead of fixed strings.

**Consistent style throughout**

Example 1: `Memorix/Utils/PasswordHash.swift` (lines 4-24) and `Memorix/Utils/LoginPersistence.swift` (lines 45-59) both use the same Allman brace style, underscore-prefixed local variables, and short intent comments.

Example 2: `Memorix/Utils/PasswordValidation.swift` (lines 51-79) and `Memorix/Views/Forgot Password/Logic/ForgotPassword.swift` (lines 97-129) both use the same simple `if` checks, early returns, and short comments, so the coding style stays consistent across files.

**Self-documenting code**

Example 1: `Memorix/Views/Forgot Password/Logic/ForgotPassword.swift` (lines 193-218) uses the helper names `normaliseRecoveryCode(_:)` and `isRecoveryCodeFormatValid(_:)`, so the control flow reads almost like English.

Example 2: `Memorix/Utils/LoginPersistence.swift` (lines 45-164) uses method and property names such as `saveLoginState`, `clearLoginState`, `hasValidRememberedLogin`, and `loadPersistedLoginState`, so the file is easy to understand without long explanations.

**Appropriate indentation**

Example 1: `Memorix/Utils/PasswordValidation.swift` (lines 65-145) keeps each validation check and its matching `else` block aligned in the same pattern, which makes the rule sequence easy to scan.

Example 2: `Memorix/Utils/LoginPersistence.swift` (lines 61-116) keeps the `if`, `do`, and `catch` blocks evenly indented, so the save flow is easy to follow from top to bottom.

**Use of constants**

Example 1: `Memorix/Utils/LoginPersistence.swift` (lines 15-18) stores the remembered-login lifetime in the constant `tokenValidForSeconds`, instead of repeating the same time calculation in multiple places.

Example 2: `Memorix/Utils/PasswordHash.swift` (lines 6-7) stores the separator and salt length as `separatorCharacter` and `saltByteCount`, so the hashing format is defined once.

**Managed casting of types**

Example 1: `Memorix/Database/DatabaseManager.swift` (lines 93-106) uses guarded casts from SQLite row values to `Int64` and `String` before building the user tuple in `getUserByUsername(_:)`.

Example 2: `Memorix/Database/DatabaseManager.swift` (lines 267-281) explicitly handles both `Int64` and `Int` when rebuilding flashcard set records in `getFlashcardSets(for:)`.

**Minimal use of global variables**

Example 1: `Memorix/Database/DatabaseManager.swift` (lines 7-49) takes `username`, `passwordHash`, and `recoveryCodeHash` as parameters in `createUser(...)`, so the method works from supplied values rather than hidden mutable globals.

Example 2: `Memorix/Achievements/PerformanceAchievements.swift` (lines 4-42) decides which achievements to unlock from the supplied `database`, `userId`, and `facts` values, so it does not rely on hidden global game state.

**Good use of local variables**

Example 1: `Memorix/Utils/PasswordHash.swift` (lines 12-20) uses `_saltBytesData`, `_saltedPasswordHashHex`, and `_saltBase64Text` to split the hash-building process into small, clear steps.

Example 2: `Memorix/Database/CreateDatabase.swift` (lines 124-130) uses `_defaultSettings`, `_encoder`, and `_data` to build and save the default user-settings file in a simple step-by-step way.

**Modularisation of code**

Example 1: `Memorix/Database/CreateDatabase.swift` (lines 195-607) and `Memorix/Database/DatabaseManager.swift` (lines 7-320) separate database setup from everyday database operations, so schema code and CRUD code are not mixed together.

Example 2: `Memorix/Achievements/AchievementGeneralStuff.swift` (lines 4-120) and `Memorix/Achievements/PerformanceAchievements.swift` (lines 4-42) separate shared achievement helper logic from one specific achievement category, so each file keeps a narrower responsibility.

**Well-designed user interface**

Example 1: `Memorix/Utils/MarkupParser.swift` (lines 19-34) supports a clearer interface by converting saved markup into formatted text consistently, so bold, italic, underline, highlights, and colours appear the same wherever flashcards are shown.

Example 2: `Memorix/Utils/MediaCache.swift` (lines 30-38 and 121-159) supports a smoother interface by preloading media and then giving simple getter methods to fetch the correct cached asset when a screen needs it.

**Good exception handling**

Example 1: `Memorix/Utils/LoginPersistence.swift` (lines 166-245) uses `do` and `catch` when reading and decoding the remembered-login file, then clears invalid saved data safely instead of crashing.

Example 2: `Memorix/Database/CreateDatabase.swift` (lines 611-620) catches SQL errors inside `runSQLQuery(database:sql:)` and rethrows an `NSError` with the failing SQL attached, which gives clearer failure information.

**Defensive programming**

Example 1: `Memorix/Views/Forgot Password/Logic/ForgotPassword.swift` (lines 21-56) checks for empty values and then validates that the recovery code is exactly 9 digits before querying the database.

Example 2: `Memorix/Database/DatabaseManager.swift` (lines 81-106) uses guarded database preparation, row lookup, and type casting in `getUserByUsername(_:)`, so invalid or missing database data is rejected safely.

**Modules (collections of subroutines) with common purpose grouped**

Example 1: `Memorix/Database/CreateDatabase.swift` (lines 1-607) and `Memorix/Database/DatabaseManager.swift` (lines 1-320) group database setup and database operations together in the database folder.

Example 2: `Memorix/Achievements/AchievementGeneralStuff.swift` (lines 1-682), `Memorix/Achievements/OnboardingAchievements.swift` (lines 1-138), `Memorix/Achievements/PerformanceAchievements.swift` (lines 1-42), `Memorix/Achievements/VolumeAchievements.swift` (lines 1-47), and `Memorix/Achievements/ConsistencyAchievements.swift` (lines 1-16) group achievement logic by one shared purpose.

**Cohesive modules (subroutines)**

Example 1: `Memorix/Utils/PasswordHash.swift` (lines 1-96) is cohesive because its methods only deal with hashing and verifying salted password text.

Example 2: `Memorix/Utils/LoginPersistence.swift` (lines 1-255) is cohesive because it only deals with saving, loading, and clearing remembered-login data.

**Loosely coupled modules (subroutines)**

Example 1: `Memorix/Views/Forgot Password/Logic/ForgotPassword.swift` (lines 44-55) calls `DatabaseOperations.getUserByUsername(_:)` and `PasswordHash.verify(password:stored:)` through their interfaces without needing to know how the database or hashing internals work.

Example 2: `Memorix/Achievements/PerformanceAchievements.swift` (lines 8-38) uses `addAchievementKey(...)` and the supplied `AchievementFacts` values rather than writing SQL directly, so the performance-achievement file is not tightly tied to database internals.

**Modules (subroutines) with appropriate interfaces**

Example 1: `Memorix/Utils/PasswordHash.swift` (lines 10-24) exposes `hash(password:)` and `verify(password:stored:)`, which are short, clear interfaces for the two main password-hashing tasks.

Example 2: `Memorix/Database/DatabaseManager.swift` (lines 52-107 and 109-150) exposes `getUserByUsername(_:)` and `updateUserPassword(username:newPasswordHash:)`, which give simple interfaces for account lookup and password updates without exposing raw SQL to the caller.
