4.1 Testing Philosophy

Testing was used to confirm that each specific objective is implemented correctly and that the app remains stable during normal use and edge cases. Each test checks visible behaviour and, where relevant, the matching database or file changes.

The test plan is organised by user workflow rather than strict objective order, so execution follows realistic use of the app from account actions through study modes to reporting features.

Detailed test scope is defined in 4.3, objective mapping is defined in 4.4 Objective Traceability Matrix, and evidence is presented in 4.4 Testing Evidence.

4.2 Testing Environment

Testing was completed in a consistent macOS setup to keep results repeatable.

Hardware:
• Apple Silicon Mac (ARM64)
• 16 GB unified memory
• SSD storage
• macOS (current stable version during testing)

Software and tools:
• Xcode with Swift and SwiftUI
• SQLite for persistence testing
• MLX for on-device model inference checks
• Xcode debugger and console for runtime verification
• Activity Monitor and Instruments for performance checks

Execution approach:
• Debug builds for step-through checks and variable inspection
• Release builds for realistic performance observation
• Repeated end-to-end user-flow tests (account, sets, game modes, stats, search, settings)

Data conditions used:
• Fresh database state
• Existing populated user data
• Large datasets
• Edge conditions (missing records, empty sets, corrupted files, unavailable AI model)

Algorithm and persistence checks included SM-2 updates, adaptive logic, search traversal, AI answer evaluation, SQL transaction behaviour, and foreign-key or cascade behaviour.
4.3 Test Plan

The test plan was designed to validate correctness, robustness, and consistency across the full application using a structured and repeatable method.

Testing was organised into four layers:
	1.	Functional testing
	2.	Algorithmic validation
	3.	Integration testing
	4.	Edge-case and robustness testing

Objective-level mapping is handled separately in Section 4.4 Objective Traceability Matrix, so this section focuses on testing method rather than objective restatement.

⸻

4.3.1 Functional Testing

Functional testing verified that each user-facing feature behaves according to its defined objective. Tests were executed through complete user workflows to reflect real usage rather than isolated actions.

Functional coverage included all primary domains:
	•	User authentication and account lifecycle
	•	Flashcard set and folder management
	•	Flashcard content creation and media handling
	•	Structured and unstructured flashcard generation
	•	Interactive game modes
	•	Statistics, achievements, and streak tracking
	•	Search and settings management

Each functional test checked both interface behaviour and persistence effects (database rows and file structure) to confirm end-to-end consistency.

⸻

4.3.2 Algorithmic Validation

Algorithmic validation used controlled inputs, manually derived expected outputs, and runtime inspection to confirm correctness of core computation paths.

Validation was applied to:
	•	SM-2 scheduling updates
	•	Search traversal and ranking behaviour
	•	Minimax decision logic and pruning behaviour
	•	Rasch-based adaptation updates
	•	Semantic similarity classification and AI fallback triggers

Tests were repeated with deterministic settings where needed to make outputs reproducible and comparable.

⸻

4.3.3 Integration Testing

Integration testing verified that subsystems remained synchronised during complete flows, not just individual operations.

The integration method focused on:
	•	Running full workflows from user action to persisted outcome
	•	Checking that algorithm updates, analytics updates, and achievement or streak updates stayed consistent
	•	Verifying transactional integrity across multi-step operations and cascade actions

This confirmed consistency between UI state, application logic, database state, and file state.

⸻

4.3.4 Edge Case & Robustness Testing

Edge-case and robustness testing verified system behaviour under invalid input, missing data, unavailable dependencies, and high-load conditions.

The robustness method checked:
	•	Graceful failure handling without crashes
	•	Clear user-facing error behaviour
	•	Fallback behaviour where applicable
	•	Preservation of data integrity and consistent UI state

This ensured the system remained stable when operating outside ideal conditions.

⸻

4.3.5 Coverage Strategy

Coverage was defined so that each objective ID is linked to at least one explicit test case, with separate test cases used where an objective contains distinct requirements.

Traceability follows:

Specific Objective → Result → Video Evidence Timestamp

The complete mapping is provided in Section 4.4 Objective Traceability Matrix.


4.4 Testing Evidence

All objectives were validated through structured workflow testing, state inspection, and controlled algorithm checks. Evidence is mapped directly to timestamps in the demonstration video to allow clear traceability between implementation and verification.

4.4.1 Objective Traceability Matrix

This section groups objective checks by subsystem so coverage is easy to follow.

Each objective has a short test note, the result, and a video timestamp slot.

Traceability format:

Specific Objective → Result → Video Evidence Timestamp

