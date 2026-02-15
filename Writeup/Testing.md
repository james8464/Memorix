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


4.4 Objective Traceability Matrix

Objective traceability is grouped by subsystem to maintain structured and complete coverage across the application.

Each objective below is verified directly and linked to a result and demonstration timestamp.

Traceability format:

Specific Objective → Result → Video Evidence Timestamp

All specific objectives are covered.

---


-────────────────────────────────

User Account System (UA)

Covers authentication, account lifecycle, credential security, profile management, and deletion behaviour.

────────────────────────────────

- Objective ID: UA-1
- Objective Title: Account Creation
- Test Description: Created accounts with mixed inputs, then checked UI feedback and users-table writes.
- Result: Registration flow completed; user record persisted with required account data.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.1
- Objective Title: Allow user to create new accounts
- Test Description: Created an account with valid details and checked insert output in the users table.
- Result: Valid details created account; users table row was inserted.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.2
- Objective Title: Validate username requirements
- Test Description: Entered invalid and valid usernames, then inspected validation messages and insert attempts.
- Result: Invalid usernames showed validation errors; account data stayed unchanged.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.3
- Objective Title: Validate password strength
- Test Description: Tried weak and compliant passwords to observe rule checks during submission.
- Result: Weak passwords were rejected; submission continued only after rule compliance.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.4
- Objective Title: Hash passwords before storage
- Test Description: Submitted signup data and inspected stored credential fields to confirm hash handling.
- Result: Password transformed to hash before insert; plaintext value was not stored.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.5
- Objective Title: Store user credentials in local database
- Test Description: Registered a user and verified the credential row through SQLite inspection.
- Result: Credential fields were saved in database; record persisted on relaunch.
- Timestamp (Video Evidence): __________

- Objective ID: UA-1.6
- Objective Title: Prevent duplicate usernames
- Test Description: Attempted duplicate registrations and inspected database state after each attempt.
- Result: Duplicate username blocked; no additional user row was inserted.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2
- Objective Title: Login System
- Test Description: Ran login and logout flows, including relaunch checks, while inspecting session persistence.
- Result: Authentication workflow behaved correctly; session state changed according to login actions.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.1
- Objective Title: Authenticate users
- Test Description: Signed in with valid and invalid credentials while checking login screen responses.
- Result: Valid credentials opened session; invalid credentials returned authentication error.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.2
- Objective Title: Support Remember Me
- Test Description: Enabled and disabled Remember Me during login, then compared persisted preference values.
- Result: Remember preference stored with login; subsequent launches reused saved choice.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.3
- Objective Title: Persist login state
- Test Description: Signed in, closed the app, and reopened it to inspect persisted session state.
- Result: Session state persisted after sign-in; restart restored authenticated state.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.4
- Objective Title: Auto-login remembered users
- Test Description: Started the app after remembered login and observed whether auth screens were skipped.
- Result: Remembered account auto-loaded on launch; manual sign-in step was skipped.
- Timestamp (Video Evidence): __________

- Objective ID: UA-2.5
- Objective Title: Clear login state on logout
- Test Description: Logged out from an active session and checked persisted auth state after restart.
- Result: Logout cleared persisted session markers; next launch required fresh sign-in.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3
- Objective Title: Account Management
- Test Description: Used account settings and recovery flows, then inspected stored profile and credential changes.
- Result: Account management actions applied correctly; profile and credential updates persisted.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.1
- Objective Title: Provide forgot password
- Test Description: Opened the recovery flow and stepped through reset inputs from the login view.
- Result: Forgot-password route was accessible; recovery workflow could be initiated.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.2
- Objective Title: Allow password change
- Test Description: Changed password in settings and repeated login attempts with old and new credentials.
- Result: Password change applied through settings; new credential worked on next login.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.3
- Objective Title: Validate password during change
- Test Description: Entered invalid replacement passwords and observed validation behaviour before save.
- Result: Invalid replacement password rejected; previous credential remained active.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.4
- Objective Title: Securely hash new password
- Test Description: Saved a new password, then inspected credential storage format in SQLite.
- Result: Updated password was hashed before write; plaintext was never persisted.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.5
- Objective Title: Display profile picture
- Test Description: Opened account screens with and without a profile image to inspect rendering.
- Result: Profile image displayed in account views; fallback avatar shown when absent.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.6
- Objective Title: Upload custom profile images
- Test Description: Uploaded profile images from disk and checked saved file references and preview updates.
- Result: Custom profile image saved to storage; UI refreshed with new image.
- Timestamp (Video Evidence): __________

- Objective ID: UA-3.7
- Objective Title: Allow username changes
- Test Description: Renamed the account and inspected linked views and stored username values.
- Result: Username change updated profile and linked records consistently.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4
- Objective Title: Account Deletion
- Test Description: Executed deletion with verification and inspected database rows, files, and login state cleanup.
- Result: Deletion workflow verified; account data, files, and session state were fully removed.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4.1
- Objective Title: Provide delete option
- Test Description: Opened settings and launched the account deletion flow to inspect UI entry points.
- Result: Delete account control present in settings; confirmation flow launched correctly.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4.2
- Objective Title: Require verification
- Test Description: Attempted deletion with incorrect and correct verification details in sequence.
- Result: Deletion required verification input; incorrect details prevented account removal.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4.3
- Objective Title: Remove user data from database
- Test Description: Ran confirmed deletion, then queried user-linked tables for remaining records.
- Result: User-linked database records were removed; stale rows were not retained.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4.4
- Objective Title: Delete user-specific files
- Test Description: After deletion, inspected user folders and set files in Finder paths.
- Result: User directory and related set files were removed from disk.
- Timestamp (Video Evidence): __________

- Objective ID: UA-4.5
- Objective Title: Clear login state
- Test Description: Completed account deletion, restarted the app, and checked that signed-out state remained.
- Result: Post-deletion session markers cleared; app returned to signed-out state.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Flashcard Set & Folder System (FS)

