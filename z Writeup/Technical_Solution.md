# 5. Technical Solution

The Memorix application is implemented in Swift for macOS, using SQLite3 for persistent data storage and MLX (Machine Learning eXchange) for AI-assisted answer verification. This section provides detailed evidence of the technical implementation, focusing on the algorithms, data structures, and programming techniques that demonstrate sophisticated technical complexity. The solution implements advanced algorithms, sophisticated data structures, a well-designed database model, effective abstraction and modularity, and comprehensive robustness measures.

## 5.1 Technical Complexity and Skills

Below is a table of technical complexity and skills from an object-oriented programming perspective demonstrated within Memorix.

**TABLE FORMAT:**
**Column 1: Name | Column 2: Evidence of use**

• **Object-Oriented Programming** | The entire solution is implemented in Swift, an object-oriented language, and follows this paradigm throughout. Almost all functionality is organised into classes, structs, and protocols, with core business logic encapsulated in classes such as `SM2Scheduler` (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`), `TTTAIEngine` (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`), and `SearchIndex` (`Memorix/Search/SearchIndex.swift`). This object-oriented approach enables code reuse, maintainability, and clear separation of concerns.

• **Encapsulation** | Almost all classes in the solution are fully encapsulated, meaning internal data and implementation details are kept private and accessed only through public methods or properties. This design choice prevents variables from being unexpectedly modified and ensures data integrity. For example, the `TTTAIEngine` class maintains a private `_transpositionCache` property (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 6) that cannot be directly accessed from outside the class. Similarly, `SM2Scheduler` uses private extension methods such as `computeDueScore()` and `parseISO()` (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`, lines 509 and 553) to hide implementation details while exposing only the necessary public interface.

• **Access Specifiers** | The solution makes extensive use of Swift's access control modifiers (private, fileprivate, and public) to control how classes, methods, and properties can be accessed. Private properties prevent external code from directly modifying internal state, as demonstrated in the `TTTAIEngine` class where `_transpositionCache` is kept private (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 6). Public interfaces expose only the functionality that external code needs, creating a clear contract between different parts of the system.

• **Abstraction** | Protocols are used extensively to create abstractions without requiring inheritance. This approach allows different implementations to be used interchangeably while maintaining a consistent interface. The `SpacedRepetitionAlgorithm` protocol (`Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift`, protocol at line 100) defines the interface for spaced repetition implementations, enabling the system to support different algorithms in the future. Similarly, the `EvaluateMove` protocol (`Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`, protocol at line 4) enables different evaluation strategies to be used in the Blocks game hint system without modifying the core hint logic.

• **Polymorphism** | Protocol-based polymorphism allows different implementations to be used interchangeably at runtime. The `SM2` class conforms to the `SpacedRepetitionAlgorithm` protocol, meaning it can be used anywhere the protocol is expected. In the Blocks hint system, multiple `EvaluateMove` implementations (`LineClearingEvaluator`, `SpaceEfficiencyEvaluator`, `FutureMovesEvaluator`) can all be used polymorphically because they conform to the same protocol. This design enables the hint system to combine different evaluation strategies without knowing their specific implementations.

• **Classes** | Core business logic is implemented in classes, which provide reference semantics and enable shared state. Key classes include `SM2Scheduler` (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`) for managing spaced repetition scheduling, `ManualEvaluator` (`Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`) for semantic similarity evaluation, `TTTAIEngine` (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`) for game AI logic, and `MediaCache` (`Memorix/Utils/MediaCache.swift`) for media caching. These classes encapsulate complex algorithms and maintain state across method calls.

• **Structs** | Value types implemented as structs are used for data models and stateless utilities where value semantics are appropriate. The `PasswordHash` struct (`Memorix/Utils/PasswordHash.swift`) provides static methods for password hashing without maintaining any state. The `AdaptiveCardSelector` struct (`Memorix/Game Modes/AdaptiveCardSelector.swift`) performs card selection calculations without storing instance data. The `ItemLockManager` struct (`Memorix/Utils/ItemLockManager.swift`) provides utility functions for item locking. Using structs for these purposes ensures that data is copied rather than shared, preventing unexpected mutations.

• **Composition** | Composition is demonstrated through strong ownership relationships where contained objects cannot exist independently of their container. The `TTTAIEngine` class (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, class `TTTAIEngine`) stores a `_transpositionCache` dictionary (line 6) containing `TranspositionEntry` instances. If `TTTAIEngine` was destroyed, the cache entries would also be destroyed. The `HintEngine` class (`Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`, class `HintEngine` at line 135) stores evaluator instances in its `evaluators` collection (line 137), and those composed strategy objects are managed through the engine's lifecycle. This composition approach provides greater flexibility than inheritance and avoids deep class hierarchies.


• **Static Methods** | Utility functions that don't require instance state are implemented as static methods, allowing them to be called without creating an object. The `PasswordHash` struct provides static methods `hash()` and `verify()` (`Memorix/Utils/PasswordHash.swift`) for password operations. The `MarkupParser` class uses static methods like `parseSavedMarkup()` (`Memorix/Utils/MarkupParser.swift`) to parse markup text. Using static methods for utilities makes it clear that no instance state is required and prevents unnecessary object creation.


• **Instantiation** | Objects are created through initialiser methods (`init`) that set up the initial state of instances. Every class and struct in the solution defines one or more initialisers to ensure objects are properly configured when created. For example, the `TTTAIEngine` class (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, class `TTTAIEngine` at line 3) uses an initialiser to set up the transposition cache and other internal state. The `BlockCell` struct (`Memorix/Game Modes/Blocks/Logic/BlockShapes.swift`, struct `BlockCell` at line 85) uses an initialiser to set row and column values. Initialisers ensure that objects are always in a valid state when created, preventing errors from uninitialised properties.

• **Inheritance** | Class inheritance is used to create specialised classes that extend base classes, inheriting their properties and methods while adding or modifying functionality. The `BaseEvaluator` class (`Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`, class `BaseEvaluator` at line 12) serves as a base class for evaluation strategies, and specialised evaluators such as `LineClearingEvaluator` (line 35), `SpaceEfficiencyEvaluator` (line 63), and `FutureMovesEvaluator` (line 89) inherit from it. Similarly, the `BaseBlockShape` class (`Memorix/Game Modes/Blocks/Logic/BlockShapes.swift`, class `BaseBlockShape` at line 115) is inherited by specific block shape classes like `SingleBlock` (line 142), `TwoBlockShape` (line 157), and `ThreeBlockShape` (line 173). Inheritance enables code reuse by allowing child classes to inherit common functionality from parent classes while specialising behaviour for specific use cases.


• **Aggregation** | Aggregation is demonstrated through relationships where objects are stored in collections but can exist independently of their container. The `HintEngine` class (`Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`, class `HintEngine` at line 135) stores an array of `EvaluateMove` instances in its `evaluators` property (line 137). These evaluator objects can exist independently and are created separately before being added to the array. Aggregation allows objects to be shared and reused across different contexts, providing flexibility in how objects are organised and managed.

• **Private Methods** | Private methods are used to encapsulate implementation details and helper functions that should not be part of the public interface. The `TTTAIEngine` class (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, class `TTTAIEngine` at line 3) uses private methods such as `minimaxScore()` (line 137), `selectMoveWithTemperature()` (line 229), and `staticEvaluation()` (line 310) to hide the complexity of the AI algorithm from external code. The `SM2Scheduler` class (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`, class `SM2Scheduler` at line 4) uses private extension methods like `computeDueScore()` (line 509) and `parseISO()` (line 553) to encapsulate helper logic. Private methods improve code organisation by separating public interfaces from internal implementation details, making the codebase easier to understand and maintain.