All listed objectives are covered.

---


- Objective ID: UA-1
- Objective Title: Account Creation
- Test Description: Tested by running the account creation flow Verified expected behaviour and relevant data updates
- Result: Registration flow completed User record persisted with required account data.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.1
- Objective Title: Allow user to create new accounts
- Test Description: Created an account with valid details Checked insert output in the users table.
- Result: Valid details created account Users table row was inserted.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.2
- Objective Title: Validate username requirements
- Test Description: Entered invalid and valid usernames Inspected validation messages and insert attempts
- Result: Invalid usernames showed validation errors. Account data stayed unchanged.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.3
- Objective Title: Validate password strength
- Test Description: Tried weak and compliant passwords
- Result: Weak passwords were rejected. The flow only continues only after rule compliance.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.4
- Objective Title: Hash passwords before storage
- Test Description: Submitted signup data and inspected stored credential fields to confirm hash handling
- Result: Password transformed to hash before insert. Plaintext is never stored
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.5
- Objective Title: Store user credentials in local database
- Test Description: Registered a user
- Result: Credential fields were saved in the relational database. Record persisted on
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.6
- Objective Title: Prevent duplicate usernames
- Test Description: Tried to create accounts with the same usernames. Database is inspected after each attempt.
- Result: relaunch. Duplicate usernames are blocked. No additional user rows were added to the database
- Timestamp (Video Evidence): __________

- Objective ID: UA-2
- Objective Title: Login System
- Test Description: Performed login and logout flows, including relaunch checks.
- Result: Authentication workflow behaved as expected The session state changed appropriately, according to the user actions regarding login
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.1
- Objective Title: Authenticate users with their username and password
- Test Description: Tried to sign in with valid credentials. Tried to sign in with invalid credentials Check login screen responses
- Result: If the credentials entered are valid, then a session is started. If the credentials entered are invalid, then a authentication error is returned to the user.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.2
- Objective Title: Support “Remember Me” functionality
- Test Description: Enabled and then disabled the “Remember Me” checkbox during login. Compared persisted preference values
- Result: The preference is remembered each time the app is launched. Subsequent launches reused saved choice.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.3
- Objective Title: Persist login state across app sessions
- Test Description: Signed in, then closed the app, then reopened the app. Inspected persisted session state
- Result: The session state persisted after sign-in.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.4
- Objective Title: Auto-login for remembered users
- Test Description: Started the app after remembered login Observed whether authentication screens were skipped or not
- Result: Remembered account auto- loaded on launch. The manual sign-in steps were skipped
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.5
- Objective Title: Clear login state on logout
- Test Description: Logged out from an active session Checked persisted authentication state after restart
- Result: The process of logging out cleared the persisted session markers The next launch required manual sign-in
- Timestamp (Video Evidence): __________

- Objective ID: UA-3
- Objective Title: Account management
- Test Description: Tested all of the account settings and recovery flows. Inspected changes made to the database
- Result: All account management actions are applied and saved correctly.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.1
- Objective Title: Provide forgot password functionality
- Test Description: Tested the recovery flow. Stepped through reset inputs from the login view.
- Result: Forgot-password route was accessible.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4
- Objective Title: Account deletion
- Test Description: Executed an account deletion with verification. Inspected database rows, files and login state cleanup.
- Result: All associated data with the deleted account was removed.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4.1
- Objective Title: Provide delete option
- Test Description: Launched the account deletion flow. Inspected UI entry points
- Result: The delete account button is present in settings. The confirmation flow was launched correctly
- Timestamp (Video Evidence): __________

