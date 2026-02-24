# Memorix Testing Video Plan

This plan maps every objective entry in `Writeup/Testing.md` (Section 4.4.1) to concrete recording evidence.
Use full-screen capture, calm pacing, and explicit proof holds.

### Intro Slide Text
Memorix - Testing Demonstration

Objective IDs are timestamp-mapped to the traceability matrix
UI behaviour, persistence state, and algorithm correctness are verified

## Presentation Layer Design (Apple Style)

- Recording philosophy: Show -> Pause -> Explain -> Continue
- Visual rules: calm pacing, no decorative transitions, no zoom spam, no cursor circling
- Capture settings: full-screen windows, clean desktop, 30fps, consistent audio level
- Slide style spec:
  - background: very light grey or white
  - typography: SF Pro (or similar)
  - centered headings, minimal supporting text
- Every main objective family ends with two slides:
  - Section Complete - Objectives Verified
  - Next - <next family>

⸻

## Voiceover System (AI Narration)

- Tool options: ElevenLabs, Adobe Podcast, CapCut AI voice, or built-in editor narration
- Tone: calm, neutral, slightly slow, British voice is acceptable
- Pacing:
  - avoid repeated openings
  - avoid filler
  - use short proof-focused statements
- Silence:
  - hold 2-3 seconds after key UI outcomes
  - hold 2-3 seconds after DB/query evidence

⸻

## Standard Proof Pattern

- [ACTIVE] perform the action for the objective
- [PAUSE 2s] hold the successful UI state
- show persistence layer evidence if applicable
- [PAUSE 2s] hold persistence/query evidence

This pattern is the default for all objectives. Objective blocks only list deviations.

⸻

## Intro (Slide)

- Slide text:
  - Memorix - Testing Demonstration
  - Objective IDs are timestamp-mapped to the traceability matrix
  - UI behaviour, persistence state, and algorithm correctness are verified
- Voiceover:
  "In this video, each objective is linked to a timestamp so the evidence is easy to trace. Along the way, we show interface behaviour, stored state, and deterministic checks where they matter."
- Screen:
  - [CUT TO SLIDE] intro card
  - [PAUSE 1s] hold title
  - [ACTIVE] begin section A

⸻

## Section Transition Slide Templates

### Template 1 - Section complete summary
- Slide title: <Section Name> - Objectives Verified
- Subtitle: section complete
- Objective list format: compact IDs in one or two columns
- Voiceover:
  "This section is complete, and every listed ID on screen has matching timestamped evidence."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 2s]

### Template 2 - Next section preview
- Slide title: Next - <Next Family Name>
- Subtitle: upcoming objective range
- Objective list format: start ID -> end ID with key sub-IDs
- Voiceover:
  "Next up is <Next Family Name>."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 2s]
  - [ACTIVE]

⸻

## Segment A - User Account System (UA)

### Segment A - Section Intro Slide
- Slide text:
  - User Account System
  - Objectives: UA-1 -> UA-4.1
- Voiceover:
  "We begin with user accounts, covering sign-up, login state, and account lifecycle checks."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment A - Section Outro Slides
- Slide 1: User Account System - Objectives Verified
  - IDs: UA-1, UA-1.1 to UA-1.6, UA-2, UA-2.1 to UA-2.5, UA-3, UA-3.1, UA-4, UA-4.1
  - Voiceover:
    "That closes user accounts, with each result matched to persisted state."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Flashcard Set & Folder System
  - IDs: FS-1 -> FS-4.4
  - Voiceover:
    "Next up: Flashcard Sets and Folders."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment B - Flashcard Set & Folder System (FS)

### Segment B - Section Intro Slide
- Slide text:
  - Flashcard Set & Folder System
  - Objectives: FS-1 -> FS-4.4
- Voiceover:
  "This section focuses on set creation, folder structure, and export behaviour."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment B - Section Outro Slides
- Slide 1: Flashcard Set & Folder System - Objectives Verified
  - IDs: FS-1, FS-1.1 to FS-1.4, FS-2, FS-2.1 to FS-2.4, FS-3, FS-3.1 to FS-3.3, FS-4, FS-4.1 to FS-4.4
  - Voiceover:
    "Set and folder checks are complete, including file and database consistency."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Flashcard Content & Generation
  - IDs: FC-1 -> FC-4.5
  - Voiceover:
    "Next up: Flashcard Content and Generation."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment C - Flashcard Content & Generation (FC)

### Segment C - Section Intro Slide
- Slide text:
  - Flashcard Content & Generation
  - Objectives: FC-1 -> FC-4.5
- Voiceover:
  "Here we cover content workflows, from manual editing through parsing and generation."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment C - Section Outro Slides
- Slide 1: Flashcard Content & Generation - Objectives Verified
  - IDs: FC-1, FC-1.1, FC-1.2, FC-2, FC-2.1 to FC-2.3, FC-3, FC-3.1 to FC-3.5, FC-4, FC-4.1 to FC-4.5
  - Voiceover:
    "Content objectives are complete, with outputs matched against saved state."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Game Modes
  - IDs: GM-1 -> GM-5.1
  - Voiceover:
    "Next up: Game Modes."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment D - Game Modes (GM)

### Segment D - Section Intro Slide
- Slide text:
  - Game Modes
  - Objectives: GM-1 -> GM-5.1
- Voiceover:
  "This section walks through the game modes, including adaptive behaviour and scoring outcomes."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment D - Section Outro Slides
- Slide 1: Game Modes - Objectives Verified
  - IDs: GM-1, GM-1.1, GM-1.2, GM-2, GM-2.1 to GM-2.4, GM-3, GM-3.1 to GM-3.3, GM-4, GM-4.1, GM-4.2, GM-5, GM-5.1
  - Voiceover:
    "Game mode coverage is complete, with summaries and stored results aligned."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Scheduling Logic
  - IDs: SS-1 -> SS-2.3
  - Voiceover:
    "Next up: Scheduling Logic."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment E - Scheduling Logic (SS)

### Segment E - Section Intro Slide
- Slide text:
  - Scheduling Logic
  - Objectives: SS-1 -> SS-2.3
- Voiceover:
  "Now we validate scheduling logic, using deterministic interval and due-date checks."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment E - Section Outro Slides
- Slide 1: Scheduling Logic - Objectives Verified
  - IDs: SS-1, SS-2, SS-2.1, SS-2.3
  - Voiceover:
    "Scheduling checks are complete, with repeatable outputs across controlled inputs."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Statistics & Analytics
  - IDs: ST-1 -> ST-4.1
  - Voiceover:
    "Next up: Statistics and Analytics."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment F - Statistics & Analytics (ST)

### Segment F - Section Intro Slide
- Slide text:
  - Statistics & Analytics
  - Objectives: ST-1 -> ST-4.1
- Voiceover:
  "This section verifies calculated accuracy, trend behaviour, and cumulative totals."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment F - Section Outro Slides
- Slide 1: Statistics & Analytics - Objectives Verified
  - IDs: ST-1, ST-1.2, ST-2, ST-2.1 to ST-2.4, ST-3, ST-3.1 to ST-3.3, ST-4, ST-4.1
  - Voiceover:
    "Statistics coverage is complete, with UI metrics matching stored aggregates."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Achievements
  - IDs: AC-1 -> AC-5.2
  - Voiceover:
    "Next up: Achievements."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment G - Achievements (AC)

### Segment G - Section Intro Slide
- Slide text:
  - Achievements
  - Objectives: AC-1 -> AC-5.2
- Voiceover:
  "We now move to achievements, focusing on threshold logic and progression state."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment G - Section Outro Slides
- Slide 1: Achievements - Objectives Verified
  - IDs: AC-1, AC-1.1, AC-2, AC-2.1 to AC-2.4, AC-3, AC-3.1, AC-3.2, AC-4, AC-4.1 to AC-4.3, AC-5, AC-5.1, AC-5.2
  - Voiceover:
    "Achievement checks are complete, including unlock integrity and duplicate prevention."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Search
  - IDs: SR-1 -> SR-1.3
  - Voiceover:
    "Next up: Search."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment H - Search (SR)

### Segment H - Section Intro Slide
- Slide text:
  - Search
  - Objectives: SR-1 -> SR-1.3
- Voiceover:
  "This section covers unified search, live updates, and ranking behaviour."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment H - Section Outro Slides
- Slide 1: Search - Objectives Verified
  - IDs: SR-1, SR-1.1, SR-1.2, SR-1.3
  - Voiceover:
    "Search objectives are complete, with deterministic ranking evidence captured."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Settings
  - IDs: SP-1 -> SP-2.1
  - Voiceover:
    "Next up: Settings."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment I - Settings (SP)

### Segment I - Section Intro Slide
- Slide text:
  - Settings
  - Objectives: SP-1 -> SP-2.1
- Voiceover:
  "Here we verify settings, including reminder timing and sound controls."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment I - Section Outro Slides
- Slide 1: Settings - Objectives Verified
  - IDs: SP-1, SP-1.1, SP-1.2, SP-2, SP-2.1
  - Voiceover:
    "Settings checks are complete, with preference persistence confirmed."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Streak Tracking
  - IDs: SK-1 -> SK-1.3
  - Voiceover:
    "Next up: Streak Tracking."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Segment J - Streak Tracking (SK)

### Segment J - Section Intro Slide
- Slide text:
  - Streak Tracking
  - Objectives: SK-1 -> SK-1.3
- Voiceover:
  "Finally, we validate streak tracking across daily continuity and stored counters."
- Screen:
  - [CUT TO SLIDE]
  - [PAUSE 1s]
  - [ACTIVE]

### Segment J - Section Outro Slides
- Slide 1: Streak Tracking - Objectives Verified
  - IDs: SK-1, SK-1.1, SK-1.2, SK-1.3
  - Voiceover:
    "Streak coverage is complete, with displayed values matched to stored counters."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]
- Slide 2: Next - Outro
  - IDs: all families complete
  - Voiceover:
    "All objective families are now complete, with timestamped evidence ready for review."
  - Screen:
    - [CUT TO SLIDE]
    - [PAUSE 2s]

⸻

## Proof Moments (Apple pacing)

- After a successful UI event, hold still for 2 seconds
- After DB query result appears, hold for 2 seconds
- Cursor remains still during proof holds
- Use subtle pointer movement only when necessary

## On-screen Overlays

- Keep overlays minimal: `Objective FS-3.2` plus a short title
- Font: SF Pro or similar
- Position: bottom-left or centred, kept consistent for the entire video
- Duration: 2-3 seconds with soft fade
- Show one objective overlay at a time

## Objective Blocks (in matrix order)



### Objective UA-1
- Objective title: Account Creation
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. Show full registration workflow from empty form to logged-in landing screen.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective UA-1 - Account Creation

⸻
**Voiceover (Objective)**
"We show full registration workflow from empty form to logged-in landing screen. Once that is shown, state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-1.1
- Objective title: Allow user to create new accounts
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. Submit valid details (`video_user_01`, strong password) and show account creation success.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective UA-1.1 - Allow user to create new accounts

⸻
**Voiceover (Objective)**
"We submit valid details (`video_user_01`, strong password) and confirm account creation success. After that, a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-1.2
- Objective title: Validate username requirements
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. Enter invalid usernames (`ab`, `name with space`) and show inline rejection.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective UA-1.2 - Validate username requirements