• **Overriding** | Method and property overriding is used extensively in inheritance hierarchies to provide specialised implementations in child classes. The `LineClearingEvaluator` class (`Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`, class `LineClearingEvaluator` at line 35) overrides both the `name` property (line 38) and the `evaluate()` method (line 44) from its parent `BaseEvaluator` class. Similarly, the `SingleBlock` class (`Memorix/Game Modes/Blocks/Logic/BlockShapes.swift`, class `SingleBlock` at line 142) overrides the `cells` property (line 144) from `BaseBlockShape` to provide its specific cell configuration. Overriding allows child classes to customise inherited behaviour while maintaining the same interface, enabling polymorphism and code reuse.

• **Random Number Generation** | Random number generation is used throughout the solution for various purposes, including game mechanics, cryptographic operations, and probabilistic algorithms. The `BlocksRandomGeneration.swift` file (`Memorix/Game Modes/Blocks/Logic/BlocksRandomGeneration.swift`, function `generateRandomBlocks()` at line 6) uses `shuffled()` and `randomElement()` to generate random block shapes for gameplay. The `TTTAI.swift` file (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, method `selectMoveWithTemperature()` at line 229) uses `Double.random(in: 0.0..<1.0)` (line 264) for temperature-based probabilistic move selection. The `PasswordHash` struct (`Memorix/Utils/PasswordHash.swift`, struct `PasswordHash` at line 6) uses `SecRandomCopyBytes()` (line 16) to generate cryptographically secure random salt values for password hashing. Random number generation enables non-deterministic behaviour, game variety, and security features.

• **Exception Handling** | Exception handling using Swift's `throws`, `try`, and `catch` keywords is used extensively to manage errors and ensure robust operation. The `FlashcardLLMGenerator` class (`Memorix/Utils/FlashcardGenerator/FlashcardLLMGenerator.swift`, class `FlashcardLLMGenerator` at line 8) uses `throws` in methods like `generateFlashcards()` (line 30) and `load()` (line 140) to propagate errors that may occur during AI model loading or flashcard generation. The `MemorixApp` struct (`Memorix/MemorixApp.swift`, struct `MemorixApp` at line 6) uses a `do-catch` block (lines 12-15) to handle database initialisation errors gracefully. Exception handling ensures that errors are properly managed and reported, preventing crashes and allowing the application to recover from unexpected conditions.

### 5.1.1 Complex User-Defined Algorithms

Below is a table of complex user-defined algorithms within Memorix which carry out non-trivial tasks.

**TABLE FORMAT:**
**Column 1: Name | Column 2: Evidence of use**

• **`nextEaseFactor()`** | This method implements the core mathematical formula for adjusting the ease factor in the SM-2 spaced repetition algorithm. When a user reviews a flashcard, the ease factor is recalculated based on their performance, with higher quality scores increasing the factor and lower scores decreasing it. The calculation uses a non-linear formula that models how well the user remembers the material, ensuring that well-remembered cards are reviewed less frequently. Implemented in `SM2` class (`Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift`, method `nextEaseFactor()` at line 146).


• **`nextInterval()`** | This method calculates the next review interval for a flashcard, distinguishing between the learning phase (first few reviews) and the reviewing phase (established cards). For cards in the learning phase, fixed intervals are used to ensure frequent initial review. Once a card has been successfully reviewed multiple times, the interval grows exponentially based on the ease factor. This two-phase approach ensures that new material is reviewed frequently while well-mastered material is reviewed less often, optimising study time. Implemented in `SM2` class (`Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift`, method `nextInterval()` at line 162).