Covers set creation, folder hierarchy, persistence, password protection, export/import, and file management.

────────────────────────────────

- Objective ID: FS-1
- Objective Title: Set Creation
- Test Description: Created sets and folders through normal workflows, then checked metadata and file output.
- Result: Set creation workflow completed; files and metadata persisted in expected locations.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.1
- Objective Title: Create new flashcard sets
- Test Description: Created new sets from the All Sets flow and inspected saved output files.
- Result: New set file created; metadata row inserted and listed.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.2
- Objective Title: Name flashcard sets
- Test Description: Entered valid and conflicting set names and checked naming rules in folder context.
- Result: Set name validated and saved; folder-level duplicate names were blocked.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.3
- Objective Title: Organise sets in folders
- Test Description: Placed sets into folders and compared UI location with stored folder metadata.
- Result: Set appeared in chosen folder; location persisted in database metadata.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.4
- Objective Title: Create nested folder structures
- Test Description: Built multi-level folders and inspected parent-child relationships in tree views.
- Result: Nested folders created correctly; parent-child hierarchy persisted.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.5
- Objective Title: Assign sets to folders
- Test Description: Assigned sets to target folders and checked updated path references in storage.
- Result: Folder assignment updated set path; metadata reflected the new parent.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.6
- Objective Title: Store sets as JSON
- Test Description: Saved sets and opened the raw JSON files to inspect structure and content.
- Result: Set content written as JSON; file reopened without data loss.
- Timestamp (Video Evidence): __________

- Objective ID: FS-1.7
- Objective Title: Track metadata in database
- Test Description: Queried metadata tables after edits to check path, folder, and timestamp fields.
- Result: Metadata row updated with folder, path, and timestamps.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2
- Objective Title: Set Organisation
- Test Description: Performed rename, move, copy, delete, and combine actions while checking hierarchy consistency.
- Result: Organisation actions updated names, paths, and hierarchy without data inconsistency.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.1
- Objective Title: View all sets
- Test Description: Loaded All Sets view across users and compared visible items with stored files.
- Result: All accessible sets loaded in view; list matched stored items.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.2
- Objective Title: Organise by folders
- Test Description: Navigated folder views and compared ordering with underlying hierarchy data.
- Result: Folder grouping rendered correctly; hierarchy traversal matched stored structure.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.3
- Objective Title: Rename sets
- Test Description: Renamed sets from context actions and checked file names plus metadata updates.
- Result: Rename updated file name and metadata; list refreshed correctly.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.4
- Objective Title: Move sets
- Test Description: Moved sets across folders and inspected resulting path and folder_id values.
- Result: Move updated set path and folder references in storage.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.5
- Objective Title: Delete sets
- Test Description: Deleted sets from different folders and inspected files plus linked database rows.
- Result: Deletion removed set file and linked records through cascade rules.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.6
- Objective Title: Duplicate sets
- Test Description: Duplicated sets repeatedly and compared copied content with original files.
- Result: Duplicate operation created independent copy; original data remained unchanged.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.7
- Objective Title: Copy sets/folders
- Test Description: Copied sets and folders to clipboard, then inspected pending paste behaviour.
- Result: Copy action captured source item; clipboard state persisted for paste.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.8
- Objective Title: Paste sets/folders
- Test Description: Pasted copied items into multiple folders and checked naming conflict handling.
- Result: Paste created destination copy; naming conflicts resolved without overwrite.
- Timestamp (Video Evidence): __________

- Objective ID: FS-2.9
- Objective Title: Combine sets
- Test Description: Combined selected sets and inspected resulting target JSON card list.
- Result: Set combine merged cards into target; combined JSON saved.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3
- Objective Title: Password Protection
- Test Description: Applied lock and unlock actions on sets and folders, checking prompt flow and credential handling.
- Result: Locking workflow enforced protection; only verified credentials granted item access.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.1
- Objective Title: Password protect sets
- Test Description: Applied set-level locking and inspected credential prompts during access attempts.
- Result: Set lock enabled; password hash stored before restricting access.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.2
- Objective Title: Password protect folders
- Test Description: Applied folder-level locking and opened nested content to observe gating behaviour.
- Result: Folder lock applied; protected access required valid password.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.3
- Objective Title: Prompt for password
- Test Description: Opened protected content and checked prompt timing in navigation flow.
- Result: Password prompt appeared before access; flow paused until entry.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.4
- Objective Title: Lock/unlock items
- Test Description: Used lock and unlock actions repeatedly while observing state badges and access flow.
- Result: Lock state toggled correctly; UI and storage reflected status.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.5
- Objective Title: Verify password before access
- Test Description: Entered incorrect and correct passwords, then compared access outcomes and persisted lock state.
- Result: Incorrect password denied access; valid password unlocked item.
- Timestamp (Video Evidence): __________

- Objective ID: FS-3.6
- Objective Title: Store password hashes
- Test Description: Inspected lock records in SQLite to confirm stored credential format.
- Result: Protection credentials saved as hashes; plaintext values were not persisted.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4
- Objective Title: Set Export
- Test Description: Ran import, export, and share workflows, then inspected JSON compatibility and file output.
- Result: Import, export, and sharing flows produced compatible JSON and transferable set files.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.1
- Objective Title: Import structured notes
- Test Description: Imported structured notes into drafts and reviewed parsed card previews.
- Result: Structured notes import populated draft cards from formatted input.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.2
- Objective Title: Export JSON
- Test Description: Exported selected sets and opened output files to inspect JSON payloads.
- Result: Export generated JSON file successfully; content matched source set.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.3
- Objective Title: Share via macOS
- Test Description: Triggered macOS share from a set and checked provided file payload.
- Result: macOS share flow opened with selected set file payload.
- Timestamp (Video Evidence): __________

