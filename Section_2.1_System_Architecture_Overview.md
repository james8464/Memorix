# 2.1 System Architecture Overview

## 2.1.1 System Context Diagram

Memorix operates as a standalone macOS application that manages its own data storage and user authentication. The system exists within the macOS environment, utilising SwiftUI for the user interface and SQLite for persistent data management. External to the system boundary are the user, who provides input through keyboard and mouse interactions, and the macOS file system, which stores both the application database and user-specific flashcard set files in JSON format.

The primary inputs to the system are user actions—such as creating accounts, logging in, creating and editing flashcard sets, and engaging with various game modes—along with flashcard content stored in JSON files. The system outputs visual feedback through the SwiftUI interface, updates to the SQLite database tracking user progress and achievements, and modifications to the JSON files that represent flashcard sets. No external APIs or network services are required; all functionality is self-contained within the application.

## 2.1.2 Data Flow Narrative

When a user launches Memorix, the application initialises the database if it does not already exist and checks for a remembered login session. If a valid session is found, the user is taken directly to the home screen; otherwise, they are presented with the welcome screen. Upon authentication, the username is stored in UserSession, which acts as a central reference point for identifying the current user throughout the application.

User interactions flow through a clear sequence: input is captured by SwiftUI views, which then delegate to appropriate business logic components. For example, when a user creates a new flashcard set, the view calls SetPersistence functions that both create a JSON file in the user's folder and insert a corresponding record in the database. When a user practices flashcards, the game mode components load cards from the JSON file, track performance through the session, and update progress in the database via the SM2Scheduler, which calculates the next review date based on the spaced repetition algorithm.

Data flows bidirectionally between the interface and storage layers. The database maintains user accounts, flashcard set metadata, individual card progress, and aggregated statistics. JSON files store the actual flashcard content (terms and definitions), allowing for easy import and export while keeping the database focused on progress tracking. When a user reviews a flashcard, the system reads the card content from the JSON file, records the user's performance in the database, and updates both individual card progress and set-level aggregated statistics. This dual-storage approach ensures that content remains portable while progress data is efficiently queryable.

## 2.1.3 System Architecture Explanation

The architecture is organised into distinct layers that separate concerns and promote maintainability. At the presentation layer, SwiftUI views handle all user interface rendering and interaction. ContentView serves as the root coordinator, managing navigation between major screens (welcome, login, home) and routing to specific sections within the home view. Each game mode—Quiz, Blocks, TicTacToe, Memory Ladder, and Flashcard Review—has its own view hierarchy that presents the game interface and manages local state during gameplay.

The business logic layer contains the core functionality of the application. Game mode components (such as QuizLogic, BlocksLogic, and TicTacToeAI) implement the rules and mechanics of each learning activity. The spaced repetition system, implemented through SM2Scheduler and the underlying SM2 algorithm, calculates review intervals and updates card difficulty based on user performance. GameSessionTracker monitors session duration and updates aggregated statistics, while AchievementsService evaluates user progress against achievement criteria and unlocks rewards accordingly.

State management is handled through a combination of SwiftUI's @State and @ObservedObject properties, along with singleton managers for shared state. UserSession maintains the current username, LoginPersistenceManager handles "remember me" functionality, and UserSettingsManager manages application preferences. This approach ensures that state is accessible where needed while maintaining clear ownership and preventing unintended side effects.

The data access layer provides a clean interface between business logic and storage. DatabaseManager handles database initialisation and connection management, while DatabaseOperations centralises common database queries such as user authentication and flashcard set management. SetPersistence coordinates between the file system and database, ensuring that JSON files and database records remain synchronised. Each game mode has its own Session DAO (Data Access Object) that persists session-specific data, such as quiz results or blocks high scores, to the database.

Storage is implemented through two complementary systems: SQLite for structured, queryable data and the file system for flashcard content. The database stores user accounts, set metadata, progress tracking, and session history, enabling efficient queries for statistics and due card calculations. JSON files store flashcard content in a human-readable format, making it easy for users to edit sets externally or import content from other applications. This separation allows the system to leverage the strengths of each storage mechanism—the database for complex queries and the file system for content portability.

## 2.1.4 Design Philosophy

The architecture emphasises modularity, scalability, and data integrity. Each major component operates independently, communicating through well-defined interfaces. Game modes are self-contained modules that share common infrastructure (database access, session tracking) without depending on each other's implementation details. This modular design makes it straightforward to add new game modes or modify existing ones without affecting the rest of the system.

Scalability is addressed through efficient data structures and query patterns. The database uses foreign key relationships to maintain referential integrity, and aggregated statistics are stored in the set_progress table to avoid expensive calculations during queries. The spaced repetition algorithm operates on individual cards, but progress updates are batched where possible to minimise database operations. File operations are kept lightweight, with JSON parsing only occurring when sets are loaded into memory.

Encapsulation is maintained through clear separation of responsibilities. Views handle presentation, business logic components handle computation and rules, and data access components handle persistence. This separation makes the codebase easier to understand, test, and maintain. For example, the SM2Scheduler can be tested independently of the views that use it, and changes to the database schema can be isolated to the data access layer.

Data integrity is ensured through multiple mechanisms. Database transactions are used for operations that modify multiple related records, such as when syncing flashcards between JSON files and the database. Foreign key constraints prevent orphaned records, and the system validates user input before persisting data. The dual-storage approach (JSON files and database) requires careful synchronisation, which is handled by SetPersistence functions that ensure both representations remain consistent.

This architectural approach makes future maintenance and extension straightforward. New features can be added by creating new modules that follow the established patterns, and modifications to existing functionality are localised to specific components. The clear separation of concerns means that developers can work on different parts of the system without creating conflicts, and the modular structure supports both incremental improvements and larger feature additions.

The following section examines the modular structure of the system in greater detail, exploring how individual components are organised and how they interact to deliver the application's functionality.

