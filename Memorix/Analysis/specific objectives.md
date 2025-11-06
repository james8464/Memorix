# Memorix - Specific Objectives

## 1. User Authentication & Account Management

### a. Account Creation
- **Username and Password Creation**
  - Allow users to create accounts using a unique username and password
  - Enforce username validation rules:
    - Minimum 3 characters in length
    - Cannot contain spaces, tabs, or newlines
    - Must be unique (not already taken)
  - Enforce password validation rules:
    - Password strength validation (via PasswordValidator)
    - Password hashing using secure hashing algorithms (via PasswordHash)
    - Passwords stored securely in database

- **Account Verification**
  - Ensure username availability check before account creation
  - Display appropriate error messages for validation failures
  - Validate all required fields are filled out before submission

### b. Login System
- **Authentication**
  - Allow users to log into their account using username and password
  - Password verification against stored hash
  - Display suitable error messages if login credentials are incorrect
  - Session management via UserSession class
  - Login persistence via LoginPersistenceManager (remember me functionality)

- **Password Recovery**
  - "Forgot Password" button on login screen
  - Password reset functionality (ForgotPasswordView)
  - Reset flow with validation

### c. Account Management
- **Username Management**
  - Allow users to change their username
  - Validation for new username (uniqueness, format)
  - Update all database references when username changes

- **Password Management**
  - Allow users to change their password
  - Current password verification required
  - New password strength validation
  - Secure password update in database

- **Profile Picture Management**
  - Allow users to upload a profile picture
  - Allow users to change their profile picture
  - Image storage and retrieval
  - Profile picture display in settings and throughout app

- **Theme Customization**
  - Allow users to switch between light and dark themes
  - Option to match system appearance
  - Theme persistence across sessions

- **Account Deletion**
  - Allow users to delete their account
  - Confirmation dialog before deletion
  - Cascade deletion of all user data from database
  - Cleanup of user's file system data

- **Logout Functionality**
  - Allow users to log out of their account
  - Clear session state and remembered login
  - Return to welcome screen

## 2. Flashcard Management

### a. Creating Flashcards

#### i. Manual Creation
- **Term Entry**
  - Allow users to manually enter terms
  - Rich text editing support with markup syntax
  - Formatting options:
    - Bold text (`**text**`)
    - Italic text (`*text*`)
    - Underline
    - Strikethrough
    - Highlighting (with color selection)
    - Text color changes
    - Subscript and superscript
  - Real-time markup preview
  - Auto-save draft functionality

- **Definition Entry**
  - Allow users to manually enter definitions
  - Same rich text formatting support as terms
  - Multi-line support
  - AttributedString rendering for formatted text

- **Media Attachment**
  - Allow users to attach media to flashcards
  - Support for:
    - Images (JPEG, PNG, etc.)
    - Audio clips
    - Video clips
  - Media can be attached to either term or definition side
  - Media storage via MediaStore
  - Automatic cleanup of unused media
  - Media preview in card editor

#### ii. Importing Flashcards
- **Text-based Import**
  - Allow users to copy/paste notes into a text box
  - Allow users to specify separator for term/definition distinction (e.g., tab, comma, pipe)
  - Allow users to specify separator for different cards (e.g., newline, double newline)
  - Parsing via ImportCardsParser
  - Preview of parsed cards before import
  - Validation of imported content

- **File-based Import**
  - Support for importing flashcard sets from JSON files
  - Automatic parsing of various JSON formats
  - Support for alternative key names (term/front/question/prompt, definition/back/answer/response)
  - Batch import of multiple cards

**Note:** Automatic generation from PDF/DOCX files and ML-based extraction are planned but not yet fully implemented.

### b. Organization System

#### i. Navigation Interface
- **Column Browser Interface**
  - Multi-column hierarchical file browser
  - Root-level folder display (username)
  - Navigate through folder hierarchy by selecting folders
  - Path bar showing current location
  - Resizable columns
  - Detail pane showing selected item information
  - Column navigation with horizontal scrolling

#### ii. Folder Management
- **Creating Folders**
  - Allow users to create folders
  - Allow users to create sub-folders (nested hierarchy)
  - Unlimited nesting depth supported
  - Folder names stored in database (folders table)

- **Name Validation**
  - Validate flashcard set names
  - Validate folder names
  - Prevent invalid characters
  - Enforce uniqueness within parent folder