- Objective ID: FS-4.4
- Objective Title: Support standard JSON structure
- Test Description: Compared exported files with the expected schema fields used by the app.
- Result: Exported schema matched expected JSON structure for interoperability.
- Timestamp (Video Evidence): __________

- Objective ID: FS-5
- Objective Title: Set Persistence
- Test Description: Edited sets over time, then compared autosave files with database metadata for sync.
- Result: Persistence workflow kept files and metadata synchronised during edits and file operations.
- Timestamp (Video Evidence): __________

- Objective ID: FS-5.1
- Objective Title: Auto-save sets
- Test Description: Edited sets over time and checked autosaved snapshots between interactions.
- Result: Auto-save preserved edits during workflow; recoverable state remained available.
- Timestamp (Video Evidence): __________

- Objective ID: FS-5.2
- Objective Title: Store sets in user directories
- Test Description: Inspected user directory paths after save actions to confirm storage location.
- Result: Set files stored under user directory path for active account.
- Timestamp (Video Evidence): __________

- Objective ID: FS-5.3
- Objective Title: Sync JSON with database
- Test Description: Compared set JSON content with database metadata after each save cycle.
- Result: JSON and metadata remained synchronised after save operations.
- Timestamp (Video Evidence): __________

- Objective ID: FS-5.4
- Objective Title: Track file paths
- Test Description: Moved and renamed files, then inspected tracked paths in metadata tables.
- Result: Path updates persisted on move and rename operations.
- Timestamp (Video Evidence): __________

- Objective ID: FS-5.5
- Objective Title: Handle file operations safely
- Test Description: Repeated create, move, and delete operations while monitoring file error handling.
- Result: File operations used guarded checks; partial state updates were avoided.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Flashcard Content & Generation (FC)

Covers manual editing, structured parsing, LLM generation, media support, and markup handling.

────────────────────────────────

- Objective ID: FC-1
- Objective Title: Manual Card Creation
- Test Description: Edited card content directly, then reopened drafts and saved files to confirm continuity.
- Result: Manual authoring workflow behaved correctly; card edits and ordering persisted.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.1
- Objective Title: Add flashcards
- Test Description: Added new cards in editor and checked draft count and preview updates.
- Result: New card appended to draft; card count and preview updated.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.2
- Objective Title: Edit terms
- Test Description: Edited term fields across cards and observed saved draft content changes.
- Result: Term edits saved in draft state; rendered content updated immediately.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.3
- Objective Title: Edit definitions
- Test Description: Edited definition fields and compared saved text after reopen.
- Result: Definition edits saved correctly; preview reflected latest content.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.4
- Objective Title: Delete cards
- Test Description: Removed cards from different positions and checked resulting draft structure.
- Result: Card removal updated draft state; deleted entry did not reappear.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.5
- Objective Title: Reorder cards
- Test Description: Reordered cards with move controls and checked saved sequence after reload.
- Result: Card reorder persisted sequence; saved set retained adjusted order.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.6
- Objective Title: Preview before saving
- Test Description: Opened preview before saving and compared displayed cards with draft content.
- Result: Preview showed current draft content before final save.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.7
- Objective Title: Load drafts
- Test Description: Closed and reopened edit flow to check whether prior draft data restored.
- Result: Existing draft loaded on reopen; unsaved edits were restored.
- Timestamp (Video Evidence): __________

- Objective ID: FC-1.8
- Objective Title: Save drafts
- Test Description: Saved drafts manually and inspected stored draft file content.
- Result: Draft snapshot written to storage; reopened with matching content.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2
- Objective Title: Structured Notes Generation
- Test Description: Imported structured note formats and reviewed parsed card pairs across delimiter variations.
- Result: Structured import parser handled supported delimiters and produced valid card pairs.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.1
- Objective Title: Import text input
- Test Description: Pasted raw notes input and observed generated draft entries.
- Result: Raw text input accepted; parser populated draft card pairs.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.2
- Objective Title: Parse formats
- Test Description: Tried supported and malformed formats to inspect parser behaviour.
- Result: Supported formats parsed correctly; invalid patterns returned clear feedback.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.3
- Objective Title: Support tab-separated
- Test Description: Imported tab-separated lines and compared parsed term-definition pairs.
- Result: Tab-separated input parsed into term-definition pairs correctly.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.4
- Objective Title: Support pipe-separated
- Test Description: Imported pipe-delimited lines and checked parsed pair alignment.
- Result: Pipe-delimited input parsed correctly into flashcard pairs.
- Timestamp (Video Evidence): __________

- Objective ID: FC-2.5
- Objective Title: Custom delimiters
- Test Description: Set custom delimiters, imported notes, and reviewed resulting parsed pairs.
- Result: Custom delimiter applied during parsing; generated pairs matched separators.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3
- Objective Title: LLM Generation
- Test Description: Triggered generation from text and documents, then reviewed produced cards and parser output.
- Result: Generation pipeline produced cards from text and documents using local model components.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.1
- Objective Title: Generate from text
- Test Description: Ran generation from plain text and reviewed produced card drafts.
- Result: Generation from text produced card suggestions and populated draft.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.2
- Objective Title: Generate from document
- Test Description: Ran generation from uploaded documents and compared output card quality.
- Result: Document-based generation produced cards and inserted editable output.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.3
- Objective Title: PDF extraction
- Test Description: Imported PDF files and inspected extracted text before generation.
- Result: PDF content extraction succeeded; extracted text fed generation workflow.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.4
- Objective Title: DOCX extraction
- Test Description: Imported DOCX files and inspected extracted text in preprocessing.
- Result: DOCX extraction succeeded; parsed content was used for generation.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.5
- Objective Title: Use on-device LLM
- Test Description: Triggered on-device generation and observed local model execution logs.
- Result: On-device model executed locally; generation completed without remote dependency.
- Timestamp (Video Evidence): __________

