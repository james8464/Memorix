# Memorix - Application Component Structure

## Overview
This document outlines the component structure of Memorix, organized as a hierarchical tree of features and screens. Each component lists its sub-components and functionality.

---

## Application

### 1. First Launch & Onboarding Flow

#### 1.1 Welcome Screen
- App icon display
- Branding elements
- Sign In button

#### 1.2 Login Screen
- Username input field
- Password input field (with visibility toggle)
- Remember Me checkbox
- Forgot Password link
- Sign In button
- Create Account button

#### 1.3 Create Account Screen
- Username input field (with validation)
- Password input field (with strength indicator and validation feedback)
- Confirm password field
- Create Account button
- Back to Sign In button

#### 1.4 Forgot Password Screen
- Username verification view
  - Username input field
  - Verify button
- Password reset view (after username verified)
  - New password input field (with strength indicator)
  - Confirm password field
  - Reset password button
- Back to Sign In button

---

### 2. Home Screen & Main Navigation

#### 2.1 Overview Dashboard
- Dashboard header
  - "Dashboard" title
  - "Welcome back, [username]" subtitle
  - Search bar (overlaid)
  - Profile pill button (overlaid)
- Greeting card
  - Time-based greeting text
  - Quick stat pills (total cards, total sets, sessions)
- Quick actions section
  - New Deck button
  - Stats button
  - Achievements button
  - All Sets button
- Recent sets section
  - Filter menu (Recent/Recommended/Oldest)
  - Set cards grid (up to 6 sets)
  - "View All" button
  - Empty state (if no sets)
- Widgets section
  - Streak widget (with detail sheet)
  - Questions/Time widget (with detail sheet)
  - Recent achievement widget

#### 2.2 All Sets Section
- Search bar
- Column browser (folder navigation)
- Detail pane
- Bottom toolbar
- Set management interface

#### 2.3 New Cards Section
- Top bar
  - Back button
  - Search bar
  - New set button
- Header row
  - Set title input
  - Set info (created date, card count, difficulty level)
  - Media attachment area
- Formatting toolbar
- Card drafts section
  - Multiple card draft rows
  - Term and definition fields (with rich text)
  - Media attachments per card
- Sidebar sections
  - Game modes section (display only)
  - Actions section
    - Save button
    - Import button
    - Generate button
    - More menu (Share, Print, Export, Combine, Clear Game Data)

#### 2.4 Stats Section
- Tab navigation (Blocks, TicTacToe, Memory Ladder, Quiz, Review)
- Set selector (All Sets or specific set)
- Per-mode statistics views

#### 2.5 Achievements Section
- Achievement grid/list
- Achievement categories
- Achievement details view
- Progress indicators

#### 2.6 Account Settings Section
- Account management
- Appearance settings
- Sound settings
- Profile management

---

### 3. Managing Flashcard Sets

#### 3.1 All Sets Interface Components
- Search bar
  - Search input field
  - Search results dropdown
  - Quick filter options
- Column browser
  - Folder navigation columns
  - Set display
  - Breadcrumb navigation
- Detail pane
  - Set information display
  - Set statistics
  - Quick actions
- Bottom toolbar
  - Action buttons
  - Context menu

#### 3.2 Set Creation
- New Set dialog
  - Set name input
  - Folder selection
  - Create button
- Set naming validation

#### 3.3 Folder Management
- New Folder dialog
- Folder navigation
- Folder actions
  - Rename folder
  - Delete folder
  - Move folder

#### 3.4 Set Actions
- Open action
- Rename action
- Delete action
- Duplicate action
- Move action
- Combine action
- Password Protect action
- Edit Cards action

#### 3.5 Password Protection
- Lock dialog
  - Password input
  - Confirm password input
  - Lock button
- Password prompt
  - Password input
  - Unlock button
  - Cancel button

---

### 4. Creating & Editing Flashcards

#### 4.1 Flashcard Editor
- Term field
  - Text input
  - Rich text formatting toolbar
- Definition field
  - Text input
  - Rich text formatting toolbar
- Media attachment section
  - Image upload button
  - Media preview
  - Media removal
- Save button
- Preview mode toggle