- **Saving in Folders**
  - Allow users to save flashcard sets in folders
  - Support for saving sets at root level
  - Folder selection UI when saving new sets
  - Automatic folder structure creation

- **Password Protection**
  - Allow users to password-protect folders
  - Allow users to password-protect flashcard sets
  - Password hashing via ItemLockManager
  - Password prompt when accessing locked items
  - Lock/unlock functionality
  - Locked items tracked in database (locked_items table)

- **Duplication**
  - Allow users to duplicate folders
  - Allow users to duplicate flashcard sets
  - Preserve all folder contents when duplicating
  - Automatic naming with suffix (Copy, Copy 2, etc.)

- **Copy/Paste**
  - Allow users to copy folders
  - Allow users to copy flashcard sets
  - Paste functionality with folder navigation
  - Clipboard management via Clipboard utility

- **Moving Items**
  - Allow users to move items between hierarchy levels
  - Move functionality via Move utility
  - Update database references when moving
  - Update file system structure when moving

- **Renaming**
  - Allow users to rename flashcard sets
  - Allow users to rename folders
  - Validation of new names
  - Update file system and database references
  - Cascade update to all child items when renaming folders

#### iii. Search Functionality
- **Search Interface**
  - Unified search bar in All Decks view
  - App-wide search bar (AppSearchBar)
  - Real-time search results
  - Search index maintenance (SearchIndex)

- **Search Capabilities**
  - Allow users to search for flashcard sets
  - Allow users to search for folders
  - Keyword-based search
  - Graph-based search index (search_nodes, search_edges tables)
  - Navigation to search results
  - Highlighting of matching items
  - SearchNavigationCoordinator for pending hits

### c. Flashcard Editing
- **Individual Card Editing**
  - Allow users to edit individual terms
  - Allow users to edit individual definitions
  - Preserve formatting during editing
  - Media attachment editing
  - Save changes to JSON file
  - Database synchronization

- **Deletion**
  - Allow users to delete a singular flashcard within a set
  - Allow users to select multiple flashcards to delete at once
  - Allow users to delete a flashcard set
  - Allow users to delete a folder
  - Confirmation dialogs before deletion
  - Cascade deletion of all contents when deleting folders or sets
  - Remove from JSON file and database
  - Cleanup of associated media if unused
  - Comprehensive cleanup of file system and database

### d. Sharing & Exporting
- **Sharing**
  - Allow users to share flashcard sets
  - macOS sharing services integration (NSSharingServicePicker)
  - Share via various methods (AirDrop, Messages, Mail, etc.)
  - Share file URL to recipient

- **Exporting**
  - Allow users to export flashcard sets as JSON files
  - File save dialog (NSSavePanel)
  - Custom filename selection
  - Preserve all formatting and media references
  - Export to user-selected location

**Note:** Printing support is planned but not fully implemented.

## 3. Study Modes

### a. Flashcard Review Mode

#### i. Display & Interaction
- **Card Display**
  - Display flashcards one at a time
  - Show either term or definition side initially
  - AttributedString rendering for formatted text
  - Media display (images, audio, video)
  - Card flip animation
  - Smooth transitions between cards

- **Card Flipping**
  - Allow users to click on the card to switch between term and definition
  - Tap/click gesture detection
  - Smooth flip animation
  - Visual indicator of which side is showing

- **Card Navigation**
  - Next/Previous card buttons
  - Swipe gestures for navigation (drag offset tracking)
  - Progress indicator showing current position
  - Jump to any card in the set

- **Shuffling**
  - Allow users to shuffle cards before reviewing
  - Shuffle option in review settings
  - Randomized card order
  - Persist shuffle state during session

#### ii. Progress Tracking
- **Card Evaluation**
  - Allow users to mark each card performance level
  - Score selection system:
    - Perfect (5) - Recalled easily
    - Good (4) - Recalled as expected
    - Hard (3) - Recalled but difficult
    - Near Miss (2) - Not recalled, felt familiar
    - Blackout (1) - Not recalled at all
  - Score buttons with visual feedback
  - Automatic progression after scoring

- **Session Tracking**
  - Track session start/end times
  - Track duration of each question
  - Track total cards reviewed
  - Track correct/incorrect counts
  - Store in flashcard_review_sessions table
  - Session summary display at end