- Objective ID: FC-3.6
- Objective Title: Assess flashcard quality
- Test Description: Ran quality assessment on generated cards and reviewed flagged items.
- Result: Quality checks flagged weak cards; acceptable cards passed unchanged.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4
- Objective Title: Media Support
- Test Description: Attached media types in editor and checked playback or rendering in study screens.
- Result: Media attachments stored and rendered correctly across editor and gameplay contexts.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.1
- Objective Title: Attach images
- Test Description: Attached image files to cards and checked display in editor and review views.
- Result: Image attachment saved with card; rendered in supported views.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.2
- Objective Title: Attach audio
- Test Description: Attached audio clips and tested playback from card screens.
- Result: Audio attachment linked correctly; playback worked in card context.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.3
- Objective Title: Attach video
- Test Description: Attached video files and checked rendering in supported card contexts.
- Result: Video attachment stored and displayed during card usage.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.4
- Objective Title: Support formats
- Test Description: Tried multiple media types and inspected acceptance or rejection behaviour.
- Result: Supported media formats loaded; unsupported files were safely rejected.
- Timestamp (Video Evidence): __________

- Objective ID: FC-4.5
- Objective Title: Support media in game modes
- Test Description: Opened game modes with media cards to inspect side-specific rendering.
- Result: Attached media displayed during gameplay on relevant card sides.
- Timestamp (Video Evidence): __________

- Objective ID: FC-5
- Objective Title: Markup Support
- Test Description: Applied markup formatting, then compared rendered output across editor and gameplay views.
- Result: Markup features parsed and rendered formatted card text consistently.
- Timestamp (Video Evidence): __________

- Objective ID: FC-5.1
- Objective Title: Rich text formatting
- Test Description: Applied rich formatting controls and inspected saved markup output.
- Result: Rich text formatting controls applied styles to card content.
- Timestamp (Video Evidence): __________

- Objective ID: FC-5.2
- Objective Title: Parse markdown
- Test Description: Saved marked-up text and checked parser output on reload.
- Result: Markdown parser converted saved markup into formatted output.
- Timestamp (Video Evidence): __________

- Objective ID: FC-5.3
- Objective Title: Display formatted text
- Test Description: Compared formatted text rendering across new set and gameplay views.
- Result: Formatted text rendered consistently across editing and study screens.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Game Modes (GM)

Covers Flashcard Review, Quiz, Blocks, Memory Ladder, and TicTacToe systems.

────────────────────────────────

- Objective ID: GM-1
- Objective Title: Flashcard Review
- Test Description: Completed full review sessions and checked scheduler updates plus recorded summary data.
- Result: Review mode flow executed end to end; scheduling and summary updates were recorded.
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.1
- Objective Title: Display one card
- Test Description: Started review sessions and observed single-card presentation per step.
- Result: Review interface showed one card at a time during session flow.
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.2
- Objective Title: Support media both sides
- Test Description: Loaded media cards in review mode and checked both card sides.
- Result: Front and back media rendered correctly during review.
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.3
- Objective Title: Rate difficulty
- Test Description: Submitted different difficulty ratings and watched scheduling pipeline calls.
- Result: Difficulty rating accepted input; scheduling updates were triggered.
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.4
- Objective Title: Use spaced repetition
- Test Description: Completed review answers and inspected progress-field updates in storage.
- Result: Answer outcomes applied spaced-repetition updates for reviewed cards.
- Timestamp (Video Evidence): __________

- Objective ID: GM-1.5
- Objective Title: Show session summary
- Test Description: Finished sessions and checked summary view plus stored session rows.
- Result: Session summary displayed and persisted review totals.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2
- Objective Title: Quiz
- Test Description: Ran quiz sessions end to end while checking selection, evaluation, and summary recording.
- Result: Quiz flow validated selection, evaluation, feedback, and summary persistence.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.1
- Objective Title: Present questions
- Test Description: Started quizzes and confirmed question prompts loaded from the selected set.
- Result: Quiz presented valid questions from the selected set.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.2
- Objective Title: Adaptive selection
- Test Description: Answered mixed questions to observe adaptive selection changes over rounds.
- Result: Question selection adapted dynamically to performance signals.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.3
- Objective Title: Typed & MC options
- Test Description: Switched typed and MC modes during one run and compared behaviour.
- Result: Typed and multiple-choice modes switched and evaluated correctly.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.4
- Objective Title: Customisation
- Test Description: Changed quiz options before launch and checked runtime configuration effects.
- Result: Custom options changed quiz behaviour for the active session.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.5
- Objective Title: Media support
- Test Description: Opened media-based quiz items and inspected prompt rendering.
- Result: Question media displayed correctly within quiz prompts.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.6
- Objective Title: Evaluate similarity
- Test Description: Entered near and far answers, then observed similarity scoring paths.
- Result: Similarity scoring evaluated typed answers against targets.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.7
- Objective Title: Accept/reject almost
- Test Description: Submitted borderline answers and checked almost-correct handling branches.
- Result: Almost-correct acceptance logic handled borderline answers consistently.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.8
- Objective Title: Immediate feedback
- Test Description: Answered consecutively and observed immediate feedback after each submission.
- Result: Immediate feedback shown after each answer submission.
- Timestamp (Video Evidence): __________