• **`updateProgressWithConnection()`** | This method handles the complex task of persisting SM-2 algorithm state to the database, including individual flashcard progress and aggregated set-level statistics. The method includes retry logic to handle transient database locking, attempting up to three times with delays between attempts. It also performs set-level aggregation, calculating total attempts, correct attempts, and average difficulty across all cards in a set. This ensures that both individual card progress and set-level statistics remain consistent even under concurrent access. Implemented in `SM2Scheduler` class (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`, method `updateProgressWithConnection()` at line 129).


• **`computeDepths()`** | This method implements a breadth-first search algorithm to calculate the depth of each node in the hierarchical folder structure. The algorithm initialises a queue with root nodes (folders with no parent) and processes nodes level-by-level, assigning each child node a depth one greater than its parent. This depth information is essential for ranking search results, as items closer to the root are typically more relevant. The BFS approach ensures that all nodes at a given depth are processed before moving to the next level, maintaining correct depth relationships even in complex hierarchies. Implemented in `SearchIndex` class (`Memorix/Search/SearchIndex.swift`, method `computeDepths(userId:)` at line 365).

• **`search()`** | This method implements a multi-factor heuristic search system that finds folders and flashcard sets based on user queries. The method tokenises the input query, performs case-insensitive matching against node names and keywords, and scores results using a combination of match type (exact, partial, keyword) and depth penalty. Results are then sorted by score, with higher-scoring items appearing first. This approach enables users to quickly find content even when they only remember partial names or keywords, while prioritising more relevant (shallower) matches. Implemented in `SearchIndex` class (`Memorix/Search/SearchIndex.swift`, method `search(query:)` at line 60).


• **`minimaxScore()`** | This method implements the minimax algorithm with alpha-beta pruning for optimal TicTacToe play. The algorithm recursively explores the game tree, evaluating all possible move sequences to a specified depth. Alpha-beta pruning eliminates branches that cannot improve the best move found so far, significantly reducing the search space. The method also uses transposition caching to store previously evaluated board positions, avoiding redundant calculations. For non-terminal positions at the depth limit, a heuristic evaluation function assesses the board state. This combination of techniques enables the AI to play optimally while maintaining reasonable performance. Implemented in `TTTAIEngine` class (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, method `minimaxScore(board:depth:alpha:beta:maximising:player:)` at line 137).


• **`selectMoveWithTemperature()`** | This method implements temperature-based softmax selection, which converts move scores into probabilities and samples from this distribution. Lower temperature values produce deterministic play (always choosing the best move), while higher temperatures introduce controlled randomness, enabling adaptive difficulty. The softmax function ensures that moves with similar scores have similar probabilities, while moves with very different scores have very different probabilities. This approach allows the AI to play at different difficulty levels while still making reasonable moves, providing a better user experience than purely random or purely optimal play. Implemented in `TTTAIEngine` class (`Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, method `selectMoveWithTemperature(moves:tau:)` at line 229).

• **`predictedSuccessProbability()`** | This method implements the Rasch model's logistic probability function, which predicts the probability that a user with a given ability level will correctly answer a question with a given difficulty. The function uses an exponential formula that models the relationship between ability, difficulty, and success probability. The probability is clamped to a range between 0.05 and 0.95 to prevent division by zero or infinite values in subsequent calculations. This mathematical model enables the Memory Ladder game mode to adapt difficulty based on the user's demonstrated ability, ensuring that questions are neither too easy nor too difficult. Implemented in `MemoryLadder` logic (`Memorix/Game Modes/Memory Ladder/Logic/MLBatchSelection.swift`, method `predictedSuccessProbability(theta:d:)` at line 271).

• **`updateUserTheta()`** | This method implements a gradient descent-like algorithm to estimate the user's ability parameter (theta) in the Rasch model. After each round of questions, the method calculates the difference between predicted and actual performance (signed errors) and adjusts theta accordingly. If the user performed better than predicted, theta increases; if worse, theta decreases. The learning rate controls how quickly theta adapts to new information. This iterative approach allows the system to continuously refine its estimate of the user's ability, enabling increasingly accurate difficulty adaptation over time. Implemented in `LadderSessionDao` class (`Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift`, method `updateUserTheta()` at line 1094).

• **`evaluateSingleLegacy()`** | This method implements a sophisticated multi-metric semantic similarity evaluation system that combines four different string similarity algorithms with weighted composition. The method calculates normalised edit distance (for typos), token Jaccard similarity (for word-level differences), trigram cosine similarity (for character-level patterns), and key phrase coverage (for conceptual completeness). These scores are combined using tuned weights, with adaptive adjustments for short answers. The method also includes safety checks for antonym swaps and negation traps, preventing false positives. This comprehensive approach enables accurate evaluation of user answers even when worded differently from stored answers. Implemented in `ManualEvaluator` class (`Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, method `evaluateSingleLegacy()` at line 446).


• **`levenshteinDistance()`** | This method implements the Levenshtein edit distance algorithm using dynamic programming with a 2D matrix. The algorithm calculates the minimum number of single-character edits (insertions, deletions, substitutions) required to transform one string into another. The dynamic programming approach builds up the solution by solving smaller subproblems, storing results in a matrix to avoid redundant calculations. This enables efficient calculation of edit distance even for longer strings, providing a measure of how similar two strings are despite minor differences in spelling or wording. Implemented in `ManualEvaluator` class (`Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, method `levenshteinDistance(_:_:)` at line 739).

