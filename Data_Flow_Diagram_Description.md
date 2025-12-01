# Data Flow Diagram Description for Memorix Application

## Central Entity: User
The User is the central entity that interacts with all modules, providing inputs and receiving outputs.

## Module 1: USER ACCOUNT MANAGEMENT

**Data Flows:**
- **User → Validate User Credentials:** "Login Data"
- **Validate User Credentials → User Accounts (Data Store):** "User Credentials Query"
- **User Accounts (Data Store) → Validate User Credentials:** "User Preferences"
- **Validate User Credentials → User:** "Login Status, Reset Prompt"

- **User → Manage User Profile:** "Profile Settings"
- **Manage User Profile → User Accounts (Data Store):** "Account Data"
- **User Accounts (Data Store) → User:** "User Preferences"

## Module 2: MANUAL FLASHCARD MANAGEMENT

**Data Flows:**
- **User → Create or Manage Flashcards Manually:** "Flashcard Data, Folder Actions, Flashcard Sets"
- **Create or Manage Flashcards Manually → Flashcard Repository (Data Store):** "Manual Flashcards"
- **Create or Manage Flashcards Manually → File System:** "Flashcard Set Files"

- **User → Export/Share Flashcards:** "Export Request, Share Request"
- **Export/Share Flashcards → File System:** "Read Flashcard Set Files"
- **File System → Export/Share Flashcards:** "Flashcard Set Data"
- **Export/Share Flashcards → User:** "Exported Files"

## Module 3: AUTOMATIC FLASHCARD GENERATION

**Data Flows:**
- **User → Parse User Notes:** "Notes, Separators"
- **Parse User Notes → Automatically Generate Flashcards:** "Parsed Notes"
- **Automatically Generate Flashcards → CreateML Model (External Entity):** "Notes Data"
- **CreateML Model (External Entity) → Automatically Generate Flashcards:** "Term-Definition Pairs"
- **Automatically Generate Flashcards → Flashcard Repository (Data Store):** "AI Flashcards"
- **Automatically Generate Flashcards → User:** "Generated Flashcards"

## Module 4: STUDY AND GAME MODES

**Data Flows:**
- **User → Run Flashcard Review Mode:** "Reviewed Flashcards, Difficulty Ratings"
- **Run Flashcard Review Mode → Flashcard Repository (Data Store):** "Flashcard Sets Request"
- **Flashcard Repository (Data Store) → Run Flashcard Review Mode:** "Flashcard Sets"
- **Run Flashcard Review Mode → Performance Logs (Data Store):** "Raw Performance Data"

- **User → Run Quiz Mode:** "Quiz Scores, User Answers"
- **Run Quiz Mode → Flashcard Repository (Data Store):** "Flashcard Data Request"
- **Flashcard Repository (Data Store) → Run Quiz Mode:** "Flashcard Data"
- **Run Quiz Mode → Performance Logs (Data Store):** "Raw Performance Data"
- **Run Quiz Mode → Local AI Model:** "Semantic Equivalence Query" (for typed answers)
- **Local AI Model → Run Quiz Mode:** "Verification Result"

- **User → Run Blocks Game:** "Game Results, User Game Inputs"
- **Run Blocks Game → Flashcard Repository (Data Store):** "Flashcard Data Request"
- **Flashcard Repository (Data Store) → Run Blocks Game:** "Flashcard Data"
- **Run Blocks Game → Performance Logs (Data Store):** "Game Data"

- **User → Run Memory Ladder Game Mode:** "Game Updates"
- **Run Memory Ladder Game Mode → Flashcard Repository (Data Store):** "Flashcard Data Request"
- **Flashcard Repository (Data Store) → Run Memory Ladder Game Mode:** "Flashcard Data"
- **Run Memory Ladder Game Mode → Performance Logs (Data Store):** "Game Data"

- **User → Run TicTacToe Game Mode:** "Game Updates"
- **Run TicTacToe Game Mode → Flashcard Repository (Data Store):** "Flashcard Data Request"
- **Flashcard Repository (Data Store) → Run TicTacToe Game Mode:** "Flashcard Data"
- **Run TicTacToe Game Mode → Performance Logs (Data Store):** "Game Data"

## Module 5: ANALYTICS

**Data Flows:**
- **User → Calculate Progress Metrics:** "Analytics Request"
- **Calculate Progress Metrics → Performance Logs (Data Store):** "Performance Data Query"
- **Performance Logs (Data Store) → Calculate Progress Metrics:** "Raw Performance Data"
- **Calculate Progress Metrics → Learning Progress (Data Store):** "Progress Metrics"
- **Calculate Progress Metrics → Generate Analytics Reports:** "Progress Metrics"
- **Generate Analytics Reports → User:** "Analytics Reports"

## Module 6: ACHIEVEMENTS SYSTEM

**Data Flows:**
- **Performance Logs (Data Store) → Achievement Evaluator:** "Performance Data"
- **Achievement Evaluator → Achievement Catalogue (Data Store):** "Achievement Unlock Data"
- **Achievement Catalogue (Data Store) → User:** "Achievement Display"

## Module 7: SEARCH FUNCTIONALITY

**Data Flows:**
- **User → Search Interface:** "Search Query"
- **Search Interface → Search Index (Data Store):** "Search Request"
- **Search Index (Data Store) → Search Interface:** "Search Results"
- **Search Interface → User:** "Search Results"

- **Create or Manage Flashcards Manually → Search Index (Data Store):** "Index Updates"
- **Automatically Generate Flashcards → Search Index (Data Store):** "Index Updates"

## Data Stores:

1. **User Accounts (Data Store):** User credentials, profiles, and preferences
2. **Flashcard Repository (Data Store):** Flashcard sets, folders, and flashcard content
3. **Performance Logs (Data Store):** Session history and performance data from all study modes
4. **Learning Progress (Data Store):** User progress tracking and spaced repetition scheduling
5. **Achievement Catalogue (Data Store):** Achievement definitions and user unlocks
6. **Search Index (Data Store):** Searchable index of sets and folders
7. **File System (Data Store):** Flashcard set files, user settings, media files
8. **Local AI Model (External Entity):** Local LLM for semantic similarity evaluation
9. **CreateML Model (External Entity):** Machine learning model for parsing notes and generating flashcards