- Objective ID: FS-1
- Objective Title: Set creation
- Test Description: Created flashcard sets and folders through normal workflows. Checked metadata and file output
- Result: Set creation workflow completed. Files and metadata are persisted in the expected locations
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.1
- Objective Title: Create new flashcard sets
- Test Description: Created new flashcard sets from the All Sets view. Inspected saved output files
- Result: The new set file was created successfully. The metadata row was inserted and listed successfully
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.2
- Objective Title: Name flashcard sets
- Test Description: Entered valid set names. Entered invalid set names.
- Result: All naming rules have been correctly applied
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.3
- Objective Title: Organise sets in folders
- Test Description: Placed flashcard sets into folders. Compared UI location with stored folder metadata in Finder.
- Result: The flashcard set appeared in the chosen folder. The location was persisted in the database metadata as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.4
- Objective Title: Create nested folder structures
- Test Description: Built multi-level folders. Inspected parent-child relationships in tree views.
- Result: The nested folders were created correctly. The parent-child hierarchy was persisted.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2
- Objective Title: Set organisation
- Test Description: Performed the rename, move, copy, delete and combine actions. Checked the database to ensure it reflects the changes.
- Result: The actions were all able to be performed as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.1
- Objective Title: View all sets in a list
- Test Description: Loaded All Sets view across users. Compared visible items with stored files
- Result: All accessible sets were loaded in the view. The list matched the stored items.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.2
- Objective Title: Organise sets by folders
- Test Description: Navigated folder views. Inspected the organisation.
- Result: Folder grouping was displayed correctly. Hierarchy traversal matched stored structure.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.3
- Objective Title: Rename sets
- Test Description: Renamed some flashcard sets. Checked file names. Checked database has been updated accordingly.
- Result: The file and metadata were both updated as expected. The view was refreshed to represent the change in name.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.4
- Objective Title: Move sets between folders
- Test Description: Moved sets across folders. Inspected resulting path folder_id and values.
- Result: The path of the flashcard set was successfully updated to reflect the change. folder_id The values were successfully updated to reflect the change.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3
- Objective Title: Password Protection
- Test Description: Applied lock actions on sets and folders. Applied unlock actions on sets and folders. Checked prompt flow and credential handling.
- Result: Only the correct stored password can be used to grant item access.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.1
- Objective Title: Password- protect flashcard sets
- Test Description: Applied set-level locking. Inspected credential prompts during access attempts.
- Result: Set lock enabled. Password hash stored before restricting access.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.2
- Objective Title: Password- protect folders (protects all contents)
- Test Description: Applied folder-level locking. Opened nested content to observe gating behaviour.
- Result: Folder lock applied. Protected access required the correct password.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.3
- Objective Title: Prompt for password when accessing locked items
- Test Description: Tried to open/modify password-protected content. Checked prompt timing in the flow.
- Result: The password prompt appeared before access. Access was not granted until the correct password was entered.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4
- Objective Title: Set export
- Test Description: Ran the import, export and share workflows. Inspected JSON compatibility and fie output.
- Result: Import, export and sharing shows produced compatible JSON and transferable set files
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.1
- Objective Title: Import flashcard sets from structured notes
- Test Description: Imported structured notes into drafts Reviewed parsed card previews.
- Result: Structured notes import populated draft flashcards from formatted input
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.2
- Objective Title: Export sets (JSON format)
- Test Description: Exported selected flashcard sets. Opened output files to inspect JSON payloads
- Result: The export generated the JSON file successfully The content matched the source set.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.3
- Objective Title: Share sets using macOS sharing services
- Test Description: Triggered the macOS share from a flashcard set by selecting the ‘Share’ button. Checked provided file payload.
- Result: macOS share flow opened with selected set file payload as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.4
- Objective Title: Support standard flashcard JSON structure
- Test Description: Compared the exported files with the expected schema fields used by the app.
- Result: The exported schema matched the expected JSON structure.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1
- Objective Title: Manual flashcard creation
- Test Description: Edited flashcard content directly Reopened drafts and saved files to confirm continuity.
- Result: Manual authoring workflow behaved correctly Flashcard edits and ordering was persisted.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.1
- Objective Title: Add flashcards manually
- Test Description: Manually added new flashcards in the editor (New Set view) Checked draft count and preview updates
- Result: New card was successfully appended to the draft The flashcard count and previews were updated.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.2
- Objective Title: Edit flashcard terms
- Test Description: Manually edited term fields across different flashcards. Observed saved draft content changes.
- Result: The term edits were successfully saved in the draft state. The content was rendered and updated immediately.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2
- Objective Title: Generate flashcards from structured notes
- Test Description: Imported structured note formats Reviewed parsed flashcard pairs across delimiter variations
- Result: Structured import parser handled support delimiters and produced the correct flashcards
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.1
- Objective Title: Import flashcards from text input
- Test Description: Pasted raw notes input Observed generated draft entries
- Result: The raw text input was accepted. The parser populated draft flashcards
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.2
- Objective Title: Parse various text formats
- Test Description: Tried supported and malformed formats Inspected parser behaviour
- Result: The supported formats were parsed as expected. The invalid patterns returned clear feedback
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.3
- Objective Title: Support tab- separated values
- Test Description: Imported tab-separated lines Compared parsed term- definition pairs
- Result: Tab-separated input was parsed into term-definition pairs correctly
- Timestamp (Video Evidence): __________