- Objective ID: GM-2.9
- Objective Title: Show session summary
- Test Description: Completed quiz sessions and inspected summary metrics plus session rows.
- Result: Quiz summary showed score metrics and persisted session data.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3
- Objective Title: Blocks
- Test Description: Played Blocks rounds and inspected board events, answer flow, and session storage.
- Result: Blocks flow validated grid logic, hints, answer checks, and final summary recording.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.1
- Objective Title: 10x10 grid
- Test Description: Started Blocks runs and inspected initial board dimensions at launch.
- Result: Blocks board initialised as 10x10 with valid placement rules.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.2
- Objective Title: Adaptive selection
- Test Description: Played several rounds and observed adaptive card choice behaviour.
- Result: Blocks question selection adapted to recent performance.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.3
- Objective Title: Question popups
- Test Description: Advanced gameplay states to trigger question popups and inspect timing.
- Result: Question popups triggered at expected gameplay checkpoints.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.4
- Objective Title: Three shapes
- Test Description: Played until all shape types appeared and compared placement logic.
- Result: All three block shapes spawned and placed correctly.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.5
- Objective Title: Evaluate similarity
- Test Description: Answered typed prompts and followed similarity-evaluation path in flow.
- Result: Blocks answer path used similarity evaluation before scoring.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.6
- Objective Title: Accept/reject almost
- Test Description: Checked borderline submissions to inspect almost-correct handling.
- Result: Almost-correct handling applied consistently in Blocks answers.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.7
- Objective Title: Provide hints
- Test Description: Triggered hints during valid states and observed hint availability rules.
- Result: Hint system provided guidance and respected availability rules.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.8
- Objective Title: End game logic
- Test Description: Forced terminal board states to inspect end-game handling.
- Result: End-game conditions triggered correctly from board state.
- Timestamp (Video Evidence): __________

- Objective ID: GM-3.9
- Objective Title: Session summary
- Test Description: Finished Blocks sessions and checked persisted summary output.
- Result: Blocks summary recorded outcome metrics at session end.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4
- Objective Title: Memory Ladder
- Test Description: Ran Memory Ladder rounds while checking adaptation, timers, progression, and summary writes.
- Result: Memory Ladder flow validated adaptation, timing, progression, and summary persistence.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.1
- Objective Title: Progressive levels
- Test Description: Played through rounds to observe level progression across stages.
- Result: Memory Ladder progressed through levels using defined thresholds.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.2
- Objective Title: Adapt difficulty
- Test Description: Varied answer quality to inspect adaptive difficulty adjustments.
- Result: Difficulty adapted dynamically from response performance.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.3
- Objective Title: Timed MC questions
- Test Description: Ran timed MC rounds and checked timer-constrained answer flow.
- Result: Timed multiple-choice questions enforced countdown constraints.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.4
- Objective Title: Timer tracking
- Test Description: Observed timer values through rounds and checked recorded time fields.
- Result: Timer values were tracked and logged for rounds.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.5
- Objective Title: Promotion/demotion
- Test Description: Produced strong and weak rounds to inspect promotion and demotion paths.
- Result: Promotion and demotion applied from round outcomes.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.6
- Objective Title: Level visualisation
- Test Description: Watched level indicators update during progression through rounds.
- Result: Level progression state was visualised clearly during play.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.7
- Objective Title: Session summary
- Test Description: Completed ladder sessions and checked summary plus persisted session data.
- Result: Memory Ladder summary persisted and displayed analytics.
- Timestamp (Video Evidence): __________

- Objective ID: GM-4.8
- Objective Title: Handle backgrounding
- Test Description: Backgrounded and resumed sessions to inspect state handling and recovery.
- Result: Backgrounding preserved or safely ended session state.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5
- Objective Title: TicTacToe
- Test Description: Played TicTacToe in multiple modes and checked board logic, AI flow, and summary output.
- Result: TicTacToe flow validated board logic, AI behaviour, evaluation, and summary updates.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.1
- Objective Title: PvP & AI modes
- Test Description: Switched between PvP and AI, then compared gameplay setup paths.
- Result: TicTacToe switched correctly between PvP and AI modes.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.2
- Objective Title: Adaptive selection
- Test Description: Played repeated rounds and observed adaptive question selection changes.
- Result: Question selection adapted during TicTacToe progression.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.3
- Objective Title: Track game state
- Test Description: Made sequential moves and inspected board-state updates each turn.
- Result: Board state tracking remained consistent after each move.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.4
- Objective Title: Detect wins/draws
- Test Description: Created win and draw scenarios to inspect result detection logic.
- Result: Win and draw detection triggered at correct states.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.5
- Objective Title: Evaluate similarity
- Test Description: Submitted typed responses and followed similarity-check branch before move resolution.
- Result: Typed answers used similarity scoring before move resolution.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.6
- Objective Title: Accept/reject almost
- Test Description: Checked borderline typed answers and observed almost-correct decision handling.
- Result: Almost-correct handling applied before final decision.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.7
- Objective Title: Adjust AI difficulty
- Test Description: Changed AI settings and compared move choice behaviour at runtime.
- Result: AI difficulty settings changed move-selection behaviour.
- Timestamp (Video Evidence): __________

- Objective ID: GM-5.8
- Objective Title: Session summary
- Test Description: Ended games and checked summary output plus stored session metrics.
- Result: TicTacToe summary captured game totals and performance metrics.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Scheduling & Review Logic (SR)

Covers SM-2 implementation, review scheduling, and performance tracking logic.

────────────────────────────────

- Objective ID: SR-1
- Objective Title: SM-2 Implementation
- Test Description: Fed controlled review grades and compared scheduler outputs against manual SM-2 calculations.
- Result: SM-2 core rules validated; interval and ease updates behaved as defined.
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.1
- Objective Title: Calculate intervals
- Test Description: Fed fixed quality scores into reviews and compared computed interval outputs.
- Result: Interval values updated from quality score using SM-2 rules.
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.2
- Objective Title: Track streaks
- Test Description: Alternated correct and incorrect answers, then inspected streak counters.
- Result: Correct and incorrect streak counters updated per review.
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.3
- Objective Title: Five-point scoring
- Test Description: Used all five score values and compared scheduler behaviour across grades.
- Result: Five-point quality inputs mapped correctly to scheduler updates.
- Timestamp (Video Evidence): __________

- Objective ID: SR-1.4
- Objective Title: Adjust ease factors
- Test Description: Repeated low-grade reviews to inspect ease-factor boundary handling.
- Result: Ease factor adjusted at minimum threshold after low scores.
- Timestamp (Video Evidence): __________

