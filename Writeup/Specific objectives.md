# Memorix App Objectives

## Overview
Memorix is a comprehensive flashcard-based learning application designed to help users memorize and retain information through multiple interactive game modes, spaced repetition algorithms, and achievement systems.


---

## 1. User Authentication & Account Management

### 1.1 Account Creation
    - Allow users to create new accounts
    - Validate username requirements (minimum 3 characters, no spaces/tabs/newlines, no colons) and prevent duplicates
    - Validate password strength (length, uppercase, lowercase, digits, special characters, not common, entropy)
    - Hash passwords securely and store user credentials in local database

### 1.2 Login System
    - Authenticate users with username and password
    - Support "Remember Me" functionality (persist login state, auto-login for remembered users)
    - Clear login state on logout

### 1.3 Password Management
    - Provide forgot password functionality
    - Allow users to change passwords (validate requirements, securely hash new passwords)

### 1.4 Profile Management
    - Display and manage user profile picture (upload custom images, store in user-specific media folder)
    - Display username in settings and allow username changes (validate uniqueness)

### 1.5 Account Deletion
    - Provide account deletion option (require typing "delete" as confirmation)
    - Remove all user data (database, files, media) and clear login state after deletion

---

## 2. Flashcard Set Management

### 2.1 Set Creation
    - Create new flashcard sets (name, organise in folders, create nested folder structures)
    - Store sets as JSON files and track set metadata in database

### 2.2 Set Organisation
    - View all sets in a list (organise by folders, sort alphabetically, search by name)
    - Manage sets (rename, move between folders, delete, duplicate, copy/paste, combine multiple sets)

### 2.5 Password Protection
    - Password-protect flashcard sets and folders (protects all folder contents)
    - Lock and unlock items (prompt for password when accessing, verify before access, store hashes securely)
    - Inherit parent folder protection for nested items

### 2.3 Set Import & Export
    - Import flashcard sets from JSON files (validate structure, support standard format)
    - Export sets to JSON format and share using macOS sharing services
    - Preserve media attachments during import/export

### 2.4 Set Persistence
    - Save sets automatically (store in user-specific directories, sync with database, track file paths)
    - Handle set file operations safely

---

## 3. Flashcard Content Management

### 3.1 Manual Card Creation
    - Add, edit, delete and reorder flashcards manually
    - Preview flashcards before saving
    - Auto-save drafts while editing (load drafts when editing existing sets, save to temporary files)

### 3.2 Card Import
    - Import cards from text input (parse various formats, support tab/pipe-separated values, allow custom separators)
    - Validate imported card format

### 3.3 AI-Powered Card Generation
    - Generate flashcards from text notes or uploaded documents (PDF, DOCX, limit 50,000 characters)
    - Use on-device AI model (Qwen2.5 7B, download on first use, show download progress)
    - Process and generate cards (clean/preprocess notes, extract key concepts, create separate cards for distinct topics, format terms as questions/statements)
    - Assess and filter flashcard quality automatically
    - Preview generated flashcards before adding (allow users to select which cards to keep, cancel generation)
    - Unload model from memory after use

### 3.4 Media Support
    - Attach images, audio, and video files to flashcard terms and definitions
    - Support multiple formats (images: PNG, JPG, GIF, HEIC; audio: MP3, M4A, WAV, AIFF; video: MP4, MOV, M4V)
    - Enforce file size limits per media type
    - Store media in user-specific cache and display/play in flashcard views and game modes
    - Cache media for performance and handle media file paths

### 3.5 Markup Support
    - Support rich text formatting in cards (parse markdown-style markup, display formatted text in game modes)
    - Support formatting options (bold, italic, code blocks, lists, links)

---

## 4. Game Modes

### 4.1 Flashcard Review Mode
    - Display flashcards one at a time (term first, flip to see definition)
    - Support media display on both sides
    - Support keyboard navigation
    - Allow users to rate difficulty (perfect, good, hard, near miss, blackout)
    - Use adaptive card selection based on SM2 spaced repetition data (prioritizes due cards, considers difficulty)
    - Use spaced repetition algorithm to schedule cards based on performance
    - Track, calculate and display session summary details (performance, accuracy, duration)