- Objective ID: FC-3
- Objective Title: Generate flashcards from unstructured notes (using LLM)
- Test Description: Triggered generation from text and documents Reviewed produced flashcards and parser output
- Result: Flashcards were produced from the input as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.1
- Objective Title: Generate flashcards from text notes
- Test Description: Generated flashcards from plain text Reviewed the produced flashcards.
- Result: Flashcards were produced from the input as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.2
- Objective Title: Generate flashcards from an uploaded document
- Test Description: Flashcards were generated from a document that was uploaded.
- Result: Flashcards were produced from the input as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.3
- Objective Title: Support PDF document extraction
- Test Description: Imported PDF file. Inspected the extracted text before generation
- Result: The PDF content extraction succeeded The extracted text was used in the next stages of the flashcard generation workflow.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.4
- Objective Title: Support DOCX document extraction
- Test Description: Imported DOCX file. Inspected the extracted text before generation
- Result: The DOCX content extraction succeeded The extracted text was used in the next stages of the flashcard generation workflow.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.5
- Objective Title: Use on-device large language model (LLM)
- Test Description: Triggered on-device generation Observed local model execution logs
- Result: The on-device model successfully executed locally The flashcard generation completed successfully.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4
- Objective Title: Media support
- Test Description: Attached media types in the editor Checked playback/ rendering in game modes
- Result: The media attachments were stored and rendered correctly and as expected.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.1
- Objective Title: Attach images to terms & definitions
- Test Description: Attached image files to flashcards Checked display in the editor and game modes
- Result: The image attachment is saved with each flashcard. The image is correctly rendered throughout Memorix
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.2
- Objective Title: Attach audio files to terms & definitions
- Test Description: Attached audio files to flashcards Checked audio attachment in the editor and game modes
- Result: The audio attachment is saved with each flashcard. The audio is correctly rendered throughout Memorix
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.3
- Objective Title: Attach video files to terms & definitions
- Test Description: Attached video files to flashcards Checked the video’s rendering in the editor and game modes
- Result: The video attachment is saved with each flashcard. The video is correctly rendered throughout Memorix
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.4
- Objective Title: Support multiple image/audio/ video file formats
- Test Description: Tried multiple media types. Inspected acceptance and rejection behaviour
- Result: Supported media formats were loaded and used as expected. Any unsupported file type were safely rejected.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.5
- Objective Title: Support media in all game modes
- Test Description: Created a flashcard set that contains flashcards with many variations of attachments.
- Result: All of the media was successfully loaded and rendered in each game mode
- Timestamp (Video Evidence): __________

- Objective ID: GM-1
- Objective Title: Flashcard Review
- Test Description: Completed full review sessions Checked scheduler updates Checked recorded summary data
- Result: The game mode flow executed fully as expected Scheduling and summary updates were recorded accurately.
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.1
- Objective Title: Display flashcards one at a time (term first, flip to see definition)
- Test Description: Started a flashcard review session Observed single- flashcard presentation per step
- Result: The interface shows only one flashcard at a time, as expected
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.2
- Objective Title: Support media display on both sides
- Test Description: Loaded flashcards containing media on both term and definition sides.
- Result: The media rendered correctly, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2
- Objective Title: Quiz
- Test Description: Completed full quiz sessions Checked selection, evaluation and summary recording
- Result: The game mode flow executed fully as expected Scheduling and summary updates were recorded accurately.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.1
- Objective Title: Present questions from flashcard set
- Test Description: Started quizzes Confirmed that the questions asked are from the correct set
- Result: The quiz presented valid questions from the selected set.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.2
- Objective Title: Use adaptive flashcard selection
- Test Description: Answered mixed questions (ie both typed answers and multiple- choice answers). Observed changes to the adaptive selection over rounds
- Result: The question selection adapted to performance signals as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.3
- Objective Title: Support typed answer input and multiple choice options
- Test Description: Confirmed that the typed answer inputs work as expected. Confirmed that the multiple-choice answer inputs work as expected
- Result: Typed and multiple-choice modes switched and evaluated correctly
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.4
- Objective Title: Allow customisation of quiz options (shuffle, question count, question types)
- Test Description: Changed quiz options before launch. Checked runtime configuration effects
- Result: Custom options changed quiz behaviour for the active session as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3
- Objective Title: Blocks
- Test Description: Played Blocks rounds Inspected board events, answer flow and session storage in the database.
- Result: The game mode flow executed fully as expected Scheduling and summary updates were recorded accurately.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.1
- Objective Title: Present the 10x10 grid
- Test Description: Started new sessions in this game mode Inspected initial board dimensions
- Result: The board is always initialised to 10x10 with valid placement rules, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.2
- Objective Title: Use adaptive flashcard selection
- Test Description: Played several games Observed adaptive card choice behaviour.
- Result: Blocks question selection adapted to performance, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.3
- Objective Title: Display question popups during gameplay
- Test Description: Observed the functionality regarding the popup window that appears to ask the user a question.
- Result: Question popups were triggered at the expected gameplay checkpoints
- Timestamp (Video Evidence): __________

