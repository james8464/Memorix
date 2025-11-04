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
- Username input field
- Password reset instructions
- Submit button

---

### 2. Home Screen & Main Navigation

#### 2.1 Overview Dashboard
- Recent activity summary
- Quick statistics display
  - Total cards count
  - Total sets count
  - Sessions completed
- Quick start buttons
- Progress indicators

#### 2.2 All Decks Section
- Search bar
- Column browser (folder navigation)
- Detail pane
- Bottom toolbar
- Set management interface

#### 2.3 New Cards Section
- Set selector
- Flashcard editor
- Card list view

#### 2.4 Stats Section
- Overview statistics
- Per-mode statistics
- Per-set statistics
- Session history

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

#### 3.1 All Decks Interface Components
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
  - Flashcard display
  - Term/definition reveal button
  - Evaluation buttons (Easy/Good/Hard/Incorrect)
  - Progress indicator
  - Timer display
- Session results screen
  - Total cards reviewed
  - Accuracy percentage
  - Cards scheduled count
  - Review summary
- Spaced Repetition System
  - Card scheduling algorithm
  - Difficulty adjustment
  - Review date calculation

#### 5.2 Quiz Mode
- Quiz options screen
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
  - Question display
  - Answer input/selection
  - Submit button
  - Progress indicator
  - Timer display
- Answer evaluation
  - Exact match detection
  - Semantic similarity matching
  - Feedback display
- Quiz results screen
  - Score display
  - Accuracy percentage
  - Time taken
  - Question breakdown

#### 5.3 Blocks Game Mode
- Game screen
  - Grid display (10x10)
  - Block shapes palette
  - Question display area
  - Score display
  - Lines cleared counter
- Gameplay components
  - Question display
  - Answer input
  - Block placement system
  - Line clearing detection
  - Hint system
- Game results screen
  - Final score
  - Blocks placed count
  - Lines cleared count
  - Hints used count
  - Accuracy percentage
  - High score indicator

#### 5.4 Memory Ladder Mode
- Game screen
  - Level indicator
  - Progress bar
  - Question display
  - Answer input
  - Timer display
- Level progression system
  - Pass condition
  - Hold condition
  - Fail condition
- Round system
  - Round display
  - Round statistics
  - Level completion screen
- Session results screen
  - Highest level reached
  - Total rounds completed
  - Average accuracy
  - Total score

#### 5.5 Tic-Tac-Toe Mode
- Options screen
  - AI difficulty selection
  - Game mode preferences
- Game screen
  - 3x3 grid display
  - Question display
  - Answer input
  - Turn indicator
- Gameplay components
  - Move validation
  - AI move system
  - Win/loss detection
  - Remediation system
- Session results screen
  - Total games played
  - Win/Loss/Draw count
  - Average accuracy
  - Average question time

---

### 6. Progress Tracking & Statistics

#### 6.1 Statistics Overview
- Overall statistics
  - Total sessions
  - Total cards reviewed
  - Overall accuracy
  - Total time spent
- Quick stats cards
- Progress trends

#### 6.2 Per-Mode Statistics
- Tab navigation (Blocks, TicTacToe, Memory Ladder, Quiz, Review)
- Set selector (All Sets or specific set)
- Flashcard Review Statistics
  - Total sessions
  - Cards reviewed
  - Accuracy percentage
  - Average time per card
- Quiz Statistics
  - Total sessions
  - Questions answered
  - Accuracy percentage
  - Average quiz duration
- Blocks Statistics
  - Total sessions
  - High score
  - Average score
  - Total blocks placed
- Memory Ladder Statistics
  - Total sessions
  - Highest level reached
  - Average level
  - Total rounds
- Tic-Tac-Toe Statistics
  - Total sessions
  - Games played
  - Win rate
  - Average accuracy

#### 6.3 Per-Set Statistics
- Set selector
- Set performance metrics
  - Cards in set
  - Cards reviewed
  - Accuracy for set
  - Last reviewed date
- Session history
  - Session list
  - Session details view
  - Session breakdown

#### 6.4 Data Storage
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
- Sound effects toggle
- Sound volume slider
- Notification sounds toggle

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
- Home Screen → All major sections (Home/Overview, All Decks, New Cards, Stats, Achievements, Settings)
- All Decks → Study Modes (via Open action)
- Study Modes → Session Results → Back to Home

### Data Flow
- User actions → Component updates → Database/File storage
- Storage → Component data loading → Display updates
- Study sessions → Progress tracking → Statistics updates
- Study sessions → Achievement evaluation → Achievement unlocks

### Feature Integration
- All study modes integrate with Progress Tracking
- All study modes can trigger Achievement unlocks
- Set management integrates with Search functionality
- Flashcard creation integrates with Set management
- Statistics integrate with all study modes