#### 4.2 Editor Features
- Rich text formatting
  - Bold
  - Italic
  - Underline
  - Markdown support
  - HTML support
- Media support
  - Image upload
  - Image preview
  - Image removal
- Navigation
  - Previous card button
  - Next card button
  - Card list selector
- Auto-save functionality

#### 4.3 Card Management
- Create new card
- Edit existing card
- Delete card
- Duplicate card
- Reorder cards

---

### 5. Study Modes

#### 5.1 Flashcard Review Mode
- Review screen
  - Top bar (back button, set name, progress counter)
  - Flashcard display (term/definition flip animation)
  - Term/definition label overlay
  - Card drag gesture (swipe left/right to navigate)
  - Flip button (to reveal answer)
  - Evaluation buttons (Easy/Good/Hard/Incorrect)
  - Navigation controls (previous/next buttons)
- Session summary sheet
  - Total cards reviewed
  - Percent correct
  - Average difficulty
  - Cards scheduled for tomorrow
- Spaced Repetition System
  - Card scheduling algorithm (SM2)
  - Difficulty adjustment
  - Review date calculation

#### 5.2 Quiz Mode
- Quiz options screen (configured before session creation)
  - Question type selection
    - Term to Definition
    - Definition to Term
    - Both directions
  - Answer format selection
    - Multiple Choice
    - Typed Answers
    - Both formats
  - Question count input
  - Shuffle option toggle
- Quiz screen
  - Header (back button, deck name, mode label, progress counter)
  - Question card display
  - Answer options (multiple choice grid or typed input)
  - Answer feedback (correct/incorrect)
  - Almost correct modal (with similarity score)
  - Navigation controls (back/forward buttons)
- Quiz summary sheet
  - Total cards reviewed
  - Percent correct
  - Average difficulty
  - Scheduled for tomorrow count

#### 5.3 Blocks Game Mode
- Game screen
  - Top bar (back button, set name)
  - Stats display (score, lines cleared)
  - Hint button (with remaining count)
  - End session button
  - Grid display (10x10)
  - Block shapes palette (3 blocks)
  - Question popup (with typed answer input)
  - Almost correct modal (accept/reject)
- Gameplay components
  - Question popup (with answer evaluation)
  - Block placement system
  - Line clearing animation
  - Hint system (3 hints per game, shows placement suggestion)
  - Answer evaluation (semantic similarity matching)
- Game results screen
  - Final score
  - Blocks placed count
  - Lines cleared count
  - Hints used count
  - Accuracy percentage
  - High score indicator

#### 5.4 Memory Ladder Mode
- Game start view
  - Ladder visualization (levels 1-10)
  - Level detail sheet (on hover/click)
  - Back button
- Game screen
  - Top bar (back button, set name, stats display)
  - Stats display (time remaining, score, progress, level)
  - Question card display (term only, no flip)
  - Answer options (multiple choice grid)
  - Round results sheet
- Level progression system
  - Pass condition (advance to next level)
  - Hold condition (stay at same level)
  - Fail condition (drop down a level)
- Round system
  - Round result sheet (cards answered, correct, accuracy, round result)
  - Round summary display
- Game end view
  - Final level reached
  - Total score
  - Play again button
  - Back to menu button

#### 5.5 Tic-Tac-Toe Mode
- Options screen (configured before session)
  - AI difficulty selection
  - Game mode preferences
- Game screen
  - 3x3 grid display
  - Question popup (before each move)
  - Answer input (typed with semantic matching)
  - Turn indicator
  - Game result display
- Gameplay components
  - Question popup (with answer evaluation)
  - Move validation
  - AI move system (adaptive difficulty)
  - Win/loss/draw detection
  - Remediation system (show answer if incorrect)
  - Automatic next game start
- Session results screen
  - Total games played
  - Win/Loss/Draw count
  - Average accuracy

---

### 6. Progress Tracking & Statistics

#### 6.1 Per-Mode Statistics
- Tab navigation (Blocks, TicTacToe, Memory Ladder, Quiz, Review)
- Set selector (All Sets or specific set)
- Flashcard Review Statistics
  - Total sessions
  - Cards reviewed
  - Correct count
  - Average accuracy
  - Session list with detail view
- Quiz Statistics
  - Total sessions
  - Total questions
  - Correct count
  - Average accuracy
  - Session list with detail view
