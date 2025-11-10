# Memorix Application - IPSO Analysis
## Input, Processes, Storage, Output

This section summarises the key inputs, processing, storage, and outputs for the main features of Memorix. It focuses on how data flows through the system, rather than UI detail.

---

## 1.4.11. IPSO Overview

### User sign up & login

**Input:**
- Username and password text input
- Remember Me checkbox
- Form submission

**Process:**
- Validate credentials against database
- Hash and verify password
- Establish signed-in session
- Save or clear persistent sign-in preference

**Storage:**
- User credentials (hashed)
- Per-user data folder
- Optional persistent sign-in token (secure storage)

**Output:**
- Sign-in and error messages
- Access to home dashboard

---

### Password reset

**Input:**
- Username input (verification phase)
- New password and confirm password inputs
- Form submission

**Process:**
- Verify username exists
- Validate password strength and match
- Hash new password
- Update stored credentials

**Storage:**
- Updated password hash

**Output:**
- Username verification view
- Password reset form with strength indicator
- Reset confirmation or error message
- Return to login screen

---

### File organisation & search

**Input:**
- Item selection (click, double-click)
- Context menu actions (create, delete, rename, copy, paste, combine)
- Drag-and-drop between folders
- Search text input
- Toolbar actions (share, export, lock)

**Process:**
- Maintain folder tree structure
- Apply item operations and update index
- Enforce locks and name uniqueness rules
- Build and query search index

**Storage:**
- Folder hierarchy in file system
- Flashcard sets as JSON files
- Metadata in database
- Search index (nodes and relationships)
- Locked items with passwords

**Output:**
- Column browser with folder and set lists
- Detail pane with item information
- Search dropdown with results
- Context menus and confirmation dialogs
- Share picker and export dialogs

---

### Flashcard creation & editing

**Input:**
- Set title and card term/definition text input
- Text selection and formatting toolbar actions
- Media file selection
- Card management actions (add, delete, swap, reorder)
- Save, import, export, share actions

**Process:**
- Initialize draft file in temporary location
- Load existing set if editing
- Apply text formatting to selected text
- Validate and stage media files
- Convert formatted text to markdown JSON
- Save to file system and update database
- Update search index

**Storage:**
- Draft file in temporary location
- Saved set file in user folder
- Flashcard set and card records in database
- Media files in media folder
- Set progress for difficulty level

**Output:**
- Editor view with formatted cards and media
- Formatting toolbar with style buttons
- Media attachment boxes with previews
- Save location selector and import sheet
- Save, import, and export confirmations

---

### Study modes & spaced repetition

**Input:**
- Selected flashcard set
- Chosen game mode
- User answers (typed, multiple choice, evaluation buttons)
- Session end actions

**Process:**
- Present questions based on mode
- Evaluate answers (exact match or semantic similarity)
- Update spaced repetition schedule
- Log session results

**Storage:**
- Per-session results
- Per-card spaced repetition state
- Per-set aggregates

**Output:**
- Game UIs with questions and answers
- Immediate feedback on correctness
- Progress summaries

---

### Progress tracking & analytics

**Input:**
- Stats view navigation
- Game mode tab selection
- Set filter selection
- Session detail clicks

**Process:**
- Read session data from database
- Compute totals, averages, and trends
- Filter by game mode and set
- Group sessions by date

**Storage:**
- Session history

**Output:**
- Stats dashboards with mode tabs
- Set picker for filtering
- Statistics displays (scores, accuracy, trends)
- Detailed session views

---

### Notifications & reminders

**Input:**
- Notification setting toggles
- Reminder time selection
- Weekend reminders toggle
- Max notifications per day slider

**Process:**
- Request notification permissions
- Schedule daily study reminders
- Schedule streak reminders (evening check)
- Track notification counts per day
- Cancel and reschedule on setting changes

**Storage:**
- Notification preferences
- Scheduled notifications

**Output:**
- Notification permission dialogs
- Settings UI with toggles and pickers
- System notifications (if enabled and permitted)

---

### Settings & account management

**Input:**
- Profile picture selection
- Username and password change inputs
- Theme selection
- Notification and sound setting toggles
- Log out and delete account confirmations

**Process:**
- Validate and apply changes
- Persist preferences
- Handle account deletion with cascade deletes

**Storage:**
- User profile data
- Settings preferences
- Profile image

**Output:**
- Settings screens with profile header
- Account information, appearance, notifications, and sound sections
- Account actions (log out, delete account)
- Confirmation messages

---

## 1.4.11.1. Study Modes & Spaced Repetition – IPSO

### Flashcard Review

**Key Input:**
- Selected set
- Card flip clicks
- Evaluation button clicks (quality levels)

**Key Processing:**
- Present cards one at a time
- Apply SM2 scheduler on evaluation
- Update spaced repetition schedule based on quality score

**Stored Data:**
- Session record (cards reviewed, duration)
- Flashcard progress (intervals, ease factor, next due date, streak)

**Visible Output:**
- Card display with term/definition flip
- Evaluation buttons with quality levels
- Session summary with cards reviewed and accuracy

---

### Quiz

**Key Input:**
- Selected set
- Quiz options (shuffle, directions, answer formats, question count)
- Answer selection or typed input

**Key Processing:**
- Build question pool from set based on directions
- Evaluate answers (exact match or semantic similarity)
- Show Almost Correct modal for threshold matches
- Update progress after session

**Stored Data:**
- Session record (questions total, questions correct, duration)
- Flashcard progress for answered cards

**Visible Output:**
- Quiz options sheet
- Question card with answer section
- Feedback on correctness
- Quiz summary with statistics

---

### Blocks

**Key Input:**
- Selected set
- Block selection from palette
- Grid cell clicks for placement
- Typed answer inputs

**Key Processing:**
- Initialize 10x10 grid and generate block shapes
- Show question popup before placement
- Evaluate answer with semantic similarity
- Place block if correct, check for line completion
- Clear lines and update score

**Stored Data:**
- Session record (score, lines cleared, hints used, questions total, questions correct)
- Flashcard progress for answered cards

**Visible Output:**
- Game grid with block palette
- Question popup before placement
- Score and lines cleared display
- Game results screen with final statistics

---

### Memory Ladder

**Key Input:**
- Selected set (minimum 15 cards required)
- Level selection
- Multiple choice answer selection

**Key Processing:**
- Initialize game at level 1
- Generate questions for current level
- Evaluate answers and update score
- Determine round result (pass/hold/fail)
- Advance, maintain, or drop level based on result

**Stored Data:**
- Session record (final level, total score, duration)
- Round records and round item records
- Flashcard progress for answered cards

**Visible Output:**
- Ladder visualization (levels 1-10)
- Question card with multiple choice grid
- Round results sheet (pass/hold/fail)
- Game end view with final level reached

---

### TicTacToe

**Key Input:**
- Selected set
- Game mode selection (Player vs Player, Player vs Computer)
- Grid cell clicks
- Typed answer inputs

**Key Processing:**
- Initialize 3x3 board and first game
- Show question popup before each move
- Evaluate answer with semantic similarity
- Place X if correct, check win conditions
- AI makes move (if Player vs Computer mode)
- Switch players (if Player vs Player mode)

**Stored Data:**
- Session record (games played, games won, games lost, games drawn)
- Game records
- Flashcard progress for answered cards

**Visible Output:**
- 3x3 grid display
- Question popup before moves
- Turn indicator (X or O)
- Game result display (win/draw)
- Session results screen with win/loss statistics

---

This IPSO analysis provides a high-level overview of data flow through the Memorix application's core features.