⸻
**Voiceover (Objective)**
"At this point, we enter invalid usernames (`ab`, `name with space`) and confirm inline rejection. The key result is that invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-1.3
- Objective title: Validate password strength
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. Enter weak password then strong password; show rule checks transition to valid.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Blocked paths leave stored state unchanged.
- Overlay text required: Objective UA-1.3 - Validate password strength

⸻
**Voiceover (Objective)**
"Here we enter weak password then strong password; show rule checks transition to valid, then pause on the outcome. What should hold true is that blocked paths leave stored state unchanged."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-1.4
- Objective title: Hash passwords before storage
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. After create, open DB and show stored password is hashed text, not plaintext.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Only valid input is committed to storage.
- Overlay text required: Objective UA-1.4 - Hash passwords before storage

⸻
**Voiceover (Objective)**
"This step runs through after create, open DB and confirm stored password is hashed text, not plaintext. By the end, only valid input is committed to storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-1.5
- Objective title: Store user credentials in local database
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. Refresh `users` table and show credential fields persisted after app relaunch.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective UA-1.5 - Store user credentials in local database

⸻
**Voiceover (Objective)**
"We move through refresh `users` table and confirm credential fields persisted after app relaunch and hold the evidence. The expected result is that state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-1.6
- Objective title: Prevent duplicate usernames
- Grouped recording segment: Segment A1 - Account creation and validation
- Recording instruction: Record the Create Account screen from empty form to successful registration. In the same take, try one invalid username, one weak password, and one duplicate username. Attempt second signup with same username and show no additional row inserted.
- Backend/state inspection: After each submit attempt, inspect `users` in SQLite and show whether a new row was inserted or blocked.
- Tool(s): Memorix app + DB Browser for SQLite (or `sqlite3` in Terminal) + Xcode console for visible error text
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective UA-1.6 - Prevent duplicate usernames

⸻
**Voiceover (Objective)**
"In this check, we attempt second signup with same username and confirm no additional row inserted. The proof on screen is that invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective UA-2
- Objective title: Login System
- Grouped recording segment: Segment A2 - Login session lifecycle
- Recording instruction: Record valid and invalid sign-in attempts, toggle Remember Me, restart the app, then log out. Record complete sign-in, remembered-session restore, and logout cycle.
- Backend/state inspection: Inspect session/login storage in SQLite before and after logout to show state is persisted then cleared.
- Tool(s): Memorix app + DB Browser/Terminal SQL + macOS relaunch sequence
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective UA-2 - Login System

⸻
**Voiceover (Objective)**
"Record complete sign-in, remembered-session restore, and logout cycle. The state should then show that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-2.1
- Objective title: Authenticate users with their username and password
- Grouped recording segment: Segment A2 - Login session lifecycle
- Recording instruction: Record valid and invalid sign-in attempts, toggle Remember Me, restart the app, then log out. Try one invalid login then one valid login and show exact UI response.
- Backend/state inspection: Inspect session/login storage in SQLite before and after logout to show state is persisted then cleared.
- Tool(s): Memorix app + DB Browser/Terminal SQL + macOS relaunch sequence
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Blocked paths leave stored state unchanged.
- Overlay text required: Objective UA-2.1 - Authenticate users with their username and password

⸻
**Voiceover (Objective)**
"Next we try one invalid login then one valid login and confirm exact UI response. What matters is that blocked paths leave stored state unchanged."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-2.2
- Objective title: Support “Remember Me” functionality
- Grouped recording segment: Segment A2 - Login session lifecycle
- Recording instruction: Record valid and invalid sign-in attempts, toggle Remember Me, restart the app, then log out. Toggle Remember Me on/off and show persisted preference changes.
- Backend/state inspection: Inspect session/login storage in SQLite before and after logout to show state is persisted then cleared.
- Tool(s): Memorix app + DB Browser/Terminal SQL + macOS relaunch sequence
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective UA-2.2 - Support “Remember Me” functionality

⸻
**Voiceover (Objective)**
"For this part, we toggle Remember Me on/off and confirm persisted preference changes. The outcome we confirm is that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-2.3
- Objective title: Persist login state across app sessions
- Grouped recording segment: Segment A2 - Login session lifecycle
- Recording instruction: Record valid and invalid sign-in attempts, toggle Remember Me, restart the app, then log out. Relaunch app and show login state remains when expected.
- Backend/state inspection: Inspect session/login storage in SQLite before and after logout to show state is persisted then cleared.
- Tool(s): Memorix app + DB Browser/Terminal SQL + macOS relaunch sequence
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Persisted values remain correct after refresh or relaunch.
- Overlay text required: Objective UA-2.3 - Persist login state across app sessions

⸻
**Voiceover (Objective)**
"We relaunch app and confirm login state remains when expected. Once that is shown, persisted values remain correct after refresh or relaunch."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-2.4
- Objective title: Auto-login for remembered users
- Grouped recording segment: Segment A2 - Login session lifecycle
- Recording instruction: Record valid and invalid sign-in attempts, toggle Remember Me, restart the app, then log out. Launch app with remembered account and capture direct auto-entry to home.
- Backend/state inspection: Inspect session/login storage in SQLite before and after logout to show state is persisted then cleared.
- Tool(s): Memorix app + DB Browser/Terminal SQL + macOS relaunch sequence
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective UA-2.4 - Auto-login for remembered users

⸻
**Voiceover (Objective)**
"We launch app with remembered account and review direct auto-entry to home. After that, expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-2.5
- Objective title: Clear login state on logout
- Grouped recording segment: Segment A2 - Login session lifecycle
- Recording instruction: Record valid and invalid sign-in attempts, toggle Remember Me, restart the app, then log out. Log out and show session/token state cleared and login screen restored.
- Backend/state inspection: Inspect session/login storage in SQLite before and after logout to show state is persisted then cleared.
- Tool(s): Memorix app + DB Browser/Terminal SQL + macOS relaunch sequence
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Only valid input is committed to storage.
- Overlay text required: Objective UA-2.5 - Clear login state on logout

⸻
**Voiceover (Objective)**
"At this point, we log out and confirm session/token state cleared and login screen restored. The key result is that only valid input is committed to storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-3
- Objective title: Account management
- Grouped recording segment: Segment A3 - Account management
- Recording instruction: Open account management, run forgot-password workflow, and complete a controlled password update path. Open account management screen and show available recovery/update controls.
- Backend/state inspection: Show password hash field changed in `users` without exposing plaintext.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective UA-3 - Account management

⸻
**Voiceover (Objective)**
"Here we open account management screen and confirm available recovery/update controls, then pause on the outcome. What should hold true is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-3.1
- Objective title: Provide forgot password functionality
- Grouped recording segment: Segment A3 - Account management
- Recording instruction: Open account management, run forgot-password workflow, and complete a controlled password update path. Run forgot-password flow using known username + recovery code and show reset path.
- Backend/state inspection: Show password hash field changed in `users` without exposing plaintext.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective UA-3.1 - Provide forgot password functionality

⸻
**Voiceover (Objective)**
"This step runs through run forgot-password flow using known username + recovery code and confirm reset path. By the end, invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective UA-4
- Objective title: Account deletion
- Grouped recording segment: Segment A4 - Account deletion
- Recording instruction: Open delete-account action from settings/profile and record the confirmation step. Navigate to delete-account pathway from settings/profile.
- Backend/state inspection: Show user row removed and app returns to unauthenticated state.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Finder for user folder removal check
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective UA-4 - Account deletion

⸻
**Voiceover (Objective)**
"We move through navigate to delete-account pathway from settings/profile and hold the evidence. The expected result is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective UA-4.1
- Objective title: Provide delete option
- Grouped recording segment: Segment A4 - Account deletion
- Recording instruction: Open delete-account action from settings/profile and record the confirmation step. Capture delete option visibility and accessibility in account controls.
- Backend/state inspection: Show user row removed and app returns to unauthenticated state.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Finder for user folder removal check
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Blocked paths leave stored state unchanged.
- Overlay text required: Objective UA-4.1 - Provide delete option

⸻
**Voiceover (Objective)**
"In this check, we capture delete option visibility and accessibility in account controls. The proof on screen is that blocked paths leave stored state unchanged."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-1
- Objective title: Set creation
- Grouped recording segment: Segment B1 - Set and folder creation
- Recording instruction: Create sets and folders with deterministic names: `VideoSet_A`, `VideoSet_B`, `Folder_A`, `Folder_A/Folder_B`. Show set and folder creation flow in one continuous recording.
- Backend/state inspection: Show new set files and metadata rows created.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective FS-1 - Set creation

⸻
**Voiceover (Objective)**
"We show set and folder creation flow in one continuous recording. The state should then show that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-1.1
- Objective title: Create new flashcard sets
- Grouped recording segment: Segment B1 - Set and folder creation
- Recording instruction: Create sets and folders with deterministic names: `VideoSet_A`, `VideoSet_B`, `Folder_A`, `Folder_A/Folder_B`. Create new set `VideoSet_A` and confirm it appears immediately.
- Backend/state inspection: Show new set files and metadata rows created.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective FS-1.1 - Create new flashcard sets

⸻
**Voiceover (Objective)**
"Next we create new set `VideoSet_A` and confirm it appears immediately. What matters is that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-1.2
- Objective title: Name flashcard sets
- Grouped recording segment: Segment B1 - Set and folder creation
- Recording instruction: Create sets and folders with deterministic names: `VideoSet_A`, `VideoSet_B`, `Folder_A`, `Folder_A/Folder_B`. Assign explicit set name and show title persists after reopen.
- Backend/state inspection: Show new set files and metadata rows created.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective FS-1.2 - Name flashcard sets

⸻
**Voiceover (Objective)**
"For this part, we assign explicit set name and confirm title persists after reopen. The outcome we confirm is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-1.3
- Objective title: Organise sets in folders
- Grouped recording segment: Segment B1 - Set and folder creation
- Recording instruction: Create sets and folders with deterministic names: `VideoSet_A`, `VideoSet_B`, `Folder_A`, `Folder_A/Folder_B`. Place set inside `Folder_A` and show folder assignment in UI.
- Backend/state inspection: Show new set files and metadata rows created.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective FS-1.3 - Organise sets in folders

⸻
**Voiceover (Objective)**
"We place set inside `Folder_A` and confirm folder assignment in UI. Once that is shown, interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-1.4
- Objective title: Create nested folder structures
- Grouped recording segment: Segment B1 - Set and folder creation
- Recording instruction: Create sets and folders with deterministic names: `VideoSet_A`, `VideoSet_B`, `Folder_A`, `Folder_A/Folder_B`. Create nested folder `Folder_A/Folder_B` and show hierarchy tree.
- Backend/state inspection: Show new set files and metadata rows created.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: The change is committed once with no duplicate state write.
- Overlay text required: Objective FS-1.4 - Create nested folder structures

⸻
**Voiceover (Objective)**
"We create nested folder `Folder_A/Folder_B` and confirm hierarchy tree. After that, the change is committed once with no duplicate state write."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-2
- Objective title: Set organisation
- Grouped recording segment: Segment B2 - Set organisation actions
- Recording instruction: Show list view, rename one set, then move it between folders. Run organisation actions (view/rename/move) without leaving recording.
- Backend/state inspection: Confirm filename/path and metadata update together.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective FS-2 - Set organisation