- Objective ID: GM-4
- Objective Title: Memory Ladder
- Test Description: Ran Memory Ladder rounds Checked adaptation, timers, progression and session summary details.
- Result: The game mode flow executed fully as expected Scheduling and summary updates were recorded accurately. The Memory Ladder flow validated adaptation, timing, progression and summary persistence, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.1
- Objective Title: Present flashcards in progressive levels
- Test Description: Played through rounds to observe level progression.
- Result: Memory Ladder progressed through levels using the defined thresholds, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.2
- Objective Title: Adapt difficulty to user skill level
- Test Description: Varied answer quality when answering questions Inspected adaptive difficulty adjustments.
- Result: The difficulty successfully adapted dynamically from response performance
- Timestamp (Video Evidence): __________

- Objective ID: GM-5
- Objective Title: TicTacToe
- Test Description: Played the TicTacToe game in both modes (ie player v player and player v computer) Checked board logic, AI flow and session summary details
- Result: The game mode flow executed fully as expected Scheduling and summary updates were recorded accurately.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.1
- Objective Title: Support player vs player mode and player vs AI mode
- Test Description: Switched between player v player and player v computer modes and played games in each
- Result: The game switched correctly between the two different modes Each mode worked as expected.
- Timestamp (Video Evidence): __________

- Objective ID: SS-1
- Objective Title: SM-2 Algorithm Implementatio n
- Test Description: Fed controlled review grades Compared scheduler outputs to manual SM-2 calculations
- Result: SM-2 core rules were validated The interval and ease factors were updated as expected.
- Timestamp (Video Evidence): __________

- Objective ID: SS-2
- Objective Title: Review scheduling
- Test Description: Advanced reviews across due states. Compared stored scheduling fields before and after.
- Result: Validated the review scheduling logic Due dates and lateness handling updated correctly.
- Timestamp (Video Evidence): __________

- Objective ID: SS-2.1
- Objective Title: Schedule flashcards for review based on intervals
- Test Description: Completed reviews and next_due_at inspected values in the database after each update.
- Result: Next due date was correctly scheduled from calculated review intervals.
- Timestamp (Video Evidence): __________

- Objective ID: SS-2.1
- Objective Title: Track last review date and calculate next review date
- Test Description: Reviewed flashcards repeatedly and checked last-review timestamp updates.
- Result: Last review timestamp was updated for each completed review successfully and accurately.
- Timestamp (Video Evidence): __________

- Objective ID: SS-2.3
- Objective Title: Handle late reviews and adjust intervals for lateness
- Test Description: Simulated overdue reviews Inspected lateness adjustment effects
- Result: The lateness adjustment correctly affected the interval progression
- Timestamp (Video Evidence): __________

- Objective ID: ST-1
- Objective Title: Session statistics
- Test Description: Completed sessions across different game modes Inspected persisted session rows in database
- Result: Recorded session statistics were all correct and accurate.
- Timestamp (Video Evidence): __________

- Objective ID: ST-1.2
- Objective Title: Track session metrics (total sessions per game mode, duration, accuracy, questions answered, correct- incorrect counts)
- Test Description: Completed sessions in each game mode. Inspected the recorded metrics
- Result: Session lifecycle events were recorded for completed runs.
- Timestamp (Video Evidence): __________

- Objective ID: ST-1.2
- Objective Title: Store session data in database, query session history, filter by set and display session details
- Test Description: Opened database after runs Checked persisted session schema values.
- Result: Session rows persisted with mode-specific metric fields
- Timestamp (Video Evidence): __________

- Objective ID: ST-2
- Objective Title: Game mode specific stats
- Test Description: Opened each game mode’s analytics view. Compared displayed metrics with source session data.
- Result: Each game mode’s analytics were correct
- Timestamp (Video Evidence): __________

- Objective ID: ST-2.1
- Objective Title: Blocks: Track high scores, lines cleared, blocks placed
- Test Description: Opened Blocks stats in Memorix. Compared displayed metrics with what is stored in the database
- Result: Blocks analytics were populated correctly from the database
- Timestamp (Video Evidence): __________