• **`trigramCosineSimilarity()`** | This method implements character-level similarity calculation using trigrams (3-character sequences) and cosine similarity. The method builds frequency vectors for trigrams in both strings, then calculates the cosine of the angle between these vectors. This approach captures character-level patterns that might be missed by word-level or edit distance comparisons, making it particularly effective for detecting similarities in technical terms or when words are misspelled. The cosine similarity provides a normalised score between 0 and 1, making it comparable with other similarity metrics in the composite scoring system. Implemented in `ManualEvaluator` class (`Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, method `trigramCosineSimilarity(_:_:)` at line 808).

• **`calculateScore()`** | This method implements adaptive card selection by calculating a composite score for each flashcard based on three competing factors: urgency (how overdue the card is), difficulty gap (how close the card's difficulty is to the target), and stability (how well-mastered the card is). Each factor is normalised to ensure comparability, then combined using weighted composition. Cards with higher urgency, closer difficulty match, and lower stability receive higher scores. This multi-objective optimisation ensures that the system balances reviewing overdue cards, matching target difficulty, and prioritising less stable cards, maximising learning efficiency. Implemented in `AdaptiveCardSelector` struct (`Memorix/Game Modes/AdaptiveCardSelector.swift`, method `calculateScore()` at line 357).

• **`evaluate()`** | This method implements move evaluation for the Blocks game hint system using the Strategy pattern. Different evaluator classes provide different evaluation strategies: `LineClearingEvaluator` prioritises moves that complete rows or columns, `SpaceEfficiencyEvaluator` assesses space usage, and `FutureMovesEvaluator` considers remaining placement options. Each evaluator simulates placing a block and calculates a score based on its specific criteria. The hint system can combine multiple evaluators with different weights, allowing it to provide hints that balance different strategic considerations. This design enables new evaluation strategies to be added without modifying existing code. Implemented in `LineClearingEvaluator` class (`Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift`, method `evaluate(move:board:)`).

• **`persistGame()`** | This method implements ACID transaction management for persisting complete TicTacToe games, including session creation, game statistics, and all individual moves. The method begins a database transaction, performs multiple related operations, and only commits if all operations succeed. If any operation fails, a nested rollback function is called to ensure data consistency. This all-or-nothing approach prevents partial game data from being saved, which could leave the database in an inconsistent state. The transaction ensures that either the entire game is persisted correctly, or nothing is saved, maintaining data integrity even if the application crashes mid-operation. Implemented in `TTTSessionDAO` class (`Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift`, method `persistGame()` at line 361).


• **`persistRoundTransactionally()`** | This method implements a complex multi-table atomic transaction for Memory Ladder rounds, updating session statistics, inserting round data, inserting round items for each card, updating set progress, and updating user ability (theta) estimation. All of these operations must succeed together or fail together to maintain consistency. The method uses a nested rollback function that can be called from anywhere within the transaction to ensure proper cleanup on failure. This is the most complex transaction in the system, demonstrating sophisticated understanding of database transaction semantics and the importance of atomicity for maintaining data integrity. Implemented in `LadderSessionDao` class (`Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift`, method `persistRoundTransactionally()` at line 607).

• **`hash()`** | This method implements secure password hashing using SHA-256 with cryptographically secure salt generation. The method generates 16 random bytes using `SecRandomCopyBytes`, which provides cryptographically secure random numbers suitable for security applications. The salt is combined with the password, and the result is hashed using SHA-256. The salt and hash are then encoded (base64 for salt, hexadecimal for hash) and stored together. This approach prevents rainbow table attacks by ensuring that even identical passwords produce different hashes, and provides one-way hashing that makes it computationally infeasible to recover the original password. Implemented in `PasswordHash` struct (`Memorix/Utils/PasswordHash.swift`, method `hash(password:)` at line 11).


• **`calculateConsecutiveDays()`** | This method calculates the user's current streak by determining how many consecutive days they have completed study sessions. The method takes a set of active days (dates when sessions were completed) and iterates backwards from today, counting consecutive days until a gap is found. The algorithm handles timezone differences by normalising all dates to UTC start-of-day, ensuring consistent comparison regardless of when sessions were completed during the day. The method correctly handles edge cases such as multiple sessions per day (counted as one day) and gaps in activity (streak resets). This date arithmetic enables accurate streak tracking across multiple game modes. Implemented in `StreakTracker` class (`Memorix/Utils/StreakTracker.swift`, method `calculateConsecutiveDays(from:)` at line 119).

• **`parseSavedMarkup()`** | This method implements a state machine-based parser that converts markdown and HTML markup into `AttributedString` with proper formatting. The parser processes characters sequentially, maintaining state for current formatting (bold, italic, underline, highlight colour, etc.). The parser handles nested tags, escaped characters, HTML entities, and attribute extraction. When formatting tags are encountered, the current text buffer is flushed with the current formatting applied, then the formatting state is updated. This character-by-character approach enables accurate parsing of complex markup with nested tags and escaped characters, producing properly formatted text for display. Implemented in `MarkupParser` class (`Memorix/Utils/MarkupParser.swift`, method `parseSavedMarkup()` at line 19).

• **`gatherFacts()`** | This method efficiently gathers lightweight statistics from multiple session tables using SQL scalar functions. The method executes multiple SQL queries to collect session counts, accuracy metrics, volume metrics, and other facts needed for achievement evaluation. Each query uses parameterised statements and returns a single scalar value (count, average, maximum), avoiding the need for expensive joins or full table scans. The gathered facts are stored in an `AchievementFacts` struct, which is then passed to individual achievement evaluators. This approach enables efficient achievement checking without loading large amounts of data into memory. Implemented in `AchievementsService` class (`Memorix/Achievements/AchievementsService.swift`, method `gatherFacts()` at line 235).


• **`lockFolderRecursively()`** | This method implements recursive folder traversal to lock a folder and all its children (subfolders and sets) with the same password. The method uses `FileManager.enumerator` to traverse the folder hierarchy, finding all subfolders and sets within the target folder. Each discovered item is then locked in the database with the same password hash. This recursive approach ensures that locking a parent folder automatically protects all its contents, providing a convenient way to protect entire folder hierarchies without manually locking each item. The method handles edge cases such as hidden files and user settings files, which are skipped during traversal. Implemented in `ItemLockManager` struct (`Memorix/Utils/ItemLockManager.swift`, method `lockFolderRecursively()` at line 220).

• **`updateAverageResponseTime()`** | This method implements incremental running average calculation, updating the average session duration without storing all individual session times. The method uses the formula `new_avg = ((old_avg * old_count) + new_value) / (old_count + 1)`, which mathematically produces the same result as calculating the average from all values but requires only the current average and count to be stored. This approach is memory-efficient and enables real-time average updates without the overhead of maintaining a list of all session durations. The method handles the initial case (count = 0) separately and updates both the average and count atomically in the database. Implemented in `GameSessionTracker` class (`Memorix/Game Modes/GameSessionTracker.swift`, method `updateAverageResponseTime()` at line 68).

• **`rankSetsForUser()`** | This method ranks flashcard sets by aggregating urgency scores across all cards in each set. The method queries all progress records for the user, calculates an urgency score for each card based on its due date, and accumulates these scores by set using a dictionary. Cards without due dates receive maximum urgency to ensure they are reviewed, while future-due cards receive decreasing urgency based on days until due. The sets are then sorted by aggregated score using bubble sort, with set ID as a tie-breaker. This aggregation enables efficient set-level prioritisation, helping users identify which sets need the most attention. Implemented in `SM2Scheduler` class (`Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`, method `rankSetsForUser(userId:)` at line 393).

• **`scoreAndSelectCardsWithFallback()`** | This method implements a constrained optimisation workflow for Memory Ladder batch selection. It first scores each flashcard using a weighted combination of urgency, difficulty gap to target probability, stability, and novelty, then sorts cards by total score. If not enough cards fit the initial criteria, it progressively widens tolerance thresholds to include more candidates. Finally, it applies a global time-budget cap so the selected batch remains playable within the round limits. This staged fallback strategy keeps card selection adaptive while guaranteeing a usable batch size. Implemented in `MemoryLadder` logic (`Memorix/Game Modes/Memory Ladder/Logic/MLBatchSelection.swift`, method `scoreAndSelectCardsWithFallback(requestedCount:)` at line 389).

• **`extractKeywords()`** | This method builds a searchable keyword index for each flashcard set by tokenising the set name, terms, and definitions from JSON data, then deduplicating tokens before storing them as a normalised space-separated string. The approach improves search recall for partial queries and synonyms because the index includes vocabulary from card content, not only set titles. It also uses deterministic token cleaning rules (alphanumeric filtering and minimum token length) to reduce noise and improve ranking quality. Implemented in `SearchIndex` class (`Memorix/Search/SearchIndex.swift`, method `extractKeywords(fromSetAt:setName:)` at line 736, with tokenisation in `tokenize(_:)` at line 827).

• **`getPlacementHeatMapData()`** | This method reconstructs and aggregates spatial gameplay analytics for Blocks mode. Each saved session stores placement counts as JSON; the method deserialises each JSON payload, reconstructs per-session 10x10 heat maps, and then performs cell-by-cell accumulation into a combined matrix. This provides a compact way to persist sparse placement data while still producing full-grid analytics for trend analysis. Implemented in `BlocksSessionDAO` class (`Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift`, method `getPlacementHeatMapData(userId:setId:)` at line 1010) using `RecordBlockPlacements.fromJSON(_:)` (`Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift`, line 73) and `getHeatMapData()` (line 135).

• **`verifyUsername()`** | This method implements secure identity verification in the password-reset flow without relying on email. User input recovery codes are normalised, format-validated, and then checked against a salted one-way hash stored in the database. Only after hash verification succeeds does the flow permit password reset. This prevents account takeover from username-only knowledge and keeps recovery credentials non-reversible at rest. Implemented in `ForgotPasswordViewModel` (`Memorix/Views/Forgot Password/Logic/ForgotPassword.swift`, method `verifyUsername()` at line 19), using `PasswordHash.verify(password:stored:)` (`Memorix/Utils/PasswordHash.swift`, line 43) and user lookup in `DatabaseOperations.getUserByUsername(_:)` (`Memorix/Database/DatabaseManager.swift`, line 52).

### 5.1.2 Data Structures Used

Below is a table of data structures used within Memorix and their application.

**TABLE FORMAT:**
**Column 1: Data Structure | Column 2: Example/Evidence**

• **Relational Database** | The solution uses SQLite3 as a relational database with a normalised schema (3NF) containing multiple tables with foreign key relationships. The schema is defined in the `DatabaseManager` enum (`Memorix/Database/CreateDatabase.swift`, method `initialiseSchema(at:)` at line 177), which creates tables for users, folders, flashcard sets, flashcards, progress tracking, and session data for each game mode. Foreign key constraints with `ON DELETE CASCADE` and `ON DELETE SET NULL` ensure referential integrity, automatically maintaining consistency when records are deleted. This relational structure enables efficient querying of related data and supports complex operations such as aggregating progress across multiple flashcards.


• **Graph** | A graph data structure is implemented using database tables `search_nodes` and `search_edges` to represent the hierarchical folder structure. Nodes in the graph represent folders and flashcard sets, while edges represent parent-child relationships. This graph structure enables efficient traversal of the folder hierarchy using graph algorithms. The breadth-first search algorithm implemented in `SearchIndex.computeDepths(userId:)` (`Memorix/Search/SearchIndex.swift`, line 365) traverses this graph to calculate the depth of each node from root folders, which is essential for ranking search results by relevance.

• **Hash Table/Dictionary** | Hash tables (implemented as Swift dictionaries) are used extensively throughout the solution for efficient key-value lookups. The TicTacToe AI uses a transposition cache (`TTTAIEngine._transpositionCache`: `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 6) to store previously evaluated board positions, avoiding redundant calculations. The media cache uses separate dictionaries for images, audio, and video (`MediaCache.imageCache`, `audioCache`, `videoCache`: `Memorix/Utils/MediaCache.swift`, lines 8-10) to enable fast retrieval of cached media. The adaptive card selector uses a dictionary to store SM-2 snapshots keyed by flashcard ID (`[Int: SM2FlashcardData]`: `Memorix/Game Modes/AdaptiveCardSelector.swift`, line 56), and the BFS algorithm uses a dictionary to map node IDs to their depths (`[Int64: Int]`: `Memorix/Search/SearchIndex.swift`, line 387). These hash table implementations provide O(1) average-case lookup time, significantly improving performance.