- Blocks Statistics
  - Total sessions
  - Best score
  - Average score
  - Total blocks placed
  - Total lines cleared
  - Total hints used
  - Question performance (accuracy, correct/total)
  - Placement heat map
  - Score progression chart
  - Session list with detail view
- Memory Ladder Statistics
  - Total sessions
  - Total rounds
  - Highest level reached
  - Average level
  - Total score
  - Average score
  - Level achievement section
  - Session list with detail view
- Tic-Tac-Toe Statistics
  - Total sessions
  - Total games
  - Wins
  - Losses
  - Draws
  - Win rate
  - Average accuracy
  - Average moves
  - Session list with detail view

#### 6.2 Data Storage
- Local storage
  - Flashcard set JSON files
  - User settings
  - Media files
- Database storage
  - User accounts
  - Progress tracking
  - Session history
  - Achievement data
  - Set organization

---

### 7. Search Functionality

#### 7.1 Search Bar
- Search input field
- Search icon
- Clear button
- Search suggestions

#### 7.2 Search Results
- Results dropdown
  - Matching sets display
  - Matching folders display
  - Folder path indicators
- Result highlighting
- Result navigation

#### 7.3 Search Features
- Instant search
- Keyword matching
- Folder hierarchy search
- Set name search

---

### 8. Achievements System

#### 8.1 Achievement Display
- Filter selector (All, Earned, Locked)
- Summary section
  - Earned count and percentage
  - Total points display
- Achievement grid/list
- Achievement categories
  - Onboarding
  - Per game mode
  - Overall progress
- Achievement details
  - Achievement icon
  - Achievement name
  - Achievement description
  - Points value
  - Unlock date (for earned achievements)

#### 8.2 Achievement Types
- Onboarding Achievements
  - First login
  - First set created
  - First session completed
- Game Mode Achievements
  - First session (each mode)
  - Perfect scores
  - Session milestones
  - Accuracy milestones
- Progress Achievements
  - Question count milestones
  - Time milestones
  - Streak milestones
  - Variety achievements

#### 8.3 Achievement Notification
- Notification popup
- Achievement icon display
- Achievement name display
- Celebration animation
- Points earned display

---

### 9. Account Settings

#### 9.1 Account Management
- Profile header
  - Profile picture display
  - Profile picture upload button
- Username change
  - Current username display
  - New username input
  - Uniqueness validation
  - Save button
- Password change
  - Current password input
  - New password input
  - Password strength indicator
  - Confirm password input
  - Save button

#### 9.2 Appearance Settings
- Theme selection
  - Light mode toggle
  - Dark mode toggle
  - Theme preview

#### 9.3 Notifications Settings
- Notifications enabled toggle
- Daily study reminders toggle
- Streak reminders toggle
- Reminder time picker
- Weekend reminders toggle

#### 9.4 Sound Settings
- Enable Sound Effects toggle
- System Sounds toggle (when sound effects enabled)
  - Play sounds for moving items, copying, pasting, etc.
- Game Mode Sounds section (when sound effects enabled)
  - Quiz sounds toggle
  - Blocks sounds toggle
  - TicTacToe sounds toggle
  - Memory Ladder sounds toggle
  - Flashcard Review sounds toggle

#### 9.5 Account Actions
- Delete account option
- Log out button
- Log out confirmation alert

---

## Component Relationships

### Navigation Flow
- Welcome Screen → Login Screen
- Login Screen → Home Screen or Create Account Screen
- Create Account Screen → Login Screen (after successful creation)
- Home Screen → All major sections (Home/Overview, All Sets, New Cards, Stats, Achievements, Settings)
- All Sets → Study Modes (via Open action)
- Study Modes → Session Results → Back to Home

### Data Flow
- User actions → Component updates → Database/File storage
- Storage → Component data loading → Display updates
- Study sessions → Progress tracking → Statistics updates
- Study sessions → Achievement evaluation → Achievement unlocks

### Feature Integration
- All study modes integrate with Progress Tracking
- All study modes can trigger Achievement unlocks
- All Sets management integrates with Search functionality
- Flashcard creation integrates with Set management
- Statistics integrate with all study modes