### 4.2 Quiz Mode
    - Present questions from flashcard set (term-to-definition or definition-to-term)
    - Use adaptive card selection based on SM2 spaced repetition data (prioritizes due cards, considers difficulty)
    - Support typed answer input and multiple choice options
    - Allow customisation of quiz options (shuffle, question count, question types)
    - Support media in questions and answers
    - Evaluate typed answers for similarity to correct answer
    - Allow users to accept or reject "almost correct" answers
    - Show immediate feedback and display correct answer after wrong response
    - Track, calculate and display session summary details (correct/incorrect answers, score percentage, accuracy metrics)

### 4.3 Blocks Mode
    - Present flashcards as Tetris-like game
    - Display question popups during gameplay (answer questions to place blocks)
    - Use adaptive card selection based on SM2 spaced repetition data (prioritizes due cards, considers difficulty)
    - Provide three block shapes at a time (rotatable before placement)
    - Show game grid and clear lines by completing rows
    - Evaluate answers for similarity to correct answer
    - Allow users to accept or reject "almost correct" answers
    - Provide hints system with visual indicators on board
    - End game when grid fills (show game over screen)
    - Track, calculate and display session summary details (score, blocks placed, lines cleared, high scores, hint usage)

### 4.4 Memory Ladder Mode
    - Present flashcards in progressive levels (start at level 1, advance based on performance)
    - Adapt difficulty to user skill level
    - Select cards based on multiple factors (urgency, time since last review, stability, novelty)
    - Provide multiple choice questions with time limits per level
    - Display timer countdown per card and track response time per question
    - Determine round results (promote, demote, or stay at current level)
    - Show level progression visualisation and level detail sheets
    - Track, calculate and display session summary details (highest level reached, session data)
    - Handle backgrounding/pausing

### 4.5 Tic-Tac-Toe Mode
    - Play tic-tac-toe using flashcards (answer questions to make moves)
    - Use adaptive card selection based on SM2 spaced repetition data and tactical game position
    - Support player vs player mode and player vs AI mode
    - Display game board and track game state
    - Detect win conditions and draw conditions
    - Evaluate answers for similarity to correct answer
    - Allow users to accept or reject "almost correct" answers
    - Adjust AI difficulty based on user performance (make strategic moves, show visual indication of thinking)
    - Track, calculate and display session summary details (game results, session statistics)
    - Allow game restart

---

## 5. Spaced Repetition System

### 5.1 SM-2 Algorithm Implementation
    - Calculate next review intervals and adjust ease factors based on performance
    - Track correct streaks (reset on incorrect answers)
    - Schedule cards based on difficulty
    - Use five-point scoring system (perfect: 5, good: 4, hard: 3, near miss: 2, blackout: 1)
    - Calculate interval multipliers and adjust ease factors to valid ranges

### 5.2 Review Scheduling
    - Schedule cards for review based on intervals (prioritise overdue cards, consider card difficulty)
    - Track last review date and calculate next review date
    - Handle late reviews and adjust intervals for lateness

### 5.3 Performance Tracking
    - Track performance metrics per card (recall accuracy, ease factor, interval history, streak counts)
    - Store review data in database and update card statistics after each review

---

## 6. Statistics & Analytics

### 6.1 Session Statistics
    - Track session metrics (total sessions per game mode, duration, accuracy, questions answered, correct/incorrect counts)
    - Store session data in database, query session history, filter by set, and display session details

### 6.2 Game Mode Specific Stats
    - Blocks: Track high scores, lines cleared, blocks placed
    - Quiz: Track perfect scores and average accuracy
    - Memory Ladder: Track highest level and level progression
    - Tic-TacToe: Track games played and win/loss ratio
    - Flashcard Review: Track cards reviewed and review accuracy

### 6.3 Performance Metrics
    - Calculate overall accuracy
    - Show performance trends (score progression charts)
    - Display charts and graphs (line charts, heat maps)
    - View performance per set
    - View performance per game mode

### 6.4 Volume Metrics
    - Track and display cumulative statistics (total questions answered, sessions completed, time spent studying)

---

## 7. Achievements System

### 7.1 Onboarding Achievements
    - First-time achievements (login, set created, first session for each game mode: review, quiz, blocks, memory ladder, tic-tac-toe)

### 7.2 Performance Achievements
    - Perfect score achievements (100% accuracy)
    - High accuracy achievements (70%, 80%, 90%)
    - Score-based achievements (Blocks: 500+)
    - Level-based achievements (Memory Ladder: Level 5+)

### 7.3 Volume Achievements
    - Total questions answered (100, 500, 1000, 2000, 3000, 5000)
    - Total sessions completed (10, 25, 50, 100 per mode)
    - Total time played (30 minutes, 2 hours)