• **Queue** | An array-based queue is implemented for breadth-first search traversal of the folder hierarchy graph. The queue is initialised with root nodes (folders with no parent) and processed level-by-level, ensuring that all nodes at depth `d` are processed before nodes at depth `d+1`. This level-order processing is essential for correct depth calculation, as each node's depth depends on its parent's depth. The queue implementation uses a Swift array with a moving index for dequeue operations, which avoids repeatedly shifting the array contents. Implemented in `SearchIndex.computeDepths(userId:)` (`Memorix/Search/SearchIndex.swift`, lines 381-439).


• **Set** | Set data structures are used for efficient membership testing and duplicate prevention. The streak calculation system uses a `Set<String>` to store active days (`Memorix/Utils/StreakTracker.swift`, line 71), ensuring that multiple sessions on the same day are counted only once. The semantic similarity evaluator uses sets to store unique tokens for Jaccard similarity calculation (`Set<String>`: `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, line 631), enabling efficient set intersection and union operations. The media cache uses a set to track which paths are currently being loaded (`Set<String>`: `Memorix/Utils/MediaCache.swift`, line 12), preventing duplicate loading operations. Sets provide O(1) average-case membership testing, making them ideal for these use cases.


• **Arrays/Lists** | Single-dimensional arrays are used extensively throughout the solution for storing ordered collections of items. The Quiz game mode uses arrays to store the question order (`[Flashcard]`: `Memorix/Game Modes/Quiz/Logic/QuizState.swift`, line 42), ensuring that questions are presented in a consistent sequence. The TicTacToe game persistence stores all moves in an array (`[TTTMove]`: `Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift`, method `persistGame()` at line 361), enabling replay and analysis. The TicTacToe AI also stores scored move options in an array of tuples (`[(position: TicTacToePosition, score: Double)]`: `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 63) before selection. Arrays provide efficient sequential access and are the natural choice for ordered collections where index-based access is needed.