- Objective ID: ST-2.2
- Objective Title: Quiz: Track perfect scores and average accuracy
- Test Description: Opened Quiz stats in Memorix. Compared displayed metrics with what is stored in the database
- Result: Quiz analytics were populated correctly from the database
- Timestamp (Video Evidence): __________

- Objective ID: ST-2.3
- Objective Title: Memory Ladder: Track games played and win/loss ratio
- Test Description: Opened Memory Ladder stats in Memorix. Compared displayed metrics with what is stored in the database
- Result: Memory Ladder analytics were populated correctly from the database
- Timestamp (Video Evidence): __________

- Objective ID: ST-2.4
- Objective Title: Flashcard Review: Track flashcards reviewed and review accuracy
- Test Description: Opened Flashcard Review stats in Memorix. Compared displayed metrics with what is stored in the database
- Result: Flashcard Review analytics were populated correctly from the database
- Timestamp (Video Evidence): __________

- Objective ID: ST-3
- Objective Title: Performance metrics
- Test Description: Checked analytics screens with filters. Compared aggregates against persisted data
- Result: Validated the performance metrics pipeline. The accuracy trends and filters behaved correctly and as expected
- Timestamp (Video Evidence): __________

- Objective ID: ST-3.1
- Objective Title: Calculate overall accuracy
- Test Description: Compared the displayed overall accuracy with manual calculations done using session data stored in the database.
- Result: The overall accuracy computed was accurate, and thus persisted to the database.
- Timestamp (Video Evidence): __________

- Objective ID: ST-3.2
- Objective Title: Show performance trends (score progression charts)
- Test Description: Viewed trend charts across time windows. Checked update behaviour
- Result: The trend views were all accurate, using the data from the database.
- Timestamp (Video Evidence): __________

- Objective ID: ST-3.3
- Objective Title: Display charts and graphs (line charts, heat maps)
- Test Description: Loaded stats charts.
- Result: The charts were all accurate, using the data from the database.
- Timestamp (Video Evidence): __________

- Objective ID: ST-4
- Objective Title: Volume metrics
- Test Description: Compared cumulative totals with the individual session records (from repeated runs)
- Result: The calculated volume metrics were correct.
- Timestamp (Video Evidence): __________

- Objective ID: ST-4.1
- Objective Title: Track and display cumulative statistics (total questions answered, sessions completed, time spent studying)
- Test Description: Compared total-question figure with summed answered-question counts.
- Result: Total questions metric aggregated across stored sessions
- Timestamp (Video Evidence): __________

- Objective ID: AC-1
- Objective Title: Onboarding achievements
- Test Description: Completed first-use milestones Checked the unlocked state in achievements data (in the database)
- Result: Onboarding achievements were successfully triggered on first-use milestones. The database was updated accordingly
- Timestamp (Video Evidence): __________

- Objective ID: AC-1.1
- Objective Title: First-time achievements
- Test Description: Ran first-launch and first-session actions Reviewed unlock rows in the achievements table in the relational database.
- Result: The first-time achievements were unlocked once and were saved correctly (ie they behaved as expected)
- Timestamp (Video Evidence): __________

- Objective ID: AC-2
- Objective Title: Performance achievements
- Test Description: Ran performance-based scenarios Checked achievement updates
- Result: Performance achievements were unlocked from score and accuracy events without duplicates, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: AC-2.1
- Objective Title: Perfect score achievements (100% accuracy)
- Test Description: Finished sessions with perfect accuracy Checked to see if perfect-score achievements were triggered.
- Result: Perfect-score achievements unlocked when the user achieves 100%, as expected. The database was updated as expected.
- Timestamp (Video Evidence): __________

- Objective ID: AC-2.2
- Objective Title: High accuracy achievements (70%, 80%, 90%)
- Test Description: Ran sessions at different accuracy bands. Compared the unlock behaviour at each threshold.
- Result: Accuracy achievements successfully unlocked at the right bands and did not duplicate as expected. The database was updated successfully.
- Timestamp (Video Evidence): __________

- Objective ID: AC-2.3
- Objective Title: Score-based achievements (Blocks: 500+)
- Test Description: Achieved high scores in the Blocks game mode Checked unlock rules around the score threshold.
- Result: The relevant score-based achievements were unlocked when its associated target score was reached, as expected. The database was updated successfully.
- Timestamp (Video Evidence): __________

- Objective ID: AC-2.4
- Objective Title: Level-based achievements (Memory Ladder: Level 5+)
- Test Description: Played and progressed through levels in Memory Ladder game mode
- Result: The relevant level-based achievements unlocked at the expected level boundaries. The database was updated successfully.
- Timestamp (Video Evidence): __________