⸻
**Voiceover (Objective)**
"At this point, we run organisation actions (view/rename/move) without leaving recording. The key result is that expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-2.1
- Objective title: View all sets in a list
- Grouped recording segment: Segment B2 - Set organisation actions
- Recording instruction: Show list view, rename one set, then move it between folders. Open all sets list and show complete items visible.
- Backend/state inspection: Confirm filename/path and metadata update together.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Expected behaviour is visible and state-aligned.
- Overlay text required: Objective FS-2.1 - View all sets in a list

⸻
**Voiceover (Objective)**
"Here we open all sets list and confirm complete items visible, then pause on the outcome. What should hold true is that expected behaviour is visible and state-aligned."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-2.2
- Objective title: Organise sets by folders
- Grouped recording segment: Segment B2 - Set organisation actions
- Recording instruction: Show list view, rename one set, then move it between folders. Expand folder view and show sets grouped correctly by folder.
- Backend/state inspection: Confirm filename/path and metadata update together.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: On-screen behaviour remains consistent with stored data.
- Overlay text required: Objective FS-2.2 - Organise sets by folders

⸻
**Voiceover (Objective)**
"This step runs through expand folder view and confirm sets grouped correctly by folder. By the end, on-screen behaviour remains consistent with stored data."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-2.3
- Objective title: Rename sets
- Grouped recording segment: Segment B2 - Set organisation actions
- Recording instruction: Show list view, rename one set, then move it between folders. Rename `VideoSet_A` to `VideoSet_A_Renamed` and show update in list and file.
- Backend/state inspection: Confirm filename/path and metadata update together.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Visible output and persisted state update together.
- Overlay text required: Objective FS-2.3 - Rename sets

⸻
**Voiceover (Objective)**
"We move through rename `VideoSet_A` to `VideoSet_A_Renamed` and confirm update in list and file and hold the evidence. The expected result is that visible output and persisted state update together."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-2.4
- Objective title: Move sets between folders
- Grouped recording segment: Segment B2 - Set organisation actions
- Recording instruction: Show list view, rename one set, then move it between folders. Move set from `Folder_A` to `Folder_B` and show updated path/metadata.
- Backend/state inspection: Confirm filename/path and metadata update together.
- Tool(s): Memorix app + Finder + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective FS-2.4 - Move sets between folders

⸻
**Voiceover (Objective)**
"In this check, we move set from `Folder_A` to `Folder_B` and confirm updated path/metadata. The proof on screen is that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW FINDER] file and folder evidence

### Objective FS-3
- Objective title: Password Protection
- Grouped recording segment: Segment B3 - Item locking
- Recording instruction: Apply password lock to a set and a folder, then attempt open without password and with password. Show lock workflow on set and folder with blocked/opened states.
- Backend/state inspection: Show lock state persisted and access denied until correct password entry.
- Tool(s): Memorix app + DB Browser/Terminal SQL (hash/lock fields)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective FS-3 - Password Protection

⸻
**Voiceover (Objective)**
"We show lock workflow on set and folder with blocked/opened states. The state should then show that invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective FS-3.1
- Objective title: Password- protect flashcard sets
- Grouped recording segment: Segment B3 - Item locking
- Recording instruction: Apply password lock to a set and a folder, then attempt open without password and with password. Apply password to a set and show lock icon/state.
- Backend/state inspection: Show lock state persisted and access denied until correct password entry.
- Tool(s): Memorix app + DB Browser/Terminal SQL (hash/lock fields)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Blocked paths leave stored state unchanged.
- Overlay text required: Objective FS-3.1 - Password- protect flashcard sets

⸻
**Voiceover (Objective)**
"Next we apply password to a set and confirm lock icon/state. What matters is that blocked paths leave stored state unchanged."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective FS-3.2
- Objective title: Password- protect folders (protects all contents)
- Grouped recording segment: Segment B3 - Item locking
- Recording instruction: Apply password lock to a set and a folder, then attempt open without password and with password. Apply password to folder and show inherited lock on contained items.
- Backend/state inspection: Show lock state persisted and access denied until correct password entry.
- Tool(s): Memorix app + DB Browser/Terminal SQL (hash/lock fields)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Only valid input is committed to storage.
- Overlay text required: Objective FS-3.2 - Password- protect folders (protects all contents)

⸻
**Voiceover (Objective)**
"For this part, we apply password to folder and confirm inherited lock on contained items. The outcome we confirm is that only valid input is committed to storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective FS-3.3
- Objective title: Prompt for password when accessing locked items
- Grouped recording segment: Segment B3 - Item locking
- Recording instruction: Apply password lock to a set and a folder, then attempt open without password and with password. Attempt open locked item and capture password prompt before access.
- Backend/state inspection: Show lock state persisted and access denied until correct password entry.
- Tool(s): Memorix app + DB Browser/Terminal SQL (hash/lock fields)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective FS-3.3 - Prompt for password when accessing locked items

⸻
**Voiceover (Objective)**
"We attempt open locked item and review password prompt before access. Once that is shown, invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective FS-4
- Objective title: Set export
- Grouped recording segment: Segment B4 - Import/export/share
- Recording instruction: Import from structured notes, export JSON, and open the macOS share sheet. Cover import/export/share cycle with one known set.
- Backend/state inspection: Show generated JSON structure and exported file contents.
- Tool(s): Memorix app + Finder + TextEdit/VS Code for JSON preview
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: The change is committed once with no duplicate state write.
- Overlay text required: Objective FS-4 - Set export

⸻
**Voiceover (Objective)**
"Cover import/export/share cycle with one known set. After that, the change is committed once with no duplicate state write."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FS-4.1
- Objective title: Import flashcard sets from structured notes
- Grouped recording segment: Segment B4 - Import/export/share
- Recording instruction: Import from structured notes, export JSON, and open the macOS share sheet. Import structured notes into a new set and show card count created.
- Backend/state inspection: Show generated JSON structure and exported file contents.
- Tool(s): Memorix app + Finder + TextEdit/VS Code for JSON preview
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Visible output and persisted state update together.
- Overlay text required: Objective FS-4.1 - Import flashcard sets from structured notes

⸻
**Voiceover (Objective)**
"At this point, we import structured notes into a new set and confirm card count created. The key result is that visible output and persisted state update together."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FS-4.2
- Objective title: Export sets (JSON format)
- Grouped recording segment: Segment B4 - Import/export/share
- Recording instruction: Import from structured notes, export JSON, and open the macOS share sheet. Export selected set as JSON and show file generated in Finder.
- Backend/state inspection: Show generated JSON structure and exported file contents.
- Tool(s): Memorix app + Finder + TextEdit/VS Code for JSON preview
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective FS-4.2 - Export sets (JSON format)

⸻
**Voiceover (Objective)**
"Here we export selected set as JSON and confirm file generated in Finder, then pause on the outcome. What should hold true is that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FS-4.3
- Objective title: Share sets using macOS sharing services
- Grouped recording segment: Segment B4 - Import/export/share
- Recording instruction: Import from structured notes, export JSON, and open the macOS share sheet. Open macOS share sheet from exported set and show service options.
- Backend/state inspection: Show generated JSON structure and exported file contents.
- Tool(s): Memorix app + Finder + TextEdit/VS Code for JSON preview
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective FS-4.3 - Share sets using macOS sharing services

⸻
**Voiceover (Objective)**
"This step runs through open macOS share sheet from exported set and confirm service options. By the end, state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FS-4.4
- Objective title: Support standard flashcard JSON structure
- Grouped recording segment: Segment B4 - Import/export/share
- Recording instruction: Import from structured notes, export JSON, and open the macOS share sheet. Open exported JSON and show expected schema keys and field ordering.
- Backend/state inspection: Show generated JSON structure and exported file contents.
- Tool(s): Memorix app + Finder + TextEdit/VS Code for JSON preview
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective FS-4.4 - Support standard flashcard JSON structure

⸻
**Voiceover (Objective)**
"We move through open exported JSON and confirm expected schema keys and field ordering and hold the evidence. The expected result is that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-1
- Objective title: Manual flashcard creation
- Grouped recording segment: Segment C1 - Manual flashcard editing
- Recording instruction: Create cards manually, edit term text, and save. Show manual card creation workflow from blank card to saved set.
- Backend/state inspection: Reopen set and show edits persisted in file and app.
- Tool(s): Memorix app + Finder/JSON file viewer
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective FC-1 - Manual flashcard creation

⸻
**Voiceover (Objective)**
"In this check, we show manual card creation workflow from blank card to saved set. The proof on screen is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-1.1
- Objective title: Add flashcards manually
- Grouped recording segment: Segment C1 - Manual flashcard editing
- Recording instruction: Create cards manually, edit term text, and save. Add at least two new flashcards manually and save.
- Backend/state inspection: Reopen set and show edits persisted in file and app.
- Tool(s): Memorix app + Finder/JSON file viewer
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective FC-1.1 - Add flashcards manually

⸻
**Voiceover (Objective)**
"Add at least two new flashcards manually and save. The state should then show that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-1.2
- Objective title: Edit flashcard terms
- Grouped recording segment: Segment C1 - Manual flashcard editing
- Recording instruction: Create cards manually, edit term text, and save. Edit an existing term and show change reflected after reload.
- Backend/state inspection: Reopen set and show edits persisted in file and app.
- Tool(s): Memorix app + Finder/JSON file viewer
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective FC-1.2 - Edit flashcard terms

⸻
**Voiceover (Objective)**
"Next we edit an existing term and confirm change reflected after reload. What matters is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-2
- Objective title: Generate flashcards from structured notes
- Grouped recording segment: Segment C2 - Structured notes parsing
- Recording instruction: Paste deterministic lines into structured input and generate cards. Demonstrate parser handling for structured notes input.
- Backend/state inspection: Show parser output count and parsed term-definition pairs.
- Tool(s): Memorix app + source text file in editor
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: The change is committed once with no duplicate state write.
- Overlay text required: Objective FC-2 - Generate flashcards from structured notes

⸻
**Voiceover (Objective)**
"For this part, we demonstrate parser handling for structured notes input. The outcome we confirm is that the change is committed once with no duplicate state write."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective FC-2.1
- Objective title: Import flashcards from text input
- Grouped recording segment: Segment C2 - Structured notes parsing
- Recording instruction: Paste deterministic lines into structured input and generate cards. Paste deterministic raw text and generate cards from it.
- Backend/state inspection: Show parser output count and parsed term-definition pairs.
- Tool(s): Memorix app + source text file in editor
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Visible output and persisted state update together.
- Overlay text required: Objective FC-2.1 - Import flashcards from text input

⸻
**Voiceover (Objective)**
"We paste deterministic raw text and generate cards from it. Once that is shown, visible output and persisted state update together."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective FC-2.2
- Objective title: Parse various text formats
- Grouped recording segment: Segment C2 - Structured notes parsing
- Recording instruction: Paste deterministic lines into structured input and generate cards. Use mixed delimiters in one sample and show parser output still correct.
- Backend/state inspection: Show parser output count and parsed term-definition pairs.
- Tool(s): Memorix app + source text file in editor
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective FC-2.2 - Parse various text formats