- **Spaced Repetition Integration**
  - Automatic scheduling based on performance using SM-2 algorithm
  - Calculate next review date for each card
  - Update ease factor based on score
  - Update interval days based on streak
  - Store progress in flashcard_progress table
  - Calculate cards due today
  - Schedule cards for tomorrow if reviewed today

### b. Quiz Mode

#### i. Configuration
- **Options Sheet**
  - Shuffle questions toggle
  - Include Term-to-Definition toggle
  - Include Definition-to-Term toggle
  - Allow typed answers toggle
  - Allow multiple choice toggle
  - Question count selector (user-specified or all)

#### ii. Question Generation
- **Multiple-Choice Questions**
  - Generate multiple-choice questions from flashcard set
  - Four possible answers per question
  - One correct answer, three distractors
  - Distractors selected from other cards in set
  - Question directions (Term to Definition or Definition to Term)
  - Configurable question directions

- **Typed Answer Questions**
  - Generate questions requiring typed answers
  - User types answer in text field
  - Semantic similarity evaluation (AnswerEvaluator)
  - Configurable: allow or disallow typed answers

#### iii. Question Display & Interaction
- **Single Question Display**
  - Display one question at a time
  - Show question prompt (term or definition)
  - Show answer options (for multiple choice)
  - Show text input (for typed answers)
  - Progress indicator
  - Question number display

- **Answer Selection**
  - Multiple choice: click on answer option to select
  - Typed answer: text input field with submit button or Enter key
  - Visual feedback on selection
  - Disable interaction after selection
  - Highlight correct/incorrect answers

#### iv. Feedback & Scoring
- **Immediate Feedback**
  - Provide immediate feedback on answer correctness
  - Visual indicators (green for correct, red for incorrect)
  - Sound effects (correct/incorrect sounds)
  - Show correct answer if wrong
  - "Almost" detection for partial credit (semantic similarity)
  - Allow user to accept/reject "almost" answers

- **Score Tracking**
  - Track user's score during quiz
  - Correct answers increment score
  - Incorrect answers tracked
  - Accuracy calculation
  - Time per question tracking

#### v. Results & Storage
- **Final Score Display**
  - Display user's final score at end of quiz
  - Show total questions
  - Show correct/incorrect counts
  - Show accuracy percentage
  - Show time taken
  - Summary statistics

- **Session Recording**
  - Store quiz session in quiz_sessions table
  - Record start/end times, duration, total questions, correct answers
  - Record mode (multiple_choice or typed)
  - Record almost accepted count and typed answers count
  - Link to user and flashcard set

### c. Blocks Game

#### i. Game Setup
- **Grid Initialization**
  - Display empty 10x10 grid
  - Grid cells with visual styling
  - Board background and cell colors
  - Grid state management

- **Score Initialization**
  - Initialize player's score as zero
  - Score display
  - Score persistence during session

#### ii. Piece Management
- **Starting Pieces**
  - User is given three pieces at start
  - Pieces displayed in holder area
  - Visual representation of piece shapes
  - Unique colors per piece

- **Piece Generation**
  - Generate random block shapes
  - Ensure unique colors across pieces
  - Standard Tetris-like pieces (various shapes)
  - Pieces generated when all are placed

#### iii. Gameplay
- **Piece Placement**
  - Allow users to drag each piece onto the board
  - Drag gesture handling
  - Visual feedback during drag
  - Placement validation
  - Snap to grid

- **Question System**
  - Present question when all pieces are placed
  - Question popup modal
  - Random flashcard selection from set
  - Show term (question) to user
  - Typed answer questions (primary mode)
  - Answer evaluation via semantic similarity

- **Answer Evaluation**
  - Evaluate typed answer using AnswerEvaluator
  - Semantic similarity scoring
  - Three-tier decision (Correct/Almost/Incorrect)
  - Blocking modal for "almost" answers (user can accept/reject)
  - Immediate feedback on answer correctness
  - Sound effects and visual indicators

#### iv. Scoring System
- **Incorrect Answer Penalty**
  - Deduct 10 points from score if answer incorrect
  - Score cannot go below zero
  - Visual feedback on score change

- **Correct Answer Reward**
  - Give player three new pieces if answer correct
  - Continue gameplay
  - Generate new pieces automatically

- **Row Clearing Bonus**
  - Clearing a row gives user 10 points
  - Automatic row detection
  - Row clearing animation
  - Multiple rows cleared simultaneously

- **Board Clearing Bonus**
  - Clearing the entire board gives user 100 points
  - Board state checking
  - Special achievement