- Objective ID: AC-3
- Objective Title: Volume achievements
- Test Description: Ran through a large number of sessions. Observed threshold- based unlock progression.
- Result: The relevant volume achievements were unlocked at the associated thresholds successfully The database was successfully updated.
- Timestamp (Video Evidence): __________

- Objective ID: AC-3.1
- Objective Title: Total questions answered
- Test Description: Increased answered- question totals across sessions
- Result: Question-count achievements progressed at the correct totals
- Timestamp (Video Evidence): __________

- Objective ID: AC-3.2
- Objective Title: Total sessions completed
- Test Description: Completed many sessions
- Result: Session-count achievements were successfully unlocked at the required totals.
- Timestamp (Video Evidence): __________

- Objective ID: AC-4
- Objective Title: Consistency achievements
- Test Description: Played at least one game mode per day for multiple consecutive days. Compared consistency unlock behaviour over time.
- Result: Consistency achievements reflected streak behaviour and repeated-study patterns as expected.
- Timestamp (Video Evidence): __________

- Objective ID: AC-4.1
- Objective Title: Streak achievements
- Test Description: Studied on consecutive days
- Result: Streak achievements unlocked when consecutive- day targets were reached, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: AC-4.2
- Objective Title: Variety achievements (e.g., 3 modes in one day)
- Test Description: Played multiple game modes on the same day
- Result: Variety achievements unlocked when required mode combinations were completed, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: AC-4.3
- Objective Title: Regular play achievements (mode- specific)
- Test Description: Repeated mode-specific play sessions
- Result: Mode-specific regular-play achievements were updated and unlocked correctly, as expected.
- Timestamp (Video Evidence): __________

- Objective ID: AC-5
- Objective Title: Achievement tracking
- Test Description: Triggered multiple event paths Reviewed achievement writes to prevent duplicates
- Result: Achievement tracking logic successfully evaluated events consistently Duplicates were avoided.
- Timestamp (Video Evidence): __________

- Objective ID: AC-5.1
- Objective Title: Check and unlock achievements automatically after each session (store in database, prevent duplicates)
- Test Description: Finished sessions across different games modes Checked whether the relevant achievements are automatically being unlocked at session end
- Result: Achievements were automatically unlocked as expected
- Timestamp (Video Evidence): __________

- Objective ID: AC-5.2
- Objective Title: Display achievement information (progress, descriptions, icons, points, categories)
- Test Description: Checked the achievements view to ensure that it displays all relevant information
- Result: The achievement view shows all of the relevant information
- Timestamp (Video Evidence): __________

- Objective ID: SR-1
- Objective Title: Unified search
- Test Description: Searched mixed entities from one query Checked merged result ordering.
- Result: Unified search returned mixed item types in one consistent result list as expected
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.1
- Objective Title: Search across al content (flashcard sets, terms, definitions, set names, folder names, and achievements)
- Test Description: Queried terms that matched sets, folders, flashcards and achievements Reviewed the results.
- Result: The search functionality covered all of the supported content types in one output, as expected
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.2
- Objective Title: Provide real- time search results
- Test Description: Typed queries incrementally Observed the live result refresh
- Result: Search results successfully refreshed as queries changed
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.3
- Objective Title: Display search results in an organised list
- Test Description: Checked grouping and ranking consistency in the list
- Result: Result ordering stayed organised and consistent across repeated searches as expected
- Timestamp (Video Evidence): __________

- Objective ID: SP-1
- Objective Title: Notification settings
- Test Description: Changed notification settings Reopened the app and checked the reminder configuration state
- Result: The notification preference(s) were applied and saved successfully
- Timestamp (Video Evidence): __________

- Objective ID: SP-1.1
- Objective Title: Enable/disable notifications and configure reminders
- Test Description: Toggled notification settings on and off Reviewed reminder state after relaunch
- Result: The reminder toggles were applied correctly The preferences were persisted
- Timestamp (Video Evidence): __________

- Objective ID: SP-1.2
- Objective Title: Schedule notifications and update notification permissions
- Test Description: Changed reminder time and permissions Checked scheduled notifications in app behaviour
- Result: The reminder schedules and permission handling updated correctly after the changes. The changes were persisted
- Timestamp (Video Evidence): __________

- Objective ID: SP-2
- Objective Title: Sound settings
- Test Description: Modified the sound settings. Compared the behaviour before and after the change(s) were made
- Result: The changes were applied successfully The settings were persisted.
- Timestamp (Video Evidence): __________