⸻
**Voiceover (Objective)**
"We use mixed delimiters in one sample and confirm parser output still correct. After that, expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective FC-2.3
- Objective title: Support tab- separated values
- Grouped recording segment: Segment C2 - Structured notes parsing
- Recording instruction: Paste deterministic lines into structured input and generate cards. Use strict tab-separated lines and show exact term-definition split.
- Backend/state inspection: Show parser output count and parsed term-definition pairs.
- Tool(s): Memorix app + source text file in editor
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective FC-2.3 - Support tab- separated values

⸻
**Voiceover (Objective)**
"At this point, we use strict tab-separated lines and confirm exact term-definition split. The key result is that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective FC-3
- Objective title: Generate flashcards from unstructured notes (using LLM)
- Grouped recording segment: Segment C3 - LLM generation and document extraction
- Recording instruction: Run generation from text notes, then from a PDF and DOCX with known expected concepts. Run full LLM generation path with fixed notes and document inputs.
- Backend/state inspection: Show generated cards appear and can be saved; show model load status in console.
- Tool(s): Memorix app + Xcode console + sample PDF/DOCX
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 30s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective FC-3 - Generate flashcards from unstructured notes (using LLM)

⸻
**Voiceover (Objective)**
"Here we run full LLM generation path with fixed notes and document inputs, then pause on the outcome. What should hold true is that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW CONSOLE] runtime logs or inspected values

### Objective FC-3.1
- Objective title: Generate flashcards from text notes
- Grouped recording segment: Segment C3 - LLM generation and document extraction
- Recording instruction: Run generation from text notes, then from a PDF and DOCX with known expected concepts. Generate cards from a fixed paragraph and show resulting cards list.
- Backend/state inspection: Show generated cards appear and can be saved; show model load status in console.
- Tool(s): Memorix app + Xcode console + sample PDF/DOCX
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: The change is committed once with no duplicate state write.
- Overlay text required: Objective FC-3.1 - Generate flashcards from text notes

⸻
**Voiceover (Objective)**
"This step runs through generate cards from a fixed paragraph and confirm resulting cards list. By the end, the change is committed once with no duplicate state write."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW CONSOLE] runtime logs or inspected values

### Objective FC-3.2
- Objective title: Generate flashcards from an uploaded document
- Grouped recording segment: Segment C3 - LLM generation and document extraction
- Recording instruction: Run generation from text notes, then from a PDF and DOCX with known expected concepts. Upload a document and generate cards from extracted text.
- Backend/state inspection: Show generated cards appear and can be saved; show model load status in console.
- Tool(s): Memorix app + Xcode console + sample PDF/DOCX
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Visible output and persisted state update together.
- Overlay text required: Objective FC-3.2 - Generate flashcards from an uploaded document

⸻
**Voiceover (Objective)**
"We move through upload a document and generate cards from extracted text and hold the evidence. The expected result is that visible output and persisted state update together."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW CONSOLE] runtime logs or inspected values

### Objective FC-3.3
- Objective title: Support PDF document extraction
- Grouped recording segment: Segment C3 - LLM generation and document extraction
- Recording instruction: Run generation from text notes, then from a PDF and DOCX with known expected concepts. Upload known PDF sample and show extracted topics mapped into cards.
- Backend/state inspection: Show generated cards appear and can be saved; show model load status in console.
- Tool(s): Memorix app + Xcode console + sample PDF/DOCX
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour is visible and state-aligned.
- Overlay text required: Objective FC-3.3 - Support PDF document extraction

⸻
**Voiceover (Objective)**
"In this check, we upload known PDF sample and confirm extracted topics mapped into cards. The proof on screen is that expected behaviour is visible and state-aligned."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW CONSOLE] runtime logs or inspected values

### Objective FC-3.4
- Objective title: Support DOCX document extraction
- Grouped recording segment: Segment C3 - LLM generation and document extraction
- Recording instruction: Run generation from text notes, then from a PDF and DOCX with known expected concepts. Upload known DOCX sample and show extraction and generation succeeds.
- Backend/state inspection: Show generated cards appear and can be saved; show model load status in console.
- Tool(s): Memorix app + Xcode console + sample PDF/DOCX
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: On-screen behaviour remains consistent with stored data.
- Overlay text required: Objective FC-3.4 - Support DOCX document extraction

⸻
**Voiceover (Objective)**
"We upload known DOCX sample and confirm extraction and generation succeeds. The state should then show that on-screen behaviour remains consistent with stored data."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW CONSOLE] runtime logs or inspected values

### Objective FC-3.5
- Objective title: Use on-device large language model (LLM)
- Grouped recording segment: Segment C3 - LLM generation and document extraction
- Recording instruction: Run generation from text notes, then from a PDF and DOCX with known expected concepts. Capture on-device model load/use status in Xcode console during generation.
- Backend/state inspection: Show generated cards appear and can be saved; show model load status in console.
- Tool(s): Memorix app + Xcode console + sample PDF/DOCX
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective FC-3.5 - Use on-device large language model (LLM)

⸻
**Voiceover (Objective)**
"Next we capture on-device model load/use status in Xcode console during generation. What matters is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW CONSOLE] runtime logs or inspected values

### Objective FC-4
- Objective title: Media support
- Grouped recording segment: Segment C4 - Media handling
- Recording instruction: Attach image/audio/video to term and definition, then launch game mode to show playback/visibility. Show attachment and playback flow across creation and gameplay.
- Backend/state inspection: Confirm media references persist after save and reopen.
- Tool(s): Memorix app + Finder + game mode playback screens
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective FC-4 - Media support

⸻
**Voiceover (Objective)**
"For this part, we show attachment and playback flow across creation and gameplay. The outcome we confirm is that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-4.1
- Objective title: Attach images to terms & definitions
- Grouped recording segment: Segment C4 - Media handling
- Recording instruction: Attach image/audio/video to term and definition, then launch game mode to show playback/visibility. Attach image on term and definition sides and preview both.
- Backend/state inspection: Confirm media references persist after save and reopen.
- Tool(s): Memorix app + Finder + game mode playback screens
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective FC-4.1 - Attach images to terms & definitions

⸻
**Voiceover (Objective)**
"We attach image on term and definition sides and preview both. Once that is shown, a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-4.2
- Objective title: Attach audio files to terms & definitions
- Grouped recording segment: Segment C4 - Media handling
- Recording instruction: Attach image/audio/video to term and definition, then launch game mode to show playback/visibility. Attach audio files and play preview in editor/game mode.
- Backend/state inspection: Confirm media references persist after save and reopen.
- Tool(s): Memorix app + Finder + game mode playback screens
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: The change is committed once with no duplicate state write.
- Overlay text required: Objective FC-4.2 - Attach audio files to terms & definitions

⸻
**Voiceover (Objective)**
"We attach audio files and play preview in editor/game mode. After that, the change is committed once with no duplicate state write."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-4.3
- Objective title: Attach video files to terms & definitions
- Grouped recording segment: Segment C4 - Media handling
- Recording instruction: Attach image/audio/video to term and definition, then launch game mode to show playback/visibility. Attach video file and show inline playback support.
- Backend/state inspection: Confirm media references persist after save and reopen.
- Tool(s): Memorix app + Finder + game mode playback screens
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Visible output and persisted state update together.
- Overlay text required: Objective FC-4.3 - Attach video files to terms & definitions

⸻
**Voiceover (Objective)**
"At this point, we attach video file and confirm inline playback support. The key result is that visible output and persisted state update together."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-4.4
- Objective title: Support multiple image/audio/ video file formats
- Grouped recording segment: Segment C4 - Media handling
- Recording instruction: Attach image/audio/video to term and definition, then launch game mode to show playback/visibility. Repeat with different formats (e.g. png/jpg, m4a/wav, mp4/mov).
- Backend/state inspection: Confirm media references persist after save and reopen.
- Tool(s): Memorix app + Finder + game mode playback screens
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Expected behaviour is visible and state-aligned.
- Overlay text required: Objective FC-4.4 - Support multiple image/audio/ video file formats

⸻
**Voiceover (Objective)**
"Here we png/jpg, m4a/wav, mp4/mov), then pause on the outcome. What should hold true is that expected behaviour is visible and state-aligned."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective FC-4.5
- Objective title: Support media in all game modes
- Grouped recording segment: Segment C4 - Media handling
- Recording instruction: Attach image/audio/video to term and definition, then launch game mode to show playback/visibility. Open game modes and show attached media is visible/usable during play.
- Backend/state inspection: Confirm media references persist after save and reopen.
- Tool(s): Memorix app + Finder + game mode playback screens
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: On-screen behaviour remains consistent with stored data.
- Overlay text required: Objective FC-4.5 - Support media in all game modes

⸻
**Voiceover (Objective)**
"This step runs through open game modes and confirm attached media is visible/usable during play. By the end, on-screen behaviour remains consistent with stored data."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW FINDER] file and folder evidence

### Objective GM-1
- Objective title: Flashcard Review
- Grouped recording segment: Segment D1 - Flashcard review mode
- Recording instruction: Run a short review session with card flip and difficulty rating. Record flashcard review from first card to summary.
- Backend/state inspection: Show session summary and progress values written after completion.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective GM-1 - Flashcard Review