#### v. Hint System
- **Hint Features**
  - Three hints available per game
  - Hint button/indicator and count display
  - Generate contextual hints for current question
  - Hint suggestion system (BlocksHintSystem)
  - Various hint types (first letter, word count, etc.)
  - Show hint in popup or overlay with animation
  - Hint usage tracking

#### vi. Game End
- **End Conditions**
  - User can quit game at any time
  - End game if no positions available for pieces
  - Check for valid placements

- **End Display**
  - Display user's final score when game ends
  - Summary statistics (total score, blocks placed, lines cleared, questions answered, accuracy)
  - High score indicator
  - Return to main menu option

- **Session Tracking**
  - Store blocks session in blocks_sessions table
  - Record start/end times, final score, blocks placed, lines cleared
  - Record hints used, questions answered (total and correct)
  - Record placement data (JSON)
  - Link to user and flashcard set
  - High score tracking

### d. Memory Ladder Game

#### i. Level System
- **Level Progression**
  - Multiple levels (rungs) in ladder
  - Each level has specific requirements
  - Level data structure (LadderLevel)
  - Level parameters (cards per batch, time limit, target accuracy, promotion/demotion criteria)
  - Predefined level configurations
  - Level-specific scoring weights and time budgets

#### ii. Card Batch System
- **Batch Generation**
  - Generate batch of cards for current level
  - Card selection algorithm
  - Adaptive difficulty selection
  - Item Response Theory (IRT) integration

- **Batch Ordering**
  - Order cards by priority
  - Consider urgency (due date), difficulty gap, stability, novelty
  - Scoring weights for each factor

#### iii. Question Display
- **Card Display**
  - Show flashcard term or definition
  - Timer countdown per card
  - Response time tracking
  - Visual timer indicator

- **Answer Input**
  - Multiple choice questions
  - Four answer options
  - Selected answer highlighting
  - Answer submission

#### iv. Scoring and Evaluation
- **Response Evaluation**
  - Track correctness of each answer
  - Track response time
  - Track difficulty estimation
  - SM-2 quality score calculation

- **Round Scoring**
  - Calculate round score based on accuracy, response time, consistency
  - Round result determination:
    - Promote (advance level)
    - Demote (lower level)
    - Hold (same level)

#### v. Progression
- **Level Advancement**
  - Promote to next level if criteria met
  - Update current level
  - Load new batch for next level

- **Level Demotion**
  - Demote to previous level if criteria not met
  - Continue with easier batch

- **Level Holding**
  - Stay at same level if performance is borderline
  - Retry with similar difficulty

#### vi. IRT Calibration
- **User Theta Estimation**
  - Estimate user ability (theta parameter)
  - Stored in set_progress.user_theta
  - Updated based on performance

- **Card Difficulty Estimation**
  - Estimate difficulty for each flashcard
  - Stored in flashcard_progress.avg_difficulty
  - Updated based on response patterns

#### vii. Session Management
- **Session Tracking**
  - Store ladder sessions in ladder_sessions table
  - Store rounds in ladder_rounds table
  - Store round items in ladder_round_items table
  - Track total rounds, highest level reached, total score
  - Track accuracy per round and response times

- **Background Handling**
  - Pause game when app backgrounded
  - Resume when app foregrounded
  - Preserve game state

#### viii. Game End
- **End Conditions**
  - User quits game
  - User completes all levels
  - Time budget exhausted

- **End Display**
  - Show final score
  - Show highest level reached
  - Show total rounds completed
  - Show overall accuracy
  - Summary statistics

### e. Tic-Tac-Toe Game

#### i. Game Mode Selection
- **Player vs Player**
  - Allow users to choose player vs player mode
  - Two human players alternate turns
  - Player X and Player O designation

- **Player vs Computer**
  - Allow users to choose player vs computer mode
  - Human plays as X, computer as O
  - Adaptive AI difficulty
  - AI depth and temperature parameters

#### ii. Board Setup
- **Grid Generation**
  - Generate 3x3 grid
  - Empty cells initially
  - Visual board representation
  - Cell state management

#### iii. Move System
- **Move Requirement**
  - User must answer flashcard question correctly to make move
  - Question popup before move
  - Answer evaluation (semantic similarity)
  - Move enabled only after correct answer

- **Move Execution**
  - Click on empty cell to place mark
  - Visual feedback on placement
  - Sound effect on move
  - Switch to next player