• **Multi-Dimensional Arrays** | Two-dimensional arrays are used to represent game boards and matrices for algorithm calculations. The TicTacToe board is represented as a 2D array of cell states (`[[TicTacToeCellState]]`: `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, method `minimaxScore()` parameter at line 137), enabling efficient access to board positions using row and column indices. The Levenshtein distance algorithm uses a 2D matrix to store intermediate calculations (`Array(repeating: Array(repeating: 0, count: _columnCount + 1), count: _rowCount + 1)`: `Memorix/Utils/Semantic Similarity/ManualEvaluator.swift`, line 748), with each cell `[i][j]` representing the edit distance between the first `i` characters of one string and the first `j` characters of another. This matrix enables the dynamic programming approach to efficiently calculate edit distance.

• **Stack** | A stack data structure is used implicitly through recursive function calls, with the call stack managing the stack frames. The minimax algorithm uses recursion to explore the game tree (`TTTAIEngine.minimaxScore()`: `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 137), with each recursive call pushing a new frame onto the call stack. The recursive folder traversal in `ItemLockManager.lockFolderRecursively()` (`Memorix/Utils/ItemLockManager.swift`, line 220) also uses the call stack to manage the traversal state. While Swift's call stack has depth limits, these are sufficient for the typical use cases in this application (TicTacToe game trees are small, and folder hierarchies are typically shallow).