⸻
**Voiceover (Objective)**
"We move through record flashcard review from first card to summary and hold the evidence. The expected result is that state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-1.1
- Objective title: Display flashcards one at a time (term first, flip to see definition)
- Grouped recording segment: Segment D1 - Flashcard review mode
- Recording instruction: Run a short review session with card flip and difficulty rating. Show one card at a time and flip term to definition.
- Backend/state inspection: Show session summary and progress values written after completion.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective GM-1.1 - Display flashcards one at a time (term first, flip to see d...

⸻
**Voiceover (Objective)**
"In this check, we show one card at a time and flip term to definition. The proof on screen is that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-1.2
- Objective title: Support media display on both sides
- Grouped recording segment: Segment D1 - Flashcard review mode
- Recording instruction: Run a short review session with card flip and difficulty rating. Show media assets rendering on both term and definition sides.
- Backend/state inspection: Show session summary and progress values written after completion.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Expected behaviour is visible and state-aligned.
- Overlay text required: Objective GM-1.2 - Support media display on both sides

⸻
**Voiceover (Objective)**
"We show media assets rendering on both term and definition sides. The state should then show that expected behaviour is visible and state-aligned."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-2
- Objective title: Quiz
- Grouped recording segment: Segment D2 - Quiz mode
- Recording instruction: Run quiz with both typed and multiple-choice questions, with custom options enabled. Run quiz session to summary with adaptive and option toggles.
- Backend/state inspection: Show adaptive selection effect and summary persistence.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console for evaluator output
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective GM-2 - Quiz

⸻
**Voiceover (Objective)**
"Next we run quiz session to summary with adaptive and option toggles. What matters is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective GM-2.1
- Objective title: Present questions from flashcard set
- Grouped recording segment: Segment D2 - Quiz mode
- Recording instruction: Run quiz with both typed and multiple-choice questions, with custom options enabled. Show quiz questions sourced from chosen flashcard set.
- Backend/state inspection: Show adaptive selection effect and summary persistence.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console for evaluator output
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: On-screen behaviour remains consistent with stored data.
- Overlay text required: Objective GM-2.1 - Present questions from flashcard set

⸻
**Voiceover (Objective)**
"For this part, we show quiz questions sourced from chosen flashcard set. The outcome we confirm is that on-screen behaviour remains consistent with stored data."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective GM-2.2
- Objective title: Use adaptive flashcard selection
- Grouped recording segment: Segment D2 - Quiz mode
- Recording instruction: Run quiz with both typed and multiple-choice questions, with custom options enabled. Preload one overdue and one not-due card; show overdue/high-priority card appears first.
- Backend/state inspection: Show adaptive selection effect and summary persistence.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console for evaluator output
- Deterministic algorithm check: Deterministic input: create two cards where Card A is overdue and Card B is not due. Output to show: Card A appears earlier in quiz selection.
- Recording duration (approx): 22s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective GM-2.2 - Use adaptive flashcard selection

⸻
**Voiceover (Objective)**
"We preload one overdue and one not-due card; show overdue/high-priority card appears first with fixed inputs, then run the same input again. If both passes match, repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective GM-2.3
- Objective title: Support typed answer input and multiple choice options
- Grouped recording segment: Segment D2 - Quiz mode
- Recording instruction: Run quiz with both typed and multiple-choice questions, with custom options enabled. Show typed answer question then multiple-choice question in same run.
- Backend/state inspection: Show adaptive selection effect and summary persistence.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console for evaluator output
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective GM-2.3 - Support typed answer input and multiple choice options

⸻
**Voiceover (Objective)**
"We show typed answer question then multiple-choice question in same run. After that, interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective GM-2.4
- Objective title: Allow customisation of quiz options (shuffle, question count, question types)
- Grouped recording segment: Segment D2 - Quiz mode
- Recording instruction: Run quiz with both typed and multiple-choice questions, with custom options enabled. Toggle shuffle/question count/type options and show quiz reflects settings.
- Backend/state inspection: Show adaptive selection effect and summary persistence.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console for evaluator output
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective GM-2.4 - Allow customisation of quiz options (shuffle, question coun...

⸻
**Voiceover (Objective)**
"At this point, we toggle shuffle/question count/type options and confirm quiz reflects settings. The key result is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective GM-3
- Objective title: Blocks
- Grouped recording segment: Segment D3 - Blocks mode
- Recording instruction: Start Blocks, place pieces on 10x10 grid, trigger question popup, submit one correct and one incorrect answer. Run blocks gameplay loop with question interruptions.
- Backend/state inspection: Show in-session feedback and saved game/session metrics.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective GM-3 - Blocks

⸻
**Voiceover (Objective)**
"Here we run blocks gameplay loop with question interruptions, then pause on the outcome. What should hold true is that invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-3.1
- Objective title: Present the 10x10 grid
- Grouped recording segment: Segment D3 - Blocks mode
- Recording instruction: Start Blocks, place pieces on 10x10 grid, trigger question popup, submit one correct and one incorrect answer. Show full 10x10 grid and place first pieces visibly.
- Backend/state inspection: Show in-session feedback and saved game/session metrics.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Expected behaviour is visible and state-aligned.
- Overlay text required: Objective GM-3.1 - Present the 10x10 grid

⸻
**Voiceover (Objective)**
"This step runs through show full 10x10 grid and place first pieces visibly. By the end, expected behaviour is visible and state-aligned."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-3.2
- Objective title: Use adaptive flashcard selection
- Grouped recording segment: Segment D3 - Blocks mode
- Recording instruction: Start Blocks, place pieces on 10x10 grid, trigger question popup, submit one correct and one incorrect answer. Use seeded progress data to show harder/easier card selection change.
- Backend/state inspection: Show in-session feedback and saved game/session metrics.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: fixed progress values (easy card avg_difficulty=0.2, hard card=0.8). Output to show: selected card changes when target difficulty changes.
- Recording duration (approx): 22s
- Success on-screen: Deterministic replay produces stable, matching results.
- Overlay text required: Objective GM-3.2 - Use adaptive flashcard selection

⸻
**Voiceover (Objective)**
"This check keeps the input constant while we use seeded progress data to show harder/easier card selection change. Repeating the same case should still give us deterministic replay produces stable, matching results."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective GM-3.3
- Objective title: Display question popups during gameplay
- Grouped recording segment: Segment D3 - Blocks mode
- Recording instruction: Start Blocks, place pieces on 10x10 grid, trigger question popup, submit one correct and one incorrect answer. Trigger question popup and submit an answer during active game.
- Backend/state inspection: Show in-session feedback and saved game/session metrics.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: On-screen behaviour remains consistent with stored data.
- Overlay text required: Objective GM-3.3 - Display question popups during gameplay

⸻
**Voiceover (Objective)**
"In this check, we trigger question popup and submit an answer during active game. The proof on screen is that on-screen behaviour remains consistent with stored data."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-4
- Objective title: Memory Ladder
- Grouped recording segment: Segment D4 - Memory Ladder mode
- Recording instruction: Play from level 1 upward with timed responses to show progression and adaptive behaviour. Record memory ladder level flow with timer pressure.
- Backend/state inspection: Show round/session rows and level transitions persisted.
- Tool(s): Memorix app + DB Browser/Terminal SQL + visible timer in UI
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective GM-4 - Memory Ladder

⸻
**Voiceover (Objective)**
"Record memory ladder level flow with timer pressure. The state should then show that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-4.1
- Objective title: Present flashcards in progressive levels
- Grouped recording segment: Segment D4 - Memory Ladder mode
- Recording instruction: Play from level 1 upward with timed responses to show progression and adaptive behaviour. Show progression from lower to higher level in one session.
- Backend/state inspection: Show round/session rows and level transitions persisted.
- Tool(s): Memorix app + DB Browser/Terminal SQL + visible timer in UI
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective GM-4.1 - Present flashcards in progressive levels

⸻
**Voiceover (Objective)**
"Next we show progression from lower to higher level in one session. What matters is that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective GM-4.2
- Objective title: Adapt difficulty to user skill level
- Grouped recording segment: Segment D4 - Memory Ladder mode
- Recording instruction: Play from level 1 upward with timed responses to show progression and adaptive behaviour. Answer pattern: correct, correct, incorrect; show difficulty/level adaptation.
- Backend/state inspection: Show round/session rows and level transitions persisted.
- Tool(s): Memorix app + DB Browser/Terminal SQL + visible timer in UI
- Deterministic algorithm check: Deterministic input: answer pattern correct-correct-incorrect with known timer values. Output to show: ladder difficulty/level adjusts according to results.
- Recording duration (approx): 22s
- Success on-screen: Algorithm output remains consistent across repeated runs.
- Overlay text required: Objective GM-4.2 - Adapt difficulty to user skill level

⸻
**Voiceover (Objective)**
"This check keeps the input constant while we answer pattern: correct, correct, incorrect; show difficulty/level adaptation. Repeating the same case should still give us algorithm output remains consistent across repeated runs."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective GM-5
- Objective title: TicTacToe
- Grouped recording segment: Segment D5 - TicTacToe mode
- Recording instruction: Record both PvP and vs-AI sessions with one deterministic board state for AI move verification. Show TicTacToe subsystem from mode select to result persistence.
- Backend/state inspection: Show game result persistence and AI config (depth/tau) values.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console (optional for move traces)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective GM-5 - TicTacToe

⸻
**Voiceover (Objective)**
"We show TicTacToe subsystem from mode select to result persistence. Once that is shown, expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective GM-5.1
- Objective title: Support player vs player mode and player vs AI mode
- Grouped recording segment: Segment D5 - TicTacToe mode
- Recording instruction: Record both PvP and vs-AI sessions with one deterministic board state for AI move verification. Play one PvP round and one AI round; show deterministic AI move on prepared board.
- Backend/state inspection: Show game result persistence and AI config (depth/tau) values.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console (optional for move traces)
- Deterministic algorithm check: Deterministic input board (AI as O): row `[O, O, _]`, opponent row `[X, X, _]`, remaining empty. Output to show: AI chooses immediate winning/blocking move consistently in this state.
- Recording duration (approx): 30s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective GM-5.1 - Support player vs player mode and player vs AI mode

⸻
**Voiceover (Objective)**
"We run play one PvP round and one AI round; show deterministic AI move on prepared board under deterministic input conditions and repeat the exact same run. Consistent output means repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective SS-1
- Objective title: SM-2 Algorithm Implementatio n
- Grouped recording segment: Segment E1 - SM-2 implementation check
- Recording instruction: Use a controlled review sequence to force predictable interval/ease updates from known starting values. Use deterministic quality input sequence and capture resulting scheduling values.
- Backend/state inspection: Show before/after `flashcard_progress` values in SQLite.
- Tool(s): Memorix app + Terminal `sqlite3` + Xcode breakpoint/console
- Deterministic algorithm check: Deterministic input: card starts with known scheduling state (interval_days=1, ease_factor=2.5, last_reviewed_at=today). Submit fixed quality sequence [5, 3, 1]. Output to show: interval/ease/next_due_at update after each step in SQLite and in debugger variable watch.
- Recording duration (approx): 30s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective SS-1 - SM-2 Algorithm Implementatio n

⸻
**Voiceover (Objective)**
"We use deterministic quality input sequence and review resulting scheduling values with fixed inputs, then run the same input again. If both passes match, repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective SS-2
- Objective title: Review scheduling
- Grouped recording segment: Segment E2 - Scheduling logic check
- Recording instruction: Set known review timestamps and run review to demonstrate next-due scheduling and lateness handling. Show review scheduling data lifecycle from last review to next due date.
- Backend/state inspection: Show date fields before/after in SQLite and sorted due list in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: set two cards with fixed `last_reviewed_at` values (one due, one future). Output to show: due card appears first and next-due date is recalculated after answer.
- Recording duration (approx): 30s
- Success on-screen: Deterministic replay produces stable, matching results.
- Overlay text required: Objective SS-2 - Review scheduling

⸻
**Voiceover (Objective)**
"This check keeps the input constant while we show review scheduling data lifecycle from last review to next due date. Repeating the same case should still give us deterministic replay produces stable, matching results."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective SS-2.1
- Objective title: Schedule flashcards for review based on intervals
- Matrix duplicate handling: this is occurrence 1 of 2 for objective ID `SS-2.1`
- Grouped recording segment: Segment E2 - Scheduling logic check
- Recording instruction: Set known review timestamps and run review to demonstrate next-due scheduling and lateness handling. Set known base date, answer one card, and show calculated next due date.
- Backend/state inspection: Show date fields before/after in SQLite and sorted due list in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: freeze reference date (e.g. 2026-02-18) and answer one due card once. Output to show: `last_reviewed_at` equals today and `next_due_at` shifts forward from base date.
- Recording duration (approx): 22s
- Success on-screen: Algorithm output remains consistent across repeated runs.
- Overlay text required: Objective SS-2.1 - Schedule flashcards for review based on intervals

⸻
**Voiceover (Objective)**
"Here we use a controlled input while we set known base date, answer one card, and confirm calculated next due date, then replay it once more. Matching outputs confirm that algorithm output remains consistent across repeated runs."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective SS-2.1
- Objective title: Track last review date and calculate next review date
- Matrix duplicate handling: this is occurrence 2 of 2 for objective ID `SS-2.1`
- Grouped recording segment: Segment E2 - Scheduling logic check
- Recording instruction: Set known review timestamps and run review to demonstrate next-due scheduling and lateness handling. Set known base date, answer one card, and show calculated next due date.
- Backend/state inspection: Show date fields before/after in SQLite and sorted due list in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: freeze reference date (e.g. 2026-02-18) and answer one due card once. Output to show: `last_reviewed_at` equals today and `next_due_at` shifts forward from base date.
- Recording duration (approx): 22s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective SS-2.1 - Track last review date and calculate next review date

⸻
**Voiceover (Objective)**
"We run set known base date, answer one card, and confirm calculated next due date under deterministic input conditions and repeat the exact same run. Consistent output means repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective SS-2.3
- Objective title: Handle late reviews and adjust intervals for lateness
- Grouped recording segment: Segment E2 - Scheduling logic check
- Recording instruction: Set known review timestamps and run review to demonstrate next-due scheduling and lateness handling. Backdate last review to simulate lateness and show adjusted interval output.
- Backend/state inspection: Show date fields before/after in SQLite and sorted due list in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: backdate `last_reviewed_at` by 7 days then run one review. Output to show: lateness-adjusted interval differs from on-time interval path.
- Recording duration (approx): 22s
- Success on-screen: Deterministic replay produces stable, matching results.
- Overlay text required: Objective SS-2.3 - Handle late reviews and adjust intervals for lateness

⸻
**Voiceover (Objective)**
"We backdate last review to simulate lateness and confirm adjusted interval output with fixed inputs, then run the same input again. If both passes match, deterministic replay produces stable, matching results."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective ST-1
- Objective title: Session statistics
- Grouped recording segment: Segment F1 - Session statistics
- Recording instruction: Complete short sessions then open stats views for recorded session details. Show session stats update immediately after session completion.
- Backend/state inspection: Cross-check UI values against session rows in SQLite.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective ST-1 - Session statistics

⸻
**Voiceover (Objective)**
"We show session stats update immediately after session completion. The state should then show that state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-1.2
- Objective title: Track session metrics (total sessions per game mode, duration, accuracy, questions answered, correct- incorrect counts)
- Matrix duplicate handling: this is occurrence 1 of 2 for objective ID `ST-1.2`
- Grouped recording segment: Segment F1 - Session statistics
- Recording instruction: Complete short sessions then open stats views for recorded session details. Verify tracked session metrics values against DB rows after a test session.
- Backend/state inspection: Cross-check UI values against session rows in SQLite.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Persisted values remain correct after refresh or relaunch.
- Overlay text required: Objective ST-1.2 - Track session metrics (total sessions per game mode, durati...

⸻
**Voiceover (Objective)**
"Next we verify tracked session metrics values against DB rows after a test session. What matters is that persisted values remain correct after refresh or relaunch."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-1.2
- Objective title: Store session data in database, query session history, filter by set and display session details
- Matrix duplicate handling: this is occurrence 2 of 2 for objective ID `ST-1.2`
- Grouped recording segment: Segment F1 - Session statistics
- Recording instruction: Complete short sessions then open stats views for recorded session details. Verify tracked session metrics values against DB rows after a test session.
- Backend/state inspection: Cross-check UI values against session rows in SQLite.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Stored counters and fields reflect the expected result.
- Overlay text required: Objective ST-1.2 - Store session data in database, query session history, filt...

⸻
**Voiceover (Objective)**
"For this part, we verify tracked session metrics values against DB rows after a test session. The outcome we confirm is that stored counters and fields reflect the expected result."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-2
- Objective title: Game mode specific stats
- Grouped recording segment: Segment F2 - Per-mode metrics
- Recording instruction: Play each mode once, then open per-mode stats cards/charts. Show per-mode stats panes after each mode has one run.
- Backend/state inspection: Show mode-specific counters updated in DB and rendered in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective ST-2 - Game mode specific stats

⸻
**Voiceover (Objective)**
"We show per-mode stats panes after each mode has one run. Once that is shown, state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-2.1
- Objective title: Blocks: Track high scores, lines cleared, blocks placed
- Grouped recording segment: Segment F2 - Per-mode metrics
- Recording instruction: Play each mode once, then open per-mode stats cards/charts. In Blocks stats, show score, lines, and placed blocks counters updated.
- Backend/state inspection: Show mode-specific counters updated in DB and rendered in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective ST-2.1 - Blocks: Track high scores, lines cleared, blocks placed

⸻
**Voiceover (Objective)**
"In Blocks stats, show score, lines, and placed blocks counters updated. After that, invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-2.2
- Objective title: Quiz: Track perfect scores and average accuracy
- Grouped recording segment: Segment F2 - Per-mode metrics
- Recording instruction: Play each mode once, then open per-mode stats cards/charts. In Quiz stats, show perfect score and average accuracy fields updating.
- Backend/state inspection: Show mode-specific counters updated in DB and rendered in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective ST-2.2 - Quiz: Track perfect scores and average accuracy

⸻
**Voiceover (Objective)**
"At this point, we in Quiz stats, show perfect score and average accuracy fields updating. The key result is that state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-2.3
- Objective title: Memory Ladder: Track games played and win/loss ratio
- Grouped recording segment: Segment F2 - Per-mode metrics
- Recording instruction: Play each mode once, then open per-mode stats cards/charts. In Memory Ladder stats, show played count and win/loss ratio update.
- Backend/state inspection: Show mode-specific counters updated in DB and rendered in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective ST-2.3 - Memory Ladder: Track games played and win/loss ratio

⸻
**Voiceover (Objective)**
"Here we in Memory Ladder stats, show played count and win/loss ratio update, then pause on the outcome. What should hold true is that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-2.4
- Objective title: Flashcard Review: Track flashcards reviewed and review accuracy
- Grouped recording segment: Segment F2 - Per-mode metrics
- Recording instruction: Play each mode once, then open per-mode stats cards/charts. In Flashcard Review stats, show reviewed count and review accuracy update.
- Backend/state inspection: Show mode-specific counters updated in DB and rendered in UI.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Persisted values remain correct after refresh or relaunch.
- Overlay text required: Objective ST-2.4 - Flashcard Review: Track flashcards reviewed and review accu...

⸻
**Voiceover (Objective)**
"This step runs through in Flashcard Review stats, show reviewed count and review accuracy update. By the end, persisted values remain correct after refresh or relaunch."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-3
- Objective title: Performance metrics
- Grouped recording segment: Segment F3 - Performance calculations
- Recording instruction: Use a fixed mini-dataset (e.g. 8 correct out of 10) then open trend/graph screens. Show calculated metrics and visual trend output from known sample data.
- Backend/state inspection: Show computed percentages and chart points match known values.
- Tool(s): Memorix app + Terminal calculator/sqlite + stats UI
- Deterministic algorithm check: Deterministic check: run a fixed input set for "Performance metrics" and show that the output is repeatable across two runs in the same state.
- Recording duration (approx): 30s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective ST-3 - Performance metrics

⸻
**Voiceover (Objective)**
"This check keeps the input constant while we show calculated metrics and visual trend output from known sample data. Repeating the same case should still give us repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective ST-3.1
- Objective title: Calculate overall accuracy
- Grouped recording segment: Segment F3 - Performance calculations
- Recording instruction: Use a fixed mini-dataset (e.g. 8 correct out of 10) then open trend/graph screens. Use known totals (e.g. 8/10 correct) and show computed overall accuracy equals 80%.
- Backend/state inspection: Show computed percentages and chart points match known values.
- Tool(s): Memorix app + Terminal calculator/sqlite + stats UI
- Deterministic algorithm check: Deterministic input: 10 total answers, 8 correct. Output to show: overall accuracy displayed as exactly 80%.
- Recording duration (approx): 22s
- Success on-screen: Deterministic replay produces stable, matching results.
- Overlay text required: Objective ST-3.1 - Calculate overall accuracy

⸻
**Voiceover (Objective)**
"Here we use a controlled input while we 8/10 correct) and confirm computed overall accuracy equals 80%, then replay it once more. Matching outputs confirm that deterministic replay produces stable, matching results."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective ST-3.2
- Objective title: Show performance trends (score progression charts)
- Grouped recording segment: Segment F3 - Performance calculations
- Recording instruction: Use a fixed mini-dataset (e.g. 8 correct out of 10) then open trend/graph screens. Generate multiple sessions over time and show trend line direction matches data.
- Backend/state inspection: Show computed percentages and chart points match known values.
- Tool(s): Memorix app + Terminal calculator/sqlite + stats UI
- Deterministic algorithm check: Deterministic input: three sessions with scores 40%, 60%, 80%. Output to show: trend visual rises in same order.
- Recording duration (approx): 22s
- Success on-screen: Algorithm output remains consistent across repeated runs.
- Overlay text required: Objective ST-3.2 - Show performance trends (score progression charts)

⸻
**Voiceover (Objective)**
"We run generate multiple sessions over time and confirm trend line direction matches data under deterministic input conditions and repeat the exact same run. Consistent output means algorithm output remains consistent across repeated runs."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective ST-3.3
- Objective title: Display charts and graphs (line charts, heat maps)
- Grouped recording segment: Segment F3 - Performance calculations
- Recording instruction: Use a fixed mini-dataset (e.g. 8 correct out of 10) then open trend/graph screens. Open chart views and match plotted values to DB query output.
- Backend/state inspection: Show computed percentages and chart points match known values.
- Tool(s): Memorix app + Terminal calculator/sqlite + stats UI
- Deterministic algorithm check: Deterministic input: fixed stats dataset inserted once. Output to show: chart points/heatmap values match queried numbers.
- Recording duration (approx): 22s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective ST-3.3 - Display charts and graphs (line charts, heat maps)

⸻
**Voiceover (Objective)**
"We open chart views and match plotted values to DB query output with fixed inputs, then run the same input again. If both passes match, repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [REPEAT INPUT] run the deterministic input twice

### Objective ST-4
- Objective title: Volume metrics
- Grouped recording segment: Segment F4 - Volume metrics
- Recording instruction: Accumulate a known number of actions/sessions and open cumulative totals. Show cumulative totals update across multiple sessions.
- Backend/state inspection: Show totals in UI match DB aggregates.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Stored counters and fields reflect the expected result.
- Overlay text required: Objective ST-4 - Volume metrics

⸻
**Voiceover (Objective)**
"For this part, we show cumulative totals update across multiple sessions. The outcome we confirm is that stored counters and fields reflect the expected result."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective ST-4.1
- Objective title: Track and display cumulative statistics (total questions answered, sessions completed, time spent studying)
- Grouped recording segment: Segment F4 - Volume metrics
- Recording instruction: Accumulate a known number of actions/sessions and open cumulative totals. Verify total questions, sessions, and study time counters against DB aggregate query.
- Backend/state inspection: Show totals in UI match DB aggregates.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective ST-4.1 - Track and display cumulative statistics (total questions an...

⸻
**Voiceover (Objective)**
"We verify total questions, sessions, and study time counters against DB aggregate query. Once that is shown, state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-1
- Objective title: Onboarding achievements
- Grouped recording segment: Segment G1 - Onboarding achievements
- Recording instruction: Trigger first-time milestones from a clean account state. Start from clean account and trigger first onboarding milestone unlock.
- Backend/state inspection: Show unlock banner and achievement row insert.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective AC-1 - Onboarding achievements

⸻
**Voiceover (Objective)**
"Start from clean account and trigger first onboarding milestone unlock. After that, state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective AC-1.1
- Objective title: First-time achievements
- Grouped recording segment: Segment G1 - Onboarding achievements
- Recording instruction: Trigger first-time milestones from a clean account state. Show first-time achievement appears only once after initial trigger.
- Backend/state inspection: Show unlock banner and achievement row insert.
- Tool(s): Memorix app + DB Browser/Terminal SQL + Xcode console
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective AC-1.1 - First-time achievements

⸻
**Voiceover (Objective)**
"At this point, we show first-time achievement appears only once after initial trigger. The key result is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective AC-2
- Objective title: Performance achievements
- Grouped recording segment: Segment G2 - Performance achievements
- Recording instruction: Run controlled sessions that hit target score/accuracy thresholds. Run performance-threshold tests in controlled sessions.
- Backend/state inspection: Show unlock criteria and no duplicate unlock rows.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective AC-2 - Performance achievements

⸻
**Voiceover (Objective)**
"Here we run performance-threshold tests in controlled sessions, then pause on the outcome. What should hold true is that expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-2.1
- Objective title: Perfect score achievements (100% accuracy)
- Grouped recording segment: Segment G2 - Performance achievements
- Recording instruction: Run controlled sessions that hit target score/accuracy thresholds. Achieve 100% run and show perfect-score achievement unlock.
- Backend/state inspection: Show unlock criteria and no duplicate unlock rows.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective AC-2.1 - Perfect score achievements (100% accuracy)

⸻
**Voiceover (Objective)**
"This step runs through achieve 100% run and confirm perfect-score achievement unlock. By the end, state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-2.2
- Objective title: High accuracy achievements (70%, 80%, 90%)
- Grouped recording segment: Segment G2 - Performance achievements
- Recording instruction: Run controlled sessions that hit target score/accuracy thresholds. Run 70/80/90% scenarios and show corresponding achievement unlocks.
- Backend/state inspection: Show unlock criteria and no duplicate unlock rows.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective AC-2.2 - High accuracy achievements (70%, 80%, 90%)

⸻
**Voiceover (Objective)**
"We move through run 70/80/90% scenarios and confirm corresponding achievement unlocks and hold the evidence. The expected result is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-2.3
- Objective title: Score-based achievements (Blocks: 500+)
- Grouped recording segment: Segment G2 - Performance achievements
- Recording instruction: Run controlled sessions that hit target score/accuracy thresholds. In Blocks, cross 500 score threshold and show score-based unlock.
- Backend/state inspection: Show unlock criteria and no duplicate unlock rows.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Invalid input is rejected and no state is written.
- Overlay text required: Objective AC-2.3 - Score-based achievements (Blocks: 500+)

⸻
**Voiceover (Objective)**
"In this check, we in Blocks, cross 500 score threshold and confirm score-based unlock. The proof on screen is that invalid input is rejected and no state is written."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-2.4
- Objective title: Level-based achievements (Memory Ladder: Level 5+)
- Grouped recording segment: Segment G2 - Performance achievements
- Recording instruction: Run controlled sessions that hit target score/accuracy thresholds. In Memory Ladder, reach level 5+ and show level-based unlock.
- Backend/state inspection: Show unlock criteria and no duplicate unlock rows.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: A single committed result appears in UI and storage.
- Overlay text required: Objective AC-2.4 - Level-based achievements (Memory Ladder: Level 5+)

⸻
**Voiceover (Objective)**
"In Memory Ladder, reach level 5+ and confirm level-based unlock. The state should then show that a single committed result appears in UI and storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-3
- Objective title: Volume achievements
- Grouped recording segment: Segment G3 - Volume achievements
- Recording instruction: Use prepared account data near threshold, then complete one extra action to cross threshold. Demonstrate volume-based unlocks from cumulative counters.
- Backend/state inspection: Show threshold crossing unlock event.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective AC-3 - Volume achievements

⸻
**Voiceover (Objective)**
"Next we demonstrate volume-based unlocks from cumulative counters. What matters is that expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-3.1
- Objective title: Total questions answered
- Grouped recording segment: Segment G3 - Volume achievements
- Recording instruction: Use prepared account data near threshold, then complete one extra action to cross threshold. Cross total-questions threshold and show unlock event.
- Backend/state inspection: Show threshold crossing unlock event.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective AC-3.1 - Total questions answered

⸻
**Voiceover (Objective)**
"For this part, we cross total-questions threshold and confirm unlock event. The outcome we confirm is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-3.2
- Objective title: Total sessions completed
- Grouped recording segment: Segment G3 - Volume achievements
- Recording instruction: Use prepared account data near threshold, then complete one extra action to cross threshold. Cross total-sessions threshold and show unlock event.
- Backend/state inspection: Show threshold crossing unlock event.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective AC-3.2 - Total sessions completed

⸻
**Voiceover (Objective)**
"We cross total-sessions threshold and confirm unlock event. Once that is shown, outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-4
- Objective title: Consistency achievements
- Grouped recording segment: Segment G4 - Consistency achievements
- Recording instruction: Demonstrate streak/variety conditions using date-controlled activity entries. Demonstrate consistency achievements with date/mode-controlled runs.
- Backend/state inspection: Show matching unlock with condition evidence in streak/session data.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective AC-4 - Consistency achievements

⸻
**Voiceover (Objective)**
"Demonstrate consistency achievements with date/mode-controlled runs. After that, expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-4.1
- Objective title: Streak achievements
- Grouped recording segment: Segment G4 - Consistency achievements
- Recording instruction: Demonstrate streak/variety conditions using date-controlled activity entries. Maintain consecutive-day activity and show streak achievement unlock.
- Backend/state inspection: Show matching unlock with condition evidence in streak/session data.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective AC-4.1 - Streak achievements

⸻
**Voiceover (Objective)**
"At this point, we maintain consecutive-day activity and confirm streak achievement unlock. The key result is that state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-4.2
- Objective title: Variety achievements (e.g., 3 modes in one day)
- Grouped recording segment: Segment G4 - Consistency achievements
- Recording instruction: Demonstrate streak/variety conditions using date-controlled activity entries. Complete 3 different modes in one day and show variety unlock.
- Backend/state inspection: Show matching unlock with condition evidence in streak/session data.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective AC-4.2 - Variety achievements (e.g., 3 modes in one day)

⸻
**Voiceover (Objective)**
"Here we complete 3 different modes in one day and confirm variety unlock, then pause on the outcome. What should hold true is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-4.3
- Objective title: Regular play achievements (mode- specific)
- Grouped recording segment: Segment G4 - Consistency achievements
- Recording instruction: Demonstrate streak/variety conditions using date-controlled activity entries. Show regular mode-specific play unlock after repeated sessions.
- Backend/state inspection: Show matching unlock with condition evidence in streak/session data.
- Tool(s): Memorix app + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective AC-4.3 - Regular play achievements (mode- specific)

⸻
**Voiceover (Objective)**
"This step runs through show regular mode-specific play unlock after repeated sessions. By the end, outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective AC-5
- Objective title: Achievement tracking
- Grouped recording segment: Segment G5 - Achievement tracking engine
- Recording instruction: Finish a session and capture automatic achievement check and display updates. Capture automatic post-session achievement evaluation flow.
- Backend/state inspection: Show processing occurs once and metadata displays correctly.
- Tool(s): Memorix app + Xcode console + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: complete one session that crosses a known threshold once. Output to show: one unlock event only (no duplicate row).
- Recording duration (approx): 30s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective AC-5 - Achievement tracking

⸻
**Voiceover (Objective)**
"This check keeps the input constant while we capture automatic post-session achievement evaluation flow. Repeating the same case should still give us repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective AC-5.1
- Objective title: Check and unlock achievements automatically after each session (store in database, prevent duplicates)
- Grouped recording segment: Segment G5 - Achievement tracking engine
- Recording instruction: Finish a session and capture automatic achievement check and display updates. Show automatic unlock check writes DB rows without duplicates.
- Backend/state inspection: Show processing occurs once and metadata displays correctly.
- Tool(s): Memorix app + Xcode console + DB Browser/Terminal SQL
- Deterministic algorithm check: Deterministic input: run same qualifying action twice. Output to show: first run inserts unlock row; second run does not create duplicate.
- Recording duration (approx): 22s
- Success on-screen: Deterministic replay produces stable, matching results.
- Overlay text required: Objective AC-5.1 - Check and unlock achievements automatically after each sess...

⸻
**Voiceover (Objective)**
"Here we use a controlled input while we show automatic unlock check writes DB rows without duplicates, then replay it once more. Matching outputs confirm that deterministic replay produces stable, matching results."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective AC-5.2
- Objective title: Display achievement information (progress, descriptions, icons, points, categories)
- Grouped recording segment: Segment G5 - Achievement tracking engine
- Recording instruction: Finish a session and capture automatic achievement check and display updates. Open achievement detail cards and show progress, icon, points, and category fields.
- Backend/state inspection: Show processing occurs once and metadata displays correctly.
- Tool(s): Memorix app + Xcode console + DB Browser/Terminal SQL
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Interface behaviour matches persisted state.
- Overlay text required: Objective AC-5.2 - Display achievement information (progress, descriptions, ic...

⸻
**Voiceover (Objective)**
"We open achievement detail cards and confirm progress, icon, points, and category fields. The state should then show that interface behaviour matches persisted state."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values

### Objective SR-1
- Objective title: Unified search
- Grouped recording segment: Segment H1 - Search and ranking
- Recording instruction: Build a known folder hierarchy and run deterministic queries to show ranking and live updates. Show unified search over sets, cards, folders, and achievements.
- Backend/state inspection: Show ordering by score/depth and unified result types in one list.
- Tool(s): Memorix app + DB Browser/Terminal SQL + optional Xcode console scores
- Deterministic algorithm check: Deterministic input: hierarchy with `cpu` term at depth 1 and depth 3. Output to show: shallower match ranks above deeper match due to depth penalty.
- Recording duration (approx): 30s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective SR-1 - Unified search

⸻
**Voiceover (Objective)**
"We show unified search over sets, cards, folders, and achievements with fixed inputs, then run the same input again. If both passes match, repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective SR-1.1
- Objective title: Search across al content (flashcard sets, terms, definitions, set names, folder names, and achievements)
- Grouped recording segment: Segment H1 - Search and ranking
- Recording instruction: Build a known folder hierarchy and run deterministic queries to show ranking and live updates. Query with term present across multiple entity types and show combined results.
- Backend/state inspection: Show ordering by score/depth and unified result types in one list.
- Tool(s): Memorix app + DB Browser/Terminal SQL + optional Xcode console scores
- Deterministic algorithm check: Deterministic input query: `cpu`. Output to show: combined result types (set/card/folder/achievement) returned in one search list.
- Recording duration (approx): 22s
- Success on-screen: Deterministic replay produces stable, matching results.
- Overlay text required: Objective SR-1.1 - Search across al content (flashcard sets, terms, definition...

⸻
**Voiceover (Objective)**
"This check keeps the input constant while we query with term present across multiple entity types and confirm combined results. Repeating the same case should still give us deterministic replay produces stable, matching results."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective SR-1.2
- Objective title: Provide real- time search results
- Grouped recording segment: Segment H1 - Search and ranking
- Recording instruction: Build a known folder hierarchy and run deterministic queries to show ranking and live updates. Type character-by-character and show results refresh in real time.
- Backend/state inspection: Show ordering by score/depth and unified result types in one list.
- Tool(s): Memorix app + DB Browser/Terminal SQL + optional Xcode console scores
- Deterministic algorithm check: Deterministic input query typing sequence: `c` -> `cp` -> `cpu`. Output to show: list updates each keystroke without manual refresh.
- Recording duration (approx): 22s
- Success on-screen: Algorithm output remains consistent across repeated runs.
- Overlay text required: Objective SR-1.2 - Provide real- time search results

⸻
**Voiceover (Objective)**
"Here we use a controlled input while we type character-by-character and confirm results refresh in real time, then replay it once more. Matching outputs confirm that algorithm output remains consistent across repeated runs."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective SR-1.3
- Objective title: Display search results in an organised list
- Grouped recording segment: Segment H1 - Search and ranking
- Recording instruction: Build a known folder hierarchy and run deterministic queries to show ranking and live updates. Show final list ordered and grouped clearly with relevant labels/icons.
- Backend/state inspection: Show ordering by score/depth and unified result types in one list.
- Tool(s): Memorix app + DB Browser/Terminal SQL + optional Xcode console scores
- Deterministic algorithm check: Deterministic input query: `memory`. Output to show: ordered list with consistent labels/icons and ranking by score.
- Recording duration (approx): 22s
- Success on-screen: Repeated deterministic inputs return the same output.
- Overlay text required: Objective SR-1.3 - Display search results in an organised list

⸻
**Voiceover (Objective)**
"We run show final list ordered and grouped clearly with relevant labels/icons under deterministic input conditions and repeat the exact same run. Consistent output means repeated deterministic inputs return the same output."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence
- [SHOW CONSOLE] runtime logs or inspected values
- [REPEAT INPUT] run the deterministic input twice

### Objective SP-1
- Objective title: Notification settings
- Grouped recording segment: Segment I1 - Notification settings
- Recording instruction: Toggle notification controls and set reminder time. Open notification settings and change reminder behaviour.
- Backend/state inspection: Show permission status and persisted setting values.
- Tool(s): Memorix app + System Settings (Notifications) + DB/JSON check
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective SP-1 - Notification settings

⸻
**Voiceover (Objective)**
"At this point, we open notification settings and change reminder behaviour. The key result is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective SP-1.1
- Objective title: Enable/disable notifications and configure reminders
- Grouped recording segment: Segment I1 - Notification settings
- Recording instruction: Toggle notification controls and set reminder time. Toggle notifications and set reminder schedule in app settings.
- Backend/state inspection: Show permission status and persisted setting values.
- Tool(s): Memorix app + System Settings (Notifications) + DB/JSON check
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Outcome is clear on-screen and in storage.
- Overlay text required: Objective SP-1.1 - Enable/disable notifications and configure reminders

⸻
**Voiceover (Objective)**
"Here we toggle notifications and set reminder schedule in app settings, then pause on the outcome. What should hold true is that outcome is clear on-screen and in storage."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective SP-1.2
- Objective title: Schedule notifications and update notification permissions
- Grouped recording segment: Segment I1 - Notification settings
- Recording instruction: Toggle notification controls and set reminder time. After changing reminder time, show scheduled notifications refresh accordingly.
- Backend/state inspection: Show permission status and persisted setting values.
- Tool(s): Memorix app + System Settings (Notifications) + DB/JSON check
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective SP-1.2 - Schedule notifications and update notification permissions

⸻
**Voiceover (Objective)**
"This step runs through after changing reminder time, show scheduled notifications refresh accordingly. By the end, state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern

### Objective SP-2
- Objective title: Sound settings
- Grouped recording segment: Segment I2 - Sound settings
- Recording instruction: Toggle global and per-mode sound settings, then trigger in-game sound events. Open sound settings and change global/per-mode audio toggles.
- Backend/state inspection: Show audible/disabled outcomes and persisted preference values.
- Tool(s): Memorix app + settings store inspection (JSON/SQLite)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: Expected behaviour and persisted state stay consistent.
- Overlay text required: Objective SP-2 - Sound settings

⸻
**Voiceover (Objective)**
"We move through open sound settings and change global/per-mode audio toggles and hold the evidence. The expected result is that expected behaviour and persisted state stay consistent."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective SP-2.1
- Objective title: Enable/disable sound effects globally and per game mode
- Grouped recording segment: Segment I2 - Sound settings
- Recording instruction: Toggle global and per-mode sound settings, then trigger in-game sound events. Toggle sound off for one mode, then trigger event and show mode-specific silence.
- Backend/state inspection: Show audible/disabled outcomes and persisted preference values.
- Tool(s): Memorix app + settings store inspection (JSON/SQLite)
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State and interface evidence align.
- Overlay text required: Objective SP-2.1 - Enable/disable sound effects globally and per game mode

⸻
**Voiceover (Objective)**
"In this check, we toggle sound off for one mode, then trigger event and confirm mode-specific silence. The proof on screen is that state and interface evidence align."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective SK-1
- Objective title: Daily streak calculation
- Grouped recording segment: Segment J1 - Streak tracking
- Recording instruction: Complete sessions across controlled day boundaries and open streak display. Show streak logic using controlled daily activity sequence.
- Backend/state inspection: Show consecutive-day count, persisted row update, and UI sync.
- Tool(s): Memorix app + DB Browser/Terminal SQL + date/time controls if needed
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 22s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective SK-1 - Daily streak calculation

⸻
**Voiceover (Objective)**
"We show streak logic using controlled daily activity sequence. The state should then show that state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective SK-1.1
- Objective title: Track consecutive days of activity
- Grouped recording segment: Segment J1 - Streak tracking
- Recording instruction: Complete sessions across controlled day boundaries and open streak display. Complete sessions on consecutive days and show streak increments by one each day.
- Backend/state inspection: Show consecutive-day count, persisted row update, and UI sync.
- Tool(s): Memorix app + DB Browser/Terminal SQL + date/time controls if needed
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Persisted values remain correct after refresh or relaunch.
- Overlay text required: Objective SK-1.1 - Track consecutive days of activity

⸻
**Voiceover (Objective)**
"Next we complete sessions on consecutive days and confirm streak increments by one each day. What matters is that persisted values remain correct after refresh or relaunch."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective SK-1.2
- Objective title: Store and display streak data in a database and update after sessions
- Grouped recording segment: Segment J1 - Streak tracking
- Recording instruction: Complete sessions across controlled day boundaries and open streak display. Show streak value stored in DB and reflected in UI after session close/reopen.
- Backend/state inspection: Show consecutive-day count, persisted row update, and UI sync.
- Tool(s): Memorix app + DB Browser/Terminal SQL + date/time controls if needed
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: Stored counters and fields reflect the expected result.
- Overlay text required: Objective SK-1.2 - Store and display streak data in a database and update afte...

⸻
**Voiceover (Objective)**
"For this part, we show streak value stored in DB and reflected in UI after session close/reopen. The outcome we confirm is that stored counters and fields reflect the expected result."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

### Objective SK-1.3
- Objective title: Display current streak
- Grouped recording segment: Segment J1 - Streak tracking
- Recording instruction: Complete sessions across controlled day boundaries and open streak display. Open streak display screens and confirm current streak matches stored value.
- Backend/state inspection: Show consecutive-day count, persisted row update, and UI sync.
- Tool(s): Memorix app + DB Browser/Terminal SQL + date/time controls if needed
- Deterministic algorithm check: not required for this objective; show deterministic UI path and persisted state match instead
- Recording duration (approx): 14s
- Success on-screen: State changes match the interface outcome.
- Overlay text required: Objective SK-1.3 - Display current streak

⸻
**Voiceover (Objective)**
"We open streak display screens and confirm current streak matches stored value. Once that is shown, state changes match the interface outcome."

**Screen**
- [STANDARD] use Standard Proof Pattern
- [SHOW DB] persistence/query evidence

## Video Timeline

1. Slide - Intro (10s)
2. Segment A - User Account System (UA) (6-8 min): UA-1 to UA-4.1
3. Slide - Section Complete - Objectives Verified (UA) (6-8s)
4. Slide - Next Section - Flashcard Set & Folder System (4-6s)
5. Slide - Flashcard set management (4s)
6. Segment B - Set and Folder System (FS) (6-7 min): FS-1 to FS-4.4
7. Slide - Section Complete - Objectives Verified (FS) (6-8s)
8. Slide - Next Section - Flashcard Content & Generation (4-6s)
9. Slide - Flashcard content pipelines (4s)
10. Segment C - Content and Generation (FC) (7-9 min): FC-1 to FC-4.5
11. Slide - Section Complete - Objectives Verified (FC) (6-8s)
12. Slide - Next Section - Game Modes (4-6s)
13. Slide - Game modes (4s)
14. Segment D - Game Modes (GM) (8-10 min): GM-1 to GM-5.1
15. Slide - Section Complete - Objectives Verified (GM) (6-8s)
16. Slide - Next Section - Scheduling Logic (4-6s)
17. Slide - Scheduling and statistics (4s)
18. Segment E - Scheduling Logic (SS) (3-4 min): SS-1 to SS-2.3
19. Slide - Section Complete - Objectives Verified (SS) (6-8s)
20. Slide - Next Section - Statistics & Analytics (4-6s)
21. Segment F - Statistics (ST) (4-5 min): ST-1 to ST-4.1
22. Slide - Section Complete - Objectives Verified (ST) (6-8s)
23. Slide - Next Section - Achievements (4-6s)
24. Slide - Achievements and search/settings (4s)
25. Segment G - Achievements (AC) (5-6 min): AC-1 to AC-5.2
26. Slide - Section Complete - Objectives Verified (AC) (6-8s)
27. Slide - Next Section - Search (4-6s)
28. Segment H - Search (SR) (2-3 min): SR-1 to SR-1.3
29. Slide - Section Complete - Objectives Verified (SR) (6-8s)
30. Slide - Next Section - Settings (4-6s)
31. Segment I - Settings (SP) (2-3 min): SP-1 to SP-2.1
32. Slide - Section Complete - Objectives Verified (SP) (6-8s)
33. Slide - Next Section - Streak Tracking (4-6s)
34. Segment J - Streak (SK) (2-3 min): SK-1 to SK-1.3
35. Slide - Section Complete - Objectives Verified (SK) (6-8s)
36. Slide - Next Section - Outro (4-6s)
37. Slide - Outro (8s)

Approximate full runtime: 55-70 minutes

## Required Tools and Capture Settings

- Recording: QuickTime Player screen recording, full-screen app/tool windows only
- IDE/runtime checks: Xcode (console, breakpoints, variable inspector)
- Database inspection: DB Browser for SQLite and/or Terminal `sqlite3` queries
- File inspection: Finder + TextEdit/VS Code for JSON and exported files
- Optional edit software: Final Cut Pro, DaVinci Resolve, or iMovie for clean section trims
- Capture settings: 2560x1600 or native display, 30fps, system audio on, microphone off unless voiceover is required
- Visual style: short text slides between major sections, no decorative transitions, no zoom effects unless highlighting state evidence

### Outro Slide Text
Testing complete

All objective IDs mapped to visible evidence and timestamp-ready clips

UI behaviour, state persistence, and algorithm correctness verified

## Notes for Consistent Evidence Quality

- Keep timestamps ready by recording each objective block start cleanly (2-3 seconds still before action)
- When showing SQLite evidence, keep query and result rows visible in the same shot
- For duplicate objective IDs in the matrix (for example `SS-2.1` and `ST-1.2`), keep separate timestamp moments for each listed entry
- For algorithm checks, run the same deterministic input twice where practical to demonstrate repeatability