#### iv. AI System
- **Adaptive Difficulty**
  - AI depth adjustment based on performance
  - Temperature (tau) parameter for randomness
  - Stronger AI for better players
  - Weaker AI for struggling players

- **AI Algorithm**
  - Minimax with alpha-beta pruning
  - Best move calculation
  - Win/block/center/corner/edge strategy

- **AI Move Execution**
  - Automatic AI move after human move
  - Delay for natural feel
  - Visual indication of AI thinking

#### v. Win Detection
- **Win Condition Checking**
  - Detect three marks in a row (horizontally, vertically, diagonally)
  - Win highlighting animation
  - Winner announcement

#### vi. Game End
- **End Detection**
  - Game ends when three in a row (win), board full (draw), or user quits

- **Result Recording**
  - Store game result (win/loss/draw)
  - Track human accuracy, average question time, total moves
  - Track remediation count, AI depth and tau used

- **Session Tracking**
  - Store TicTacToe sessions in ttt_sessions table
  - Store games in ttt_games table
  - Track total games in session, last AI depth and tau
  - Track game results and performance metrics


## 5. Dashboard & Home

### a. Overview Dashboard
- **Current Streak Display**
  - Display user's current study streak
  - Streak days count
  - Streak visualization
  - Streak detail on hover/click

- **Calendar Statistics**
  - Display total number of days user logged for each month
  - Calendar heat map
  - Daily activity indicators
  - Monthly summary

- **Review Statistics**
  - Display total number of flashcards reviewed for each month
  - Monthly breakdown
  - Trend visualization

- **Quiz Score Display**
  - Display user's quiz scores from database
  - Recent scores
  - Best scores
  - Accuracy trends

- **Due Cards Summary**
  - Display count of cards due today
  - Breakdown by set
  - Quick access to due cards

- **Recent Achievement Display**
  - Show most recently unlocked achievement
  - Achievement icon and title
  - Achievement description
  - Points earned

- **Sets Summary**
  - Display recent/recommended/oldest sets
  - Set name, due cards count, new cards count
  - Progress percentage
  - Quick actions (review, quiz, etc.)

- **Home Content Display Options**
  - Allow users to change the first row of content on Home view
  - Options: "Recent", "Recommended", "Oldest"
  - Setting persistence in userSettings.json

### b. Navigation
- **Sidebar Navigation**
  - Home, All Decks, New Cards, Stats, Achievements, Account sections
  - Visual indicators for current section
  - Smooth transitions between sections

## 6. Progress Tracking & Analytics

### a. Statistics View
- **Unified Stats View**
  - Tab interface for selecting game mode
  - Modes: Blocks, TicTacToe, Memory Ladder, Quiz, Flashcard Review
  - Set picker for filtering by flashcard set
  - "All Sets" option for aggregate stats

- **Blocks Statistics**
  - High scores display
  - Score trends over time
  - Accuracy statistics
  - Sessions count
  - Lines cleared totals
  - Hints used statistics
  - Questions answered statistics
  - Filter by set or all sets

- **TicTacToe Statistics**
  - Win/loss/draw ratios
  - Accuracy trends
  - AI difficulty progression
  - Games played
  - Average question time
  - Performance metrics
  - Filter by set or all sets

- **Memory Ladder Statistics**
  - Highest level reached
  - Level progression over time
  - Accuracy by level
  - Rounds completed
  - Total score
  - Response time statistics
  - Filter by set or all sets

- **Quiz Statistics**
  - Score distribution
  - Accuracy trends
  - Questions answered totals
  - Session counts
  - Mode breakdown (multiple choice vs typed)
  - Time per question
  - Filter by set or all sets

- **Flashcard Review Statistics**
  - Cards reviewed totals
  - Accuracy trends
  - Session counts
  - Average difficulty
  - Scheduled cards counts
  - Time per card
  - Filter by set or all sets

- **Visualizations**
  - Line charts for trends
  - Bar charts for comparisons
  - Pie charts for distributions
  - Time-series visualizations
  - Interactive charts

### b. Achievements System

#### i. Achievement Categories
- **Onboarding Achievements**
  - First login
  - First set created
  - First session in each mode

- **Mode-Specific Achievements**
  - Review achievements (perfect scores, session milestones, accuracy thresholds)
  - Quiz achievements (perfect scores, session milestones, accuracy thresholds)
  - Blocks achievements (score milestones, session milestones, accuracy thresholds)
  - Memory Ladder achievements (level milestones, session milestones)
  - TicTacToe achievements (session milestones, win streaks)