• **Tuples** | Value tuples are used to group related data without creating a formal struct or class. The TicTacToe AI uses tuples to pair positions with their scores (`(position: TicTacToePosition, score: Double)`: `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 63), enabling easy sorting and selection. The `terminalScore` helper returns a tuple containing both a boolean and a score (`(isTerminal: Bool, score: Double)`: `Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift`, line 282), allowing the method to return multiple related values. The set ranking algorithm uses tuples to store aggregated set scores (`(setId: Int, score: Double)`: `Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift`, line 393). Tuples provide a lightweight way to group related values without the overhead of creating a new type.

• **Result Types** | Swift's `Result` type is used for type-safe error handling, enabling methods to return either a success value or an error without using exceptions or optional values. The TicTacToe game persistence method returns `Result<(sessionId: Int64, gameId: Int64), TTTPersistenceError>` (`Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift`, method `persistGame()` return type at line 361), allowing callers to handle success and failure cases explicitly. The Blocks session completion method returns `Result<Int64, BlocksPersistenceError>` (`Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift`, method `completeSessionWithConnection()` return type at line 859), providing detailed error information when operations fail. This approach makes error handling explicit and prevents errors from being silently ignored, improving code reliability.

• **Sparse Grid Map (Dictionary-backed)** | Blocks placement analytics use a sparse dictionary representation where each occupied coordinate is keyed as `"row,col"` and mapped to a `PlacementData` struct containing counts and per-shape frequencies (`[String: PlacementData]`: `Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift`, line 8). This structure avoids storing a full matrix during gameplay, reducing memory use when only part of the board is active. It is later materialised into a 10x10 array only when heat-map output is needed.

• **Thread-safe Session Map** | Live session timing is stored in a dictionary keyed by `(userId, setId, mode)` as a composed string, with access protected by `NSLock` (`_activeSessions: [String: Date]`: `Memorix/Game Modes/GameSessionTracker.swift`, line 12; `_lock`: line 13). This combines O(1) average lookup/update performance with explicit synchronisation so concurrent starts/ends do not corrupt state.

• **Codable Token Structure** | Remembered-login state uses a dedicated `SimpleTokenData` struct (`Memorix/Utils/LoginPersistence.swift`, lines 256-260) serialised to JSON. The struct stores username, timestamp, and device fingerprint, enabling deterministic validation of token age and device binding before auto-login is accepted. This provides a clear, typed persistence model rather than loosely structured key-value storage.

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

Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (recursive state machine logic), complex mathematical/statistical processes (ease factor calculations, interval scheduling), and complex data model with multiple related entities (progress tracking, set-level aggregation).

Code location to paste from: Memorix/Spaced Repetition Algorithm/SpacedRepetition.swift (lines 116-200), Memorix/Spaced Repetition Algorithm/SM2Scheduler.swift (lines 129-560)
This code defines the spaced repetition data model used by the scheduler.
This code updates flashcard progress and schedules the next review date after a user response.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type A — Search Algorithm with BFS Graph Traversal**

What it does (1 sentence): Implements breadth-first search to calculate node depths in hierarchical folder structures, then uses multi-factor heuristic scoring (exact/partial/keyword matching with depth penalties) to rank search results by relevance.

Why it is Type A (1 sentence referencing Group A skills): Features complex data structures (graph with nodes and edges), complex standard algorithms (BFS traversal), and complex user-defined algorithms (multi-factor heuristic scoring system).

Code location to paste from: Memorix/Search/SearchIndex.swift (lines 365-440 for computeDepths, lines 60-292 for search method)
This code computes node depths using a breadth-first traversal so items can be penalised by folder depth.
This code tokenises the query and scores results using exact name, partial name, keyword matches, and a depth penalty.

Code (paste below):


[PASTE CODE SNIPPET HERE]

---

**Type A — TicTacToe AI with Minimax and Alpha-Beta Pruning**


What it does (1 sentence): Implements minimax algorithm with alpha-beta pruning for optimal TicTacToe play, using transposition caching to avoid redundant calculations and temperature-based softmax selection for adaptive difficulty.


Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (recursive minimax with pruning), complex data structures (hash tables for transposition cache), and complex mathematical/statistical processes (softmax probability distribution).

Code location to paste from: Memorix/Game Modes/TicTacToe/Logic/TTTAI.swift (lines 137-225 for minimaxScore, lines 229-279 for selectMoveWithTemperature)
This code evaluates board positions using minimax scoring to choose strong moves.
This code selects a move using temperature to control how random the choice feels.


Code (paste below):

[PASTE CODE SNIPPET HERE]

---


**Type A — Semantic Similarity Evaluation with Multi-Metric Scoring**

What it does (1 sentence): Combines four string similarity algorithms (Levenshtein edit distance, token Jaccard, trigram cosine, key phrase coverage) with weighted composition and adaptive thresholds to evaluate user answers against stored answers.


Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (dynamic programming for Levenshtein distance), complex mathematical/statistical processes (weighted composition, cosine similarity, probability distributions), and optimisation algorithms (multi-metric scoring system).

Code location to paste from: Memorix/Utils/Semantic Similarity/ManualEvaluator.swift (lines 446-551 for evaluateSingleLegacy, lines 739-804 for levenshteinDistance, lines 808-863 for trigramCosineSimilarity)
This code calculates the semantic similarity score by combining multiple text similarity metrics into one weighted result.
This code calculates edit similarity using a Levenshtein distance matrix.
This code calculates cosine similarity using trigram token vectors.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---


**Type A — Memory Ladder Rasch Model and Adaptive Difficulty**

What it does (1 sentence): Implements Rasch model (Item Response Theory) to predict success probability based on user ability and question difficulty, with gradient descent-like parameter estimation and time-adjusted difficulty calculations.

Why it is Type A (1 sentence referencing Group A skills): Features complex mathematical/statistical processes (Rasch model logistic probability functions, gradient descent parameter estimation), complex user-defined algorithms (adaptive difficulty selection), and statistical analysis (theta estimation, probability distributions).

Code location to paste from: Memorix/Game Modes/Memory Ladder/Logic/MLBatchSelection.swift (lines 271-291 for predictedSuccessProbability), Memorix/Game Modes/Memory Ladder/Logic/MLGameplay.swift (lines 502-525 for calculateTimeAdjustedDifficulty), Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift (lines 1094-1185 for updateUserTheta)
This code calculates the predicted probability of a correct answer using the user theta and the question difficulty.
This code adjusts difficulty using response time so fast correct answers increase difficulty more than slow ones.
This code updates the stored user theta value after a round using the recorded performance.


Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type A — Blocks Hint System with Strategy Pattern**


What it does (1 sentence): Implements hint system using Strategy pattern with multiple evaluators (line clearing, space efficiency, future moves) that simulate block placements and calculate composite scores using weighted composition.


Why it is Type A (1 sentence referencing Group A skills): Features complex user-defined algorithms (move evaluation with simulation), complex data structures (board state representation), and optimisation algorithms (composite scoring with weighted factors).


Code location to paste from: Memorix/Game Modes/Blocks/Logic/BlocksHintSystem.swift (lines 35-59 for LineClearingEvaluator, lines 135-252 for HintEngine)
This code scores candidate moves based on how many lines they would clear.
This code combines evaluator scores to recommend the best move as a hint.

Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type A — ACID Transaction Management**

What it does (1 sentence): Implements atomic multi-table database transactions with rollback functions ensuring data consistency across session creation, game statistics, and individual moves.

Why it is Type A (1 sentence referencing Group A skills): Features complex data model with multiple related entities (multi-table relationships), complex file organisation and access (transaction management), and complex validation (atomicity guarantees).

Code location to paste from: Memorix/Game Modes/TicTacToe/Logic/TTTSessionDAO.swift (lines 361-646 for persistGame), Memorix/Game Modes/Memory Ladder/Logic/MLSessionDAO.swift (lines 607-1084 for persistRoundTransactionally)
This code persists a full TicTacToe game in one transaction, including session updates and move outcomes.
This code persists a full memory ladder round in one transaction, preventing partial round data from being written.


Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type A — Graph Data Structure Implementation**

What it does (1 sentence): Implements graph data structure using database tables (search_nodes, search_edges) to represent hierarchical folder relationships, with depth maps for BFS traversal and adjacency relationships.


Why it is Type A (1 sentence referencing Group A skills): Features complex data structures (graph with nodes and edges), complex data model with multiple related entities (hierarchical relationships), and complex file organisation and access (graph-based search index).


Code location to paste from: Memorix/Database/CreateDatabase.swift (lines 195-226 for table creation), Memorix/Search/SearchIndex.swift (lines 365-440 for computeDepths)
This code creates the main tables used by the relational database schema.
This code computes node depths in the search graph so results can be ranked using a depth penalty.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

### Type B Evidence (Medium Complexity)

**Type B — Adaptive Card Selection Algorithm**

What it does (1 sentence): Calculates composite scores for flashcards based on urgency, difficulty gap, and stability factors, using weighted composition to balance competing objectives.

Why it is Type B (1 sentence referencing Group B skills): Features simple user-defined algorithms (score calculation with weighted factors) and simple mathematical/statistical processes (normalisation and weighted averages).

Code location to paste from: Memorix/Game Modes/AdaptiveCardSelector.swift (lines 4-376)
This code shows adaptive card selection that prioritises cards using urgency, difficulty targeting, and stability measures.

Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type B — Database Schema and Table Creation**

What it does (1 sentence): Manages database initialisation, schema creation with foreign key constraints, connection handling, and ensures database exists before operations.

Why it is Type B (1 sentence referencing Group B skills): Features simple data model with related entities (foreign key relationships) and simple file organisation and access (database connection management).

Code location to paste from: Memorix/Database/CreateDatabase.swift (lines 177-651 for initialiseSchema)
This code shows the database initialisation logic that creates all required tables and constraints.

Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type B — Session DAOs for Game Modes**

What it does (1 sentence): Implements data access objects for each game mode to handle session persistence, game state storage, and database operations.

Why it is Type B (1 sentence referencing Group B skills): Features simple data model with related entities (session tables) and simple file organisation and access (CRUD operations with parameterised queries).

Code location to paste from: Memorix/Game Modes/Quiz/Logic/QuizSessionDAO.swift (lines 1-424), Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift (lines 1-1518), Memorix/Game Modes/Flashcard Review/Logic/FRSessionDAO.swift (lines 1-426)
This code saves quiz sessions and per-session metrics into the database.
This code saves blocks sessions and session metrics into the database, including placement heat maps.
This code saves flashcard review sessions and per-card outcomes into the database.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---


**Type B — Quiz State Management**

What it does (1 sentence): Manages quiz session state, question order, and scoring logic within dedicated logic files.

Why it is Type B (1 sentence referencing Group B skills): Features simple data structures (arrays, dictionaries for state) and simple user-defined algorithms (state transitions and score updates).

Code location to paste from: Memorix/Game Modes/Quiz/Logic/QuizState.swift (lines 7-78)
This code manages quiz state, question selection, and scoring during a session.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---



**Type B — Set Persistence and File Management**


What it does (1 sentence): Manages JSON file storage for flashcard sets with directory organisation, and synchronises file system changes with database metadata.

Why it is Type B (1 sentence referencing Group B skills): Features simple file organisation and access (JSON file operations) and simple data model (file path tracking).

Code location to paste from: Memorix/Utils/SetPersistence.swift (lines 1-1317)
This code shows how sets and flashcards are saved to JSON and synchronised with the relational database.

Code (paste below):


[PASTE CODE SNIPPET HERE]


---

**Type B — Streak Calculation**

What it does (1 sentence): Calculates consecutive days with completed sessions across all game modes using date arithmetic and Set-based active day collection.


Why it is Type B (1 sentence referencing Group B skills): Features simple data structures (Set for active days) and simple mathematical/statistical processes (date arithmetic, consecutive day counting).


Code location to paste from: Memorix/Utils/StreakTracker.swift (lines 1-198)
This code shows how session completion dates are aggregated to compute daily streaks across multiple game modes.


Code (paste below):


[PASTE CODE SNIPPET HERE]

---

**Type B — Markup Parser**

What it does (1 sentence): Converts markdown and HTML markup into AttributedString with proper formatting using a state machine-based parser.

Why it is Type B (1 sentence referencing Group B skills): Features simple user-defined algorithms (character-by-character parsing) and simple data structures (state tracking with variables).

Code location to paste from: Memorix/Utils/MarkupParser.swift (lines 19-641)
This code shows the markup parsing used to convert saved formatting into attributed strings for display.


Code (paste below):

[PASTE CODE SNIPPET HERE]


---

**Type B — Secure Password Recovery with Hashed Recovery Code**

What it does (1 sentence): Implements password recovery by generating a one-time 9-digit recovery code at account creation, storing only its salted hash, and requiring hash-verified recovery-code input before allowing a password reset.

Why it is Type B (1 sentence referencing Group B skills): Features simple validation (input normalisation and format checks), simple data model with related entities (users table recovery hash field), and simple file organisation and access (coordinated read/update database operations).

Code location to paste from: Memorix/Views/Create Account/Logic/CreateAccount.swift (lines 123-130 and 186-230), Memorix/Views/Forgot Password/Logic/ForgotPassword.swift (lines 19-67 and 97-160), Memorix/Utils/PasswordHash.swift (lines 11-79), Memorix/Database/DatabaseManager.swift (lines 7-157)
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

Code location to paste from: Memorix/Game Modes/Blocks/Logic/BlocksAnalytics.swift (lines 5-185), Memorix/Game Modes/Blocks/Logic/BlocksSessionDAO.swift (lines 1010-1112)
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

What it does (1 sentence): Defines session models for each game mode (QuizSession, BlocksSession, LadderSession) to track game state and statistics.


Why it is Type C (1 sentence referencing Group C skills): Features simple data structures (structs with basic properties) and simple data model (flat session records).


Code location to paste from: Memorix/Game Modes/Quiz/Logic/QuizModels.swift (lines 4-51), Memorix/Game Modes/Memory Ladder/Logic/MLModels.swift (lines 169-226)
This code defines quiz model types that store per-session metrics used in analytics.
This code defines memory ladder model types that store per-round metrics used in analytics.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type C — Basic CRUD Operations**

What it does (1 sentence): Demonstrates create, read, update, delete operations for flashcard sets and flashcards using parameterised queries.

Why it is Type C (1 sentence referencing Group C skills): Features simple file handling (basic database operations) and simple calculations (CRUD operations).

Code location to paste from: Memorix/Database/DatabaseManager.swift (lines 187-274 for createFlashcardSet, getFlashcardSets)
This code shows how flashcard sets are created and loaded from the database as part of normal app navigation and saving.

Code (paste below):


[PASTE CODE SNIPPET HERE]

---

**Type C — Remembered Login Token Validation**

What it does (1 sentence): Persists a simple login token to JSON and validates both expiry time and device id before restoring remembered login state.

Why it is Type C (1 sentence referencing Group C skills): Features simple file handling (JSON encode/decode to local storage) and basic validation (timestamp and device-id checks).

Code location to paste from: Memorix/Utils/LoginPersistence.swift (lines 46-260)
This code writes and reloads remembered-login token data from disk.
This code validates token freshness and device match before allowing automatic remembered login.

Code (paste below):

[PASTE CODE SNIPPET HERE]

---

**Type C — Basic Validation**

What it does (1 sentence): Implements input validation for usernames, passwords, and user inputs with basic constraint checking.


Why it is Type C (1 sentence referencing Group C skills): Features basic validation (simple constraint checking) and simple calculations (validation rules).

Code location to paste from: Memorix/Utils/PasswordValidation.swift (lines 51-161)
This code shows password strength checks that enforce minimum security rules when locking sets.


Code (paste below):

[PASTE CODE SNIPPET HERE]