- Objective ID: SR-2
- Objective Title: Review Scheduling
- Test Description: Advanced reviews across due states and compared stored scheduling fields before and after.
- Result: Review scheduling logic validated; due dates and lateness handling updated correctly.
- Timestamp (Video Evidence): __________

- Objective ID: SR-2.1
- Objective Title: Schedule based on intervals
- Test Description: Completed reviews and inspected next_due_at values after each update.
- Result: Next due date scheduled from calculated review intervals.
- Timestamp (Video Evidence): __________

- Objective ID: SR-2.2
- Objective Title: Track last review date
- Test Description: Reviewed cards repeatedly and checked last-review timestamp updates.
- Result: Last review timestamp updated for each completed review.
- Timestamp (Video Evidence): __________

- Objective ID: SR-2.3
- Objective Title: Adjust for lateness
- Test Description: Simulated overdue reviews and inspected lateness adjustment effects.
- Result: Lateness adjustment modified interval progression as defined.
- Timestamp (Video Evidence): __________

- Objective ID: SR-3
- Objective Title: Performance Tracking
- Test Description: Repeated card reviews, then inspected per-card metrics stored for analytics queries.
- Result: Performance tracking persisted per-card review metrics for downstream analytics.
- Timestamp (Video Evidence): __________

- Objective ID: SR-3.1
- Objective Title: Track per-card metrics
- Test Description: Reviewed cards across sessions and queried per-card metric fields.
- Result: Per-card attempts, accuracy, and timing metrics updated.
- Timestamp (Video Evidence): __________

- Objective ID: SR-3.2
- Objective Title: Store review data
- Test Description: Compared review events with stored metric rows in SQLite.
- Result: Review metrics were persisted and reloaded from database.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Statistics & Analytics (SA)

Covers session statistics, performance metrics, charts, and volume tracking.

────────────────────────────────

- Objective ID: SA-1
- Objective Title: Session Statistics
- Test Description: Completed sessions across modes and inspected persisted session rows for required fields.
- Result: Session statistics capture validated; run-level data persisted for later aggregation.
- Timestamp (Video Evidence): __________

- Objective ID: SA-1.1
- Objective Title: Track sessions
- Test Description: Completed sessions in each mode and inspected session logging output.
- Result: Session lifecycle events were recorded for completed runs.
- Timestamp (Video Evidence): __________

- Objective ID: SA-1.2
- Objective Title: Store session data
- Test Description: Opened SQLite after runs and checked persisted session schema values.
- Result: Session rows persisted with mode-specific metric fields.
- Timestamp (Video Evidence): __________

- Objective ID: SA-2
- Objective Title: Game Mode Stats
- Test Description: Opened each mode analytics view and compared displayed metrics with source session data.
- Result: Per-mode analytics validated; metrics loaded correctly for each game mode.
- Timestamp (Video Evidence): __________

- Objective ID: SA-2.1
- Objective Title: Blocks metrics
- Test Description: Opened Blocks stats and compared displayed metrics with source session rows.
- Result: Blocks analytics populated correctly from stored sessions.
- Timestamp (Video Evidence): __________

- Objective ID: SA-2.2
- Objective Title: Quiz metrics
- Test Description: Opened Quiz stats and compared aggregates with stored quiz sessions.
- Result: Quiz analytics populated with score, accuracy, and duration.
- Timestamp (Video Evidence): __________

- Objective ID: SA-2.3
- Objective Title: Memory Ladder metrics
- Test Description: Opened Memory Ladder stats and compared metrics with ladder session data.
- Result: Memory Ladder analytics reflected round and level performance.
- Timestamp (Video Evidence): __________

- Objective ID: SA-2.4
- Objective Title: Flashcard Review metrics
- Test Description: Opened Review stats and compared totals with flashcard review session rows.
- Result: Review analytics aggregated due counts and completion metrics.
- Timestamp (Video Evidence): __________

- Objective ID: SA-3
- Objective Title: Performance Metrics
- Test Description: Checked analytics screens with filters and compared aggregates against persisted data.
- Result: Performance metrics pipeline validated; accuracy trends and filters behaved correctly.
- Timestamp (Video Evidence): __________

- Objective ID: SA-3.1
- Objective Title: Calculate overall accuracy
- Test Description: Compared displayed overall accuracy with manual calculations from session data.
- Result: Overall accuracy computed from persisted answer outcomes.
- Timestamp (Video Evidence): __________

- Objective ID: SA-3.2
- Objective Title: Show trends
- Test Description: Viewed trend charts across time windows and checked update behaviour.
- Result: Trend views updated from chronological performance data.
- Timestamp (Video Evidence): __________

- Objective ID: SA-3.3
- Objective Title: Display charts
- Test Description: Loaded stats charts and inspected populated series values.
- Result: Charts rendered with populated series and labels.
- Timestamp (Video Evidence): __________

- Objective ID: SA-3.4
- Objective Title: View per set
- Test Description: Applied per-set filtering and compared output with selected set records.
- Result: Statistics filtered correctly for the selected set.
- Timestamp (Video Evidence): __________

- Objective ID: SA-3.5
- Objective Title: View per mode
- Test Description: Applied per-mode filtering and compared output with selected mode records.
- Result: Statistics filtered correctly by selected game mode.
- Timestamp (Video Evidence): __________

- Objective ID: SA-4
- Objective Title: Volume Metrics
- Test Description: Compared cumulative totals with underlying session records across repeated app runs.
- Result: Volume metrics validated; cumulative totals matched persisted session records.
- Timestamp (Video Evidence): __________

- Objective ID: SA-4.1
- Objective Title: Total questions
- Test Description: Compared total-question figure with summed answered-question counts.
- Result: Total questions metric aggregated across stored sessions.
- Timestamp (Video Evidence): __________

- Objective ID: SA-4.2
- Objective Title: Total sessions
- Test Description: Compared total-session figure with counted session entries.
- Result: Total sessions metric matched counted session records.
- Timestamp (Video Evidence): __________