- Objective ID: SP-2.1
- Objective Title: Enable/disable sound effects globally and per game mode
- Test Description: Changed global and mode-specific sound settings Tested the audio in the different game modes.
- Result: Sound settings were applied per configuration and saved across sessions successfully.
- Timestamp (Video Evidence): __________

- Objective ID: SK-1
- Objective Title: Daily streak calculation
- Test Description: Completed daily study sessions Reviewed changes to the streak.
- Result: The streak logic behaved as expected.
- Timestamp (Video Evidence): __________

- Objective ID: SK-1.1
- Objective Title: Track consecutive days of activity
- Test Description: Logged activity on consecutive and non- consecutive days Reviewed changes to the streak.
- Result: The streak logic behaved as expected.
- Timestamp (Video Evidence): __________

- Objective ID: SK-1.2
- Objective Title: Store and display streak data in a database and update after sessions
- Test Description: Triggered streak updates Checked the database
- Result: The streak counter is appropriately stored in the database
- Timestamp (Video Evidence): __________

- Objective ID: SK-1.3
- Objective Title: Display current streak
- Test Description: Finished sessions in different game modes Checked that the streak counter was immediately updated and that it is always displaying the most recent data
- Result: The streak logic behaved as expected. Displayed streak values matched stored counters across relevant screens.
- Timestamp (Video Evidence): __________



4.4.2 Demonstration Video

The demonstration video shows representative end-to-end workflows, algorithm executions, and resulting persisted state. Timestamps are mapped directly to objective IDs so each claim can be traced to visible evidence quickly. Algorithm-focused segments include real execution paths rather than static screenshots, and database inspection is shown in real time where persistence validation is relevant.

Demonstration Video Link:
[Insert YouTube link here]

4.5 Performance Metrics

Performance profiling covered normal interaction and sustained workload scenarios, including repeated sessions, rapid query input, AI-assisted paths, and large data navigation. Measurements came from Xcode Debug Navigator, Xcode Energy Report, Activity Monitor, and Instruments.

⸻

4.5.1 CPU

Idle CPU remained low, typically around 5-8%, indicating no unnecessary continuous computation while inactive. During active logic execution, short spikes appeared in expected regions such as minimax search, semantic scoring, and adaptive model updates. Recursive minimax naturally produces burst CPU load due to tree expansion and heuristic scoring across candidate branches.

CPU returned to baseline immediately after each computational phase, indicating work stayed scoped to user-triggered events and cleaned up correctly. Stress runs with repeated game sessions and rapid search input showed transient wake activity only; no runaway threads, persistent loops, or continuously elevated CPU windows were detected.

⸻

4.5.2 Memory

Launch memory stabilised around 35-45 MB, then increased predictably when loading heavier views, media content, and AI-related logic. Memory behaviour was validated against view lifecycle transitions by repeatedly entering and leaving high-load screens and checking whether allocations were released after dismissal.

Navigation stress testing was used to detect cumulative growth. Repeated view transitions did not show monotonic memory increase, and heavy-screen exits returned near baseline levels. LLM model load produced a temporary step-up as expected for model initialisation, followed by stable inference memory. This stabilisation pattern is consistent with correct object lifecycle handling, absence of retain-cycle accumulation, and proper SwiftUI view deallocation in normal navigation paths.

⸻

4.5.3 Energy

Energy scores tracked CPU wake behaviour during compute-heavy phases, then dropped as wakes subsided. This pattern matched event-driven execution rather than background churn. App Nap remained enabled while inactive, indicating the app did not hold the process in a continuously active state.

Persistent timers and polling loops are a common source of baseline drain; profiling did not show that pattern. Energy usage scaled with explicit computation such as minimax bursts, rapid query processing, and generation tasks, then returned to lower levels when interaction stopped.

⸻

4.5.4 Disk

Disk activity aligned with explicit persistence boundaries: set saves, JSON updates, session commits, and progress or achievement writes. Transaction scope was short, and writes were concentrated around commit points rather than distributed continuously across idle runtime.

Short-lived write windows reduce contention and lower the chance of partial state under interruption. Idle periods showed no background write churn. JSON synchronisation was checked for amplification by comparing user actions to write frequency; write frequency remained near one logical write group per save/update event rather than repeated redundant rewrites.

⸻

4.5.5 Network

The app follows an offline-first model. Network use was observed only for controlled model download paths and explicit macOS sharing actions. Normal study and gameplay workflows ran without unintended outbound requests.

No background telemetry traffic was observed during standard use, which supports both privacy and predictable performance. Resource behaviour across CPU, memory, energy, disk, and network remained proportional to user-driven work, with no sustained inefficiency under prolonged testing.