### 7.4 Consistency Achievements
    - Streak achievements (3 days, 7 days)
    - Variety achievements (3 modes in one day)
    - Regular play achievements (mode-specific)

### 7.5 Achievement Tracking
    - Check and unlock achievements automatically after each session (store in database, prevent duplicates)
    - Display achievement information (progress, descriptions, icons, points, categories)

---

## 8. Search Functionality

### 8.1 Unified Search
    - Search across all content (flashcard sets, terms, definitions, set names, folder names)
    - Provide real-time search results (highlight matches, navigate to results, index searchable content)

### 8.2 Search Navigation
    - Display search results in organised list (show context for matches, allow direct navigation to cards/sets)
    - Support keyboard navigation, clear search results, and handle search result selection

---

## 9. User Interface & Experience

### 9.1 Navigation
    - Provide sidebar navigation
    - Support keyboard shortcuts
    - Navigate between sections smoothly
    - Support back navigation in game modes
    - Constrain sidebar width
    - Support split view layout

### 9.2 Home Screen
    - Display overview dashboard (recent sets, recommended sets prioritising due cards, oldest sets)
    - Display quick access to game modes
    - Show user progress information (streak information, active days, sets with due cards)
    - Customise home content display

### 9.3 Visual Design
    - Support theme options (light, dark, system theme)
    - Use visual effects (glass morphism, liquid glass effects, smooth animations)
    - Use consistent colour scheme, provide visual feedback, and support system appearance changes

### 9.4 Responsive Design
    - Adapt to window size (support resizable windows, maintain layout integrity, handle different screen sizes)
    - Optimise for macOS interface

---

## 10. Settings & Preferences

### 10.1 Notification Settings
    - Enable/disable notifications and configure reminders (streak reminders, daily study reminders, set reminder time, weekend reminders)
    - Schedule notifications and update notification permissions

### 10.2 Sound Settings
    - Enable/disable sound effects globally and per game mode (system sounds, quiz, blocks, tic-tac-toe, memory ladder, flashcard review, testing)

### 10.3 Display Settings
    - Select theme (light/dark/system) and customise appearance preferences
    - Choose home content display option
    - Save settings persistently and load on app launch

### 10.4 Data Management
    - Persist user settings to JSON (load from file, handle file creation, provide defaults, validate on load)

---

## 11. Data Persistence

### 11.1 Database Management
    - Use SQLite for data storage (create schema on first launch, ensure database exists before operations)
    - Store all application data (user accounts, flashcard sets metadata, flashcard content, session data, achievement data, review history, performance metrics)
    - Enable foreign key constraints and handle database migrations

### 11.2 File System Management
    - Store sets as JSON files (organise by user, store media in cache directories)
    - Handle file operations safely (validate file paths, create directories as needed, handle read/write errors)

### 11.3 Data Synchronisation
    - Sync JSON files with database (update database when sets change, maintain data consistency, track file modification times)
    - Handle sync errors gracefully

---

## 12. Session Management

### 12.1 Session Tracking
    - Start session when game mode begins (track start/end time, calculate duration, update average response times)
    - Handle session interruptions (resume after backgrounding, end sessions properly)

### 12.2 Session Data Recording
    - Record session data (metadata, performance data, card interactions)
    - Store session in database (link to users, sets, game modes, prevent duplicate tracking)

---

## 13. Streak Tracking

### 13.1 Daily Streak Calculation
    - Track consecutive days of activity (reset on missed day, calculate active days)
    - Store streak data in database and update after sessions
    - Display current streak and longest streak

### 13.2 Streak Reminders
    - Send notifications for streak maintenance (remind before streak breaks, encourage daily practice)
    - Track streak reminder preferences

---

## 14. Media Management

### 14.1 Media Storage
    - Cache media files locally (store in user-specific directories, reference by file path)
    - Handle media file operations and optimise media loading

### 14.2 Media Display
    - Display media in flashcard views and game modes (handle missing media gracefully, load asynchronously, cache loaded media)
    - Support media in all contexts

---

## 15. Error Handling & Validation

### 15.1 Input Validation
    - Validate user input (username format, password strength, set names, flashcard content, file formats, document sizes)
    - Show validation errors and prevent invalid operations

### 15.2 Error Handling
    - Handle errors (database, file operations, AI generation)
    - Display user-friendly error messages, log errors for debugging, and recover from errors gracefully