- Objective ID: SA-4.3
- Objective Title: Total time
- Test Description: Compared total-time figure with summed duration fields.
- Result: Total study time aggregated from persisted durations.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Application Cohesion & Consistency (AC)

Covers onboarding, performance consistency, and system-wide logic integrity.

────────────────────────────────

- Objective ID: AC-1
- Objective Title: Onboarding
- Test Description: Completed first-use milestones and checked unlock state in achievements data.
- Result: Onboarding achievements triggered on first-use milestones and persisted unlock state.
- Timestamp (Video Evidence): __________

- Objective ID: AC-2
- Objective Title: Performance
- Test Description: Ran performance-based scenarios and inspected achievement updates for correct triggering.
- Result: Performance achievements unlocked from score and accuracy events without duplicates.
- Timestamp (Video Evidence): __________

- Objective ID: AC-3
- Objective Title: Volume
- Test Description: Executed high-volume sessions and checked threshold-based unlock progression.
- Result: Volume achievements unlocked at usage thresholds; unlock rows persisted once.
- Timestamp (Video Evidence): __________

- Objective ID: AC-4
- Objective Title: Consistency
- Test Description: Ran repeated-day study flows and compared consistency unlock behaviour over time.
- Result: Consistency achievements reflected streak behaviour and repeated-study patterns.
- Timestamp (Video Evidence): __________

- Objective ID: AC-5
- Objective Title: Tracking logic
- Test Description: Triggered multiple event paths and inspected achievement writes for duplicate prevention.
- Result: Achievement tracking logic evaluated events consistently and avoided duplicate unlock writes.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Search System (SE)

Covers unified search, real-time results, and result organisation.

────────────────────────────────

- Objective ID: SE-1
- Objective Title: Unified search
- Test Description: Searched mixed entities from one query and inspected merged result ordering.
- Result: Unified search returned mixed item types in one consistent result list.
- Timestamp (Video Evidence): __________

- Objective ID: SE-2
- Objective Title: Real-time results
- Test Description: Typed queries incrementally and observed live result refresh without manual submit.
- Result: Search results refreshed as queries changed, without manual submit actions.
- Timestamp (Video Evidence): __________

- Objective ID: SE-3
- Objective Title: Organised result list
- Test Description: Compared search ordering across folders and sets to confirm stable ranking.
- Result: Result ordering remained stable with expected ranking and structure.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Settings & Configuration (ST)

Covers notifications, sound settings, and persistence of preferences.

────────────────────────────────

- Objective ID: ST-1
- Objective Title: Notifications
- Test Description: Changed notification settings, then reopened app and checked reminder configuration state.
- Result: Notification preference applied and persisted; reminder scheduling reflected updated choice.
- Timestamp (Video Evidence): __________

- Objective ID: ST-2
- Objective Title: Sound settings
- Test Description: Adjusted sound controls during use, then relaunched to confirm persisted levels.
- Result: Sound settings applied immediately; mute and level changes persisted.
- Timestamp (Video Evidence): __________

- Objective ID: ST-3
- Objective Title: Persist settings
- Test Description: Modified several preferences, relaunched app, and compared loaded values with saved state.
- Result: Settings stored and reloaded on relaunch with no state drift.
- Timestamp (Video Evidence): __________

-────────────────────────────────

Streak & Reminder System (SK)

Covers streak calculation, storage, display, and reminder notifications.

────────────────────────────────

- Objective ID: SK-1
- Objective Title: Daily streak calculation
- Test Description: Completed daily study sequences across date boundaries and checked streak transitions.
- Result: Daily streak logic advanced correctly from review activity and date boundaries.
- Timestamp (Video Evidence): __________

- Objective ID: SK-2
- Objective Title: Store streak data
- Test Description: Triggered streak updates, then inspected stored counters after relaunch.
- Result: Streak counters persisted in storage and remained consistent after relaunch.
- Timestamp (Video Evidence): __________

- Objective ID: SK-3
- Objective Title: Display streaks
- Test Description: Compared streak values shown in UI with stored streak records.
- Result: Displayed streak values matched stored counters across relevant screens.
- Timestamp (Video Evidence): __________

- Objective ID: SK-4
- Objective Title: Send reminders
- Test Description: Adjusted reminder settings and checked scheduled reminder behaviour against streak state.
- Result: Reminder flow triggered from streak conditions and respected notification settings.
- Timestamp (Video Evidence): __________

4.4 Testing Evidence

The testing evidence presented in this section demonstrates that the Memorix application meets the functional, algorithmic, and robustness requirements defined in the Specific Objectives section. Testing was conducted iteratively throughout development and formally re-executed following completion of all major subsystems.

Evidence was gathered using a combination of:
	•	Direct user interaction and UI observation
	•	Xcode debugging tools and breakpoints
	•	Console logging
	•	Database inspection using SQLite queries
	•	Controlled input data for algorithm verification
	•	macOS Activity Monitor and Xcode Instruments for performance monitoring

The purpose of this section is to present evidence outputs and outcomes, while detailed test scope remains in 4.3 and objective mapping remains in 4.4 Objective Traceability Matrix.

⸻

4.4.1 Functional Verification Evidence

Functional evidence was recorded by executing complete user workflows and checking both visible behaviour and persistence changes.

Representative outputs include:
	•	UI state transitions matching expected results
	•	Matching row updates in SQLite tables
	•	Correct file and folder state after operations
	•	Session summary values matching manual checks

This confirmed consistency between interface behaviour and stored state.

⸻

4.4.2 Algorithmic Validation Evidence

Algorithm evidence used controlled inputs and manual expected-output checks, then compared outputs to runtime values and database state.

Evidence confirms:
	•	SM-2 scheduling updates matched expected interval and ease outcomes
	•	Search depth and ranking behaviour matched expected traversal results
	•	TicTacToe AI selected expected moves under deterministic conditions
	•	Memory Ladder adaptation outputs stayed within expected ranges
	•	Semantic evaluation correctly separated correct, almost, and incorrect answers