- **Progress Achievements**
  - Volume achievements (total questions: 100, 500, 1000, 2000, 3000, 5000)
  - Time achievements (total play time: 30 min, 2 hours, 5 hours, 10 hours, 20 hours)
  - Streak achievements (consecutive days: 3, 7, 14, 30)
  - Variety achievements (play multiple modes in one day)

#### ii. Achievement Evaluation
- **Automatic Evaluation**
  - Check achievements after each session
  - Multiple evaluator classes (FirstSession, PerfectScore, SessionCount, Accuracy, Score, Volume, Time, Streak, Variety)
  - Achievement facts gathering from database
  - Compute session counts, accuracy scores, volume totals, time totals, streak days, variety metrics

#### iii. Achievement Unlocking & Display
- **Unlock Process**
  - Detect achievement eligibility
  - Check if already unlocked
  - Insert into user_achievements table
  - Trigger notification
  - Play unlock sound

- **Achievement Display**
  - Achievements View with all achievements
  - Show unlocked vs locked
  - Filter by category
  - Sort by date, points, category
  - Achievement details (title, description, icon, points)
  - Progress indicators for tiered achievements

- **Achievement Notifications**
  - System notification on unlock
  - Multiple achievements notification
  - Achievement sound effect
  - Notification permission handling

## 7. User Experience Features

### a. Notifications & Reminders

#### i. Notification System
- **Permission Management**
  - Request notification permission on first use
  - Handle permission denial gracefully
  - Permission status tracking

- **Study Reminders**
  - Send notifications to remind users to study weak topics
  - Configurable reminder time
  - Weekend inclusion toggle
  - Maximum notifications per day limit

- **Streak Reminders**
  - Remind users to maintain study streak
  - Alert when streak is at risk
  - Streak progress notifications

- **Customization**
  - Allow users to customize reminder frequency
  - Maximum notifications per day slider
  - Time picker for daily reminders
  - Weekend reminders toggle

- **Notification Scheduling**
  - NotificationScheduler class
  - Schedule recurring notifications
  - Cancel and reschedule on setting changes
  - Daily notification counting
  - Reset counts at midnight

- **Notification Categories**
  - Study reminder category
  - Achievement category
  - Action buttons in notifications
  - Deep linking support

### b. Search System
- **Search Index**
  - Graph-based search index
  - Nodes for folders and sets
  - Edges for parent-child relationships
  - Keyword indexing

- **Search Functionality**
  - Search bar in All Decks view
  - App-wide search bar
  - Real-time search results
  - Keyword matching
  - Display matching folders and sets
  - Highlight matching terms
  - Navigate to result on click
  - Expand folder hierarchy to result
  - SearchNavigationCoordinator for pending hits

### c. Media Management
- **Media Storage**
  - MediaStore class
  - Store media files (images, audio, video)
  - Unique file naming
  - Media path references in flashcards
  - Media directory structure

- **Media Attachment**
  - Attach media to term or definition
  - Media picker interface
  - Media preview
  - Media validation

- **Media Cleanup**
  - Detect unused media files
  - Cleanup background process
  - Prevent orphaned media files
  - Periodic cleanup

### d. User Interface & Design
- **App Colors**
  - AppColors class with centralized color definitions
  - Light/dark mode support
  - Accent colors, background colors, text colors, border colors
  - Glass effect colors

- **Glass Morphism**
  - Glass effect styling throughout app
  - Frosted glass backgrounds
  - Transparency effects
  - Visual depth

- **Animations**
  - Smooth screen transitions
  - Card flip animations
  - Button press animations
  - Loading animations
  - Achievement unlock animations

- **Sound Effects**
  - Sound system for actions
  - Correct answer sounds
  - Incorrect answer sounds
  - Achievement sounds
  - Sound settings (enable/disable)
  - SoundSettings class

## 8. Technical Architecture

### a. Database System

#### i. Database Schema
- **User Data Storage**
  - Users table (ID, username, password hash, timestamps)

- **Organization Storage**
  - Folders table (ID, user_id, name, parent_id, timestamps)
  - Flashcard sets table (ID, user_id, folder_id, name, file_path, timestamps)

- **Flashcard Storage**
  - Flashcards table (ID, set_id, term, definition, timestamps)
  - Flashcard progress table (ID, user_id, flashcard_id, review dates, intervals, ease factor, streak, attempts, difficulty)