⸻

4.4.3 Integration Testing Evidence

Integration evidence confirms that cross-subsystem updates occurred in a single user flow without inconsistent state.

Verified outcomes include:
	•	Session completion updating scheduling, analytics, achievements, and streak records
	•	Account deletion removing related records and files
	•	Database transactions preserving referential integrity during multi-step operations

⸻

4.4.4 Robustness & Edge Case Evidence

Edge-case evidence confirmed that failure paths were handled without crashes and with consistent fallback behaviour.

Observed outcomes included stable UI state, clear error feedback, and preserved data integrity under invalid input, missing data, and unavailable dependency conditions.

⸻

4.4.5 Objective Traceability

Objective traceability is maintained in 4.4 Objective Traceability Matrix, where each objective ID is paired with a verification result and evidence timestamp.

⸻

4.4.6 Demonstration Video Evidence

Demonstration video evidence was recorded to show representative functional flows and algorithm outcomes in real-time.

Demonstration Video Link:
[Insert YouTube link here]

4.5 Performance Metrics

Performance testing was conducted to evaluate the efficiency and resource impact of the Memorix application under realistic usage conditions. Measurements were collected using:
	•	Xcode Debug Navigator
	•	Xcode Energy Report
	•	macOS Activity Monitor
	•	Instruments (Time Profiler where necessary)

Performance was monitored while executing typical user workflows, including:
	•	Completing full Quiz sessions
	•	Running Memory Ladder rounds
	•	Executing TicTacToe AI at higher depths
	•	Performing search queries
	•	Generating flashcards using LLM
	•	Navigating between large flashcard sets

The following subsections analyse CPU usage, memory consumption, energy impact, disk activity, and network behaviour.

⸻

4.5.1 CPU Usage

CPU utilisation was monitored using the Xcode Debug Navigator while the application was running.

Under idle conditions (Home View open, no active game mode), CPU usage remained low, typically under 5–8%, demonstrating that no unnecessary polling or background processing occurs.

During active gameplay:
	•	Quiz Mode produced moderate CPU usage when evaluating answers and updating statistics.
	•	Memory Ladder briefly increased CPU utilisation when calculating Rasch probabilities and updating theta values.
	•	TicTacToe AI produced short spikes during minimax evaluation, particularly at higher depth settings.

These spikes were expected due to recursive tree traversal and heuristic evaluation. However, CPU returned to baseline immediately after move selection, indicating that the algorithm executes efficiently and does not leave background computation running.

No sustained high CPU usage was observed outside of intentional computational phases.

This confirms that advanced algorithms (minimax, BFS, SM-2 scheduling, semantic similarity scoring) execute efficiently and do not cause continuous processor strain.

⸻

4.5.2 Memory Usage

Memory usage was monitored via the Debug Navigator and Activity Monitor.

At application launch, baseline memory usage stabilised at approximately 35–45 MB. During extended sessions involving:
	•	Large flashcard sets
	•	Image attachments
	•	AI-assisted evaluation

Memory usage increased moderately but remained stable without continuous growth.

Critically, no memory leaks were observed:
	•	Memory returned to near-baseline levels after leaving heavy views (e.g., game modes).
	•	Repeated navigation between views did not cause cumulative memory increase.

LLM model loading temporarily increased memory consumption, as expected when loading a transformer model into memory. However:
	•	The model is loaded only when required.
	•	Memory usage stabilises after initial loading.
	•	No uncontrolled growth occurs during inference.

This indicates appropriate memory management and absence of retain cycles or runaway allocations.

⸻

4.5.3 Energy Impact

Energy usage was evaluated using the Xcode Energy Report (see screenshot above).

During idle operation, energy impact remained low to moderate.

Energy impact increased during:
	•	Continuous TicTacToe AI evaluation
	•	Rapid search queries
	•	Flashcard generation using LLM

The Energy Report identified CPU wake activity during computational bursts (e.g., minimax recursion). However:
	•	Wake counts dropped immediately after computation completed.
	•	No persistent idle prevention was detected.
	•	App Nap behaviour remained enabled when the app was inactive.

The system avoids continuous timers or polling loops, meaning energy usage scales with user interaction rather than running persistently in the background.

Overall, energy impact is proportional to algorithm complexity and remains within expected bounds for an educational application performing real-time evaluation and adaptive computation.

⸻

4.5.4 Disk Activity

Disk activity was monitored during:
	•	Flashcard set creation
	•	JSON persistence
	•	Session recording
	•	Achievement updates

Disk writes occurred only when:
	•	Saving sets
	•	Updating spaced repetition progress
	•	Persisting session data

There was no continuous disk activity during idle states or gameplay.

SQLite transactions were short-lived and atomic. No excessive disk writes were detected.

This confirms efficient persistence design and avoidance of unnecessary file operations.

⸻

4.5.5 Network Activity

Memorix is designed as a primarily offline application.

Network activity occurs only when:
	•	Downloading the LLM model (initial setup)
	•	Using macOS sharing services

During normal operation, including quiz sessions and flashcard review, network usage remained at zero.

This confirms:
	•	No background telemetry
	•	No unintended network requests
	•	Full offline usability

⸻

4.5.6 Performance Under Stress Conditions

Additional stress tests were performed:
	•	Loading large flashcard sets
	•	Running multiple consecutive sessions
	•	Repeating AI inference
	•	Performing rapid search queries

The application remained responsive throughout testing.

No crashes, UI freezes, or memory escalation were observed.

Algorithm-heavy components (minimax, semantic similarity scoring, Rasch updates) produced brief computational spikes but did not degrade overall application responsiveness.

⸻

4.5.7 Summary of Performance Evaluation

Sections 4.5.1 to 4.5.6 show that the application remains responsive with stable resource usage under both normal and stress conditions.