- **Set Progress Storage**
  - Set progress table (ID, user_id, set_id, review dates, attempts, difficulty, cards due, average times, user theta, session counts)

- **Session Storage**
  - Flashcard review sessions table
  - Quiz sessions table
  - Blocks sessions table
  - Memory Ladder sessions, rounds, and round items tables
  - TicTacToe sessions and games tables

- **Search Index Storage**
  - Search nodes table (ID, user_id, type, name, keywords, timestamps)
  - Search edges table (parent_id, child_id)

- **Achievements Storage**
  - Achievements table (ID, key, title, description, icon, points, category, is_hidden, timestamps)
  - User achievements table (user_id, achievement_id, unlocked_at)

- **Locked Items Storage**
  - Locked items table (ID, user_id, item_type, item_name, password_hash, locked_at)

#### ii. Database Features
- **Foreign Key Constraints**
  - Cascade delete for user data
  - Set null for optional relationships
  - Referential integrity enforcement

- **Indexes**
  - Index on user_id for performance
  - Index on set_id for lookups
  - Index on flashcard_id for progress
  - Composite indexes for common queries

- **Database Initialization**
  - Automatic schema creation
  - Migration support for schema changes
  - Achievement seeding on first run
  - User folder synchronization

### b. File Management
- **File Operations**
  - FileOperations class
  - File existence checking
  - Directory creation
  - File copying, moving, deletion

- **Set Persistence**
  - SetPersistence class
  - Save flashcard sets as JSON
  - Load flashcard sets from JSON
  - JSON structure with cards array
  - Markup preservation in JSON
  - Media path references

- **Database Synchronization**
  - Flashcard synchronization
  - Sync flashcards table with JSON files
  - Add new flashcards, remove deleted, update modified
  - Strip markup for database storage

### c. Application Architecture
- **App Structure**
  - MemorixApp (main entry point, database initialization, window configuration, scene management)

- **Content View**
  - ContentView (main navigation controller, screen state management, login persistence, navigation between screens)

- **User Session**
  - UserSession class (current user tracking, username storage, set URL resolution, user root directory)

- **Database Manager**
  - DatabaseManager class (database initialization, schema creation, migration support, serial queue for thread safety, database URL management)

### d. Data Models
- **Flashcard Models**
  - Flashcard struct (term, definition, plain text versions, media paths)

- **FlashcardSet Models**
  - FlashcardSet struct (ID, name, Hashable for SwiftUI)

- **Folder Models**
  - Folder struct (ID, name, children array, Hashable for SwiftUI)

- **Node Enum**
  - Node enum (Folder case, Set case, unified type for tree structure)

### e. Markup System
- **Markup Parser**
  - MarkupParser class
  - Parse lightweight markup syntax
  - Support for bold, italic, underline, strikethrough, highlight, text color, subscript/superscript
  - Convert to AttributedString
  - Strip markup for plain text

- **Markup Rendering**
  - AttributedString conversion
  - Preserve formatting
  - Font size and weight
  - Color application

### f. Testing & Quality
- **Unit Tests**
  - MemorixTests.swift
  - MemoryLadderTests.swift
  - SmartAnswerMatcherTests.swift

- **UI Tests**
  - MemorixUITests.swift
  - MemorixUITestsLaunchTests.swift

---

## Implementation Notes

### Technologies Used
- **SwiftUI** - User interface framework
- **SQLite3** - Relational database
- **Foundation** - Core functionality
- **AppKit** - macOS specific features
- **UserNotifications** - Notification system
- **UniformTypeIdentifiers** - File type handling

### Database Schema
- Comprehensive relational database schema
- Foreign key constraints with cascade delete
- Indexes for performance
- Migration support for schema evolution

### File Storage
- JSON files for flashcard sets
- Media files in separate directory
- User-specific data directories
- Application Support directory structure

### Security
- Password hashing (not plain text)
- Secure password validation
- Locked items with password protection
- User session management

### Performance
- Database serial queue for thread safety
- Background processing for heavy operations
- Lazy loading of data
- Efficient search indexing

### Accessibility
- System notifications
- Sound effects with toggle
- Visual feedback
- Clear error messages

---

*This document represents a comprehensive analysis of the Memorix application as implemented in the codebase. All features listed have been verified through code inspection and understanding of the application architecture.*
