# Memorix

**The best place for all your flashcards, notes, and study progress.**

A native macOS flashcard learning app with five interactive game modes, an SM-2 spaced repetition engine, on-device AI flashcard generation and answer verification, detailed statistics, and an achievement system — all stored locally on your Mac.

---

## Table of Contents

- [What is Memorix?](#what-is-memorix)
- [Requirements](#requirements)
- [Getting Started](#getting-started)
- [Accounts & Login](#accounts--login)
- [The Home Screen](#the-home-screen)
- [All Sets: Organising Your Flashcards](#all-sets-organising-your-flashcards)
- [New Set: Creating Flashcards](#new-set-creating-flashcards)
- [Game Modes](#game-modes)
- [Spaced Repetition (SM-2)](#spaced-repetition-sm-2)
- [Search](#search)
- [Statistics](#statistics)
- [Achievements](#achievements)
- [Settings](#settings)
- [Keyboard Shortcuts](#keyboard-shortcuts)
- [Import / Export](#import--export)
- [Data, Storage & Privacy](#data-storage--privacy)
- [Frequently Asked Questions](#frequently-asked-questions)
- [Project Structure](#project-structure)
- [Technology](#technology)

---

## What is Memorix?

Memorix is a flashcard study application designed to help you memorise and retain information. It goes beyond simple digital flashcards by combining:

- **Five game modes** — study the same cards in ways that keep your brain engaged.
- **Spaced repetition** — an SM-2 scheduling algorithm that shows you cards *right before you are about to forget them*, so you study less and remember more.
- **Adaptive learning** — every mode prioritises the cards that need your attention most (overdue cards, difficult cards, unstable cards).
- **On-device AI** — generate flashcards from your notes or documents, and verify typed answers for meaning, all running locally on your Mac.
- **Progress tracking** — detailed per-mode statistics, charts, and a system of achievements to keep you motivated.

Everything you create is stored locally on your Mac — no accounts in the cloud, no subscription, and no internet required for day-to-day use.

---

## Requirements

- **macOS 26** or later
- **Apple Silicon (M1 or newer) recommended** — required for the on-device AI features (flashcard generation and AI answer verification). All other app features work on any supported Mac.
- **Xcode 26** if you want to build the project from source.
- **Internet connection only on first use of the AI features** — a one-time download of the on-device AI model (~4 GB) is required. Everything else works fully offline.

## Getting Started

1. **Launch Memorix** — you are greeted by the welcome screen.
2. **Create an account** (see [Accounts & Login](#accounts--login)) or sign in if you already have one.
3. **Create your first set** — click **New Set** in the sidebar, add a few cards, and save.
4. **Pick a game mode** — open the set in **All Sets** (or click it on the Home screen) and choose a mode to start studying.

> **Tip:** the fastest way to start is to hit **⌘N** (New Set), type a few term/definition pairs, and press **⌘S** to save.

---

## Accounts & Login

All accounts are stored **locally** on your Mac — there is no server.

### Creating an account

- Your username must be **at least 3 characters** long, and cannot contain spaces, tabs, newlines, or colons. Usernames must be unique.
- Your password must pass a strength check: a minimum length, and a mix of upper-case letters, lower-case letters, digits, and special characters. Common or low-entropy passwords are rejected, and a live strength indicator shows you how strong your password is.
- Passwords are stored as **salted, hashed values** (SHA-256 with a cryptographically secure salt) — they are never stored in plain text.

### Signing in

- Enter your username and password.
- Tick **Remember Me** to stay signed in between launches (auto-login next time you open the app).
- Use **Log Out** in Settings to clear the remembered login.

### Forgot password

- You can reset a forgotten password **without email**: you confirm your username and enter a **recovery code** set up with your account. Recovery codes work like passwords — they are stored only as a secure one-way hash.
- Once verified, you can set a new password (which must still pass the strength check).

### Account management (Settings)

- **Profile picture** — click your profile image to upload a custom photo (stored in your user media folder).
- **Change username** — pick a new unique username.
- **Change password** — verify your current password and set a new one.
- **Delete account** — permanently deletes your account, all sets, statistics, media, and files. You must type **"delete"** to confirm. This cannot be undone.

---

## The Home Screen

The Home screen is your dashboard. It shows a set of interactive widgets:

- **Streak widget** — how many days in a row you've studied. Orange while your streak is alive, grey if you would break it by skipping today.
- **Questions answered** — total questions answered across all game modes.
- **Due cards** — sets with cards scheduled for review today per the SM-2 algorithm.
- **Sets list** — which sets appear can be configured in Settings (**Home Content** option: recent sets, recommended sets prioritising due cards, or oldest sets first).
- **Quick play** — launch any game mode directly from the Home screen.

Click any widget to open a detail view with more information.

---

## All Sets: Organising Your Flashcards

**All Sets** is a column browser for your sets and folders — similar to Finder's column view.

### Structure

- Sets live inside **folders**. You can create **nested folders** (folders inside folders) to any depth.
- The **leftmost columns** navigate the hierarchy; the **detail pane** on the right shows the selected set.
- Columns are **resizable** — drag the divider between columns to suit your content.

### Set & folder actions

Select a set or folder, then use the toolbar at the bottom of the window to:

- **Open** a set — shows its cards and gives access to every game mode.
- **Rename** — change the name of a set or folder (names must be unique in their location).
- **Duplicate** — make a copy of a set (or a folder and everything inside it).
- **Move** — relocate a set or folder to a different folder.
- **Combine** — merge two or more sets into one new set.
- **Copy / Paste** — copy a set and paste it elsewhere with **⌘C / ⌘V**.
- **Delete** — remove a set or folder (with confirmation where appropriate).
- **Lock** — password-protect a set or folder.
- **Export** — save a set as a JSON file you can share or back up.

### Password protection

- You can lock a **set** or an entire **folder** with a password.
- Locking a folder protects **everything inside it**, including nested folders.
- Locked items show a lock indicator; opening them asks for the password first.

---

## New Set: Creating Flashcards

The **New Set** screen is where you build flashcard sets. You can also use it to edit an existing set (opened from All Sets / set details).

### Adding cards manually

- Add as many cards as you like; each card has a **term** (front) and a **definition** (back).
- **Edit** and **delete** cards at any time before saving, and **reorder** them by dragging.
- A **live preview** shows exactly how your card will look when studying.
- Unsaved edits are kept in memory — nothing is committed to disk until you **Save**.

### Importing cards from text

Paste multiple cards at once in the **Import Cards** sheet:

- Separate **term and definition** with a separator (tab or pipe by default, with a custom separator option).
- Separate **each card** with a new line (or a custom card separator such as `\n\n`).
- Example (tab-separated):

  ```
  Photosynthesis	Process by which plants convert light into chemical energy
  Mitochondria	Organelle that produces energy for the cell
  ```

- Blank or malformed cards are skipped automatically.

### AI flashcard generation

Turn a wall of text into study-ready flashcards:

1. Open the **Generate** sheet.
2. Paste your notes **or** upload a document (**PDF** or **DOCX**, up to **50,000 characters**).
3. The app downloads and loads the **Qwen 2.5 7B** language model *on your device* (first use only; you can see the download progress).
4. The AI extracts every key concept and creates separate, concise flashcards — terms are phrased as questions or statements ("What is…?", "How does…?", "Define…", "List…", "True or false:…"), and definitions are kept short.
5. Generated cards pass through an automatic **quality filter** that removes weak or unanswerable cards.
6. **Preview results** — keep the cards you want, or cancel generation. Nothing is added to your set without your approval.
7. The model is **unloaded from memory** afterwards, so it does not keep consuming resources.

> All AI processing happens **locally**. Your notes never leave your Mac.

### Media attachments

Attach media to the term and/or definition side of any card:

- **Images:** PNG, JPG, GIF, HEIC
- **Audio:** MP3, M4A, WAV, AIFF
- **Video:** MP4, MOV, M4V
- File size limits are enforced per media type.
- Media is stored in your user cache folder and plays/displays inside the set editor, the card preview, and every game mode.

### Rich text markup

Both sides of a card support lightweight markup that renders as formatted text everywhere in the app:

- `**bold**`, `*italic*`, `__underline__`, `~~strikethrough~~`
- `# headings`, `-` bullet lists, numbered lists
- `` `inline code` ``, code blocks
- Highlight colours, links, and HTML entities

Use the **formatting toolbar** below the card editor to insert markup, or type it yourself.

---

## Game Modes

Every game mode uses **adaptive card selection**: cards are chosen based on their SM-2 spaced repetition data, so you always review the cards that are most due and closest to your target difficulty. Sound effects can be toggled per mode in Settings.

### Flashcard Review

The classic study mode.

- Cards appear one at a time: **term first**, **click the card (or press Space) to flip** to the definition. Media displays on either side.
- Navigate with arrow keys or on-screen buttons.
- Rate each card on a five-point scale:
  - **Perfect** — remembered instantly (quality 5)
  - **Good** — correct with a little hesitation (quality 4)
  - **Hard** — correct but struggled (quality 3)
  - **Near Miss** — almost got it (quality 2)
  - **Blackout** — completely forgot (quality 1)
- Your rating feeds the SM-2 scheduler, which calculates the next review date for that card.
- When every card is rated, a **session summary** shows cards reviewed, accuracy percentage, average difficulty, and how many cards are scheduled for tomorrow.
- Quitting mid-session asks for confirmation so your progress is not lost.

### Quiz

- Choose from the options sheet: **shuffle questions**, **question directions** (Term → Definition and/or Definition → Term), **question count**, and question style.
- Two answer styles are supported: **typed answers** and **multiple choice**.
- Typed answers are checked for *meaning* rather than exact wording — a similarity engine (edit distance, token overlap, character trigrams, key-phrase coverage) decides if your answer is "almost correct", and the app can also verify using the **on-device AI model**.
- When an answer is close but not exact, you can **accept or reject** it.
- You get immediate feedback, and after a wrong answer the correct one is shown.
- An **AI verification** step gives a confidence score for tricky answers.
- A session summary reports correct/incorrect counts, score percentage, and accuracy metrics.

### Blocks

A Tetris-style study game.

- Answer **flashcard questions** to earn blocks; each question popup must be answered correctly to place a shape.
- Three **block shapes** are offered at a time; shapes can be **rotated** before placement (or regenerated).
- Place shapes on a 10×10 grid; **clear lines** by completing full rows or columns.
- Typed answers are evaluated for similarity, with accept/reject for near misses (and optional AI verification).
- The **hint system** analyses the board and suggests good placements, with visual indicators.
- The game ends when the grid fills — you see a game-over screen and a summary with score, blocks placed, lines cleared, high scores, and hint usage.

### Memory Ladder

A fast-paced, adaptive-level game.

- There are **8 levels** (Beginner → Grandmaster). Higher levels have harder target difficulty, more cards per round, and **shorter time limits** (20 s down to 5 s).
- Each round you answer a batch of **multiple-choice questions** with a visible countdown; your response time is measured per card.
- The level adapts to you: answer well and you are **promoted**, struggle and you are **demoted**, average performance keeps you in place.
- Difficulty adaptation uses a **Rasch model** — the app estimates your ability (theta) and tunes question difficulty accordingly.
- Speed and correctness both affect card difficulty in the SM-2 scheduling.
- A summary shows the highest level reached and session data, and rounds are saved even if you exit early.

### Tic-Tac-Toe

Study while playing tic-tac-toe.

- Choose **Player vs Player** (two players on one device) or **Player vs AI**.
- Answer flashcard questions to claim your square; correct answers place your mark, wrong answers let the opponent play.
- The AI uses **minimax with alpha-beta pruning** and **temperature-based randomness**, and adapts its difficulty to your performance (there is a visual "thinking" indicator while it decides).
- Supports typed and multiple-choice answers, near-miss accept/reject, and AI verification.
- Win and draw detection, game restart, and a full session summary (result, statistics).
- Games are saved with all moves, so you can review them in Statistics.

---

## Spaced Repetition (SM-2)

Memorix implements the classic **SM-2** spaced repetition algorithm under the hood:

- Every review in any mode assigns a **quality score** (1–5) based on how well you remembered the card (using the rating in Flashcard Review, or correctness + response time elsewhere).
- A per-card **ease factor** is adjusted with a non-linear formula: cards you remember well are scheduled further away; cards you struggle with come back sooner.
- **Intervals** grow over time: new cards are reviewed frequently (learning phase), then the gap grows exponentially once you demonstrate mastery.
- Correct streaks are tracked and reset when you slip up; late reviews adjust the next interval accordingly.
- The **adaptive card selector** scores every card by combining urgency (how overdue it is), difficulty gap (how close it is to your target difficulty), and stability — so the next card you see is always the one most worth seeing.

Result: you study less in total, and remember more.

---

## Search

A unified search bar is available in the sidebar and on the All Sets screen:

- Searches across **set names, folder names, terms, and definitions**.
- Results are ranked — exact matches score higher, and items closer to the root of your folder tree score higher than deeply nested ones.
- Search hits are highlighted with context around the match. Selecting a result **navigates directly** to that set or folder.
- Works from the **⌘F** find shortcut in your current view.

---

## Statistics

The **Stats** section gives you a complete picture of your progress for each game mode:

- **Flashcard Review** — cards reviewed, accuracy, average difficulty, review history.
- **Quiz** — sessions, perfect scores, average accuracy, score progression.
- **Blocks** — high scores, lines cleared, blocks placed, score progression charts, and a unique **placement heat map** showing where you tend to place blocks on the grid.
- **Memory Ladder** — sessions, total rounds, highest and average level reached, total/avg score.
- **Tic-Tac-Toe** — games played, win/loss ratio, per-game move history.
- **Unified view** — cumulative totals: questions answered, sessions completed, time spent studying.

Every session is stored with granular detail. Click a session to open a **session detail** view. Filter statistics per set where available, and view trends as **line charts**.

---

## Achievements

Memorix unlocks achievements automatically as you study — you get a system notification and a success sound when each one lands. They are tracked persistently in the database, so each achievement can only be unlocked once.

Achievements fall into four categories:

- **Onboarding** — first login, first set created, first session in each game mode.
- **Performance** — perfect scores, high accuracy thresholds (70%, 80%, 90%), Blocks scores of 500+, Memory Ladder level 5+.
- **Volume** — total questions answered (100 → 5000), total sessions completed (per mode), total time studied (30 min → 2 hrs).
- **Consistency** — streaks (3 and 7 days), variety (3 modes in one day), regular play.

The **Achievements** screen shows every achievement with its description, icon, points, category, and your progress towards unlocking it.

---

## Settings

Settings lives under the **gearshape** item in the sidebar, and via **⌘,**.

### Notifications & streak reminders

- **Enable Notifications** — master switch (the app asks macOS for notification permission on first use).
- **Streak Reminders** — reminders to keep your streak alive. A custom reminder time can be configured (tested via the View menu toggle if enabled).
- **Daily Study Reminders** — a daily nudge at a **reminder time** you choose.
- **Weekend Reminders** — include weekends in the reminder schedule.

### Sounds

- A global **sound effects** switch, plus per-mode toggles for Quiz, Blocks, Tic-Tac-Toe, Memory Ladder, Flashcard Review, and testing sounds.

### Display

- **Theme** — Light, Dark, or System; the app also reacts live to macOS appearance changes.
- **Home Content** — choose what the Home screen shows: recent sets, recommended sets (due cards first), or oldest sets.

### Account

Profile picture, username change, password change, log out, and account deletion (all described in [Accounts & Login](#accounts--login)).

---

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| **⌘N** | New Set |
| **⌘O** | Open Set (jump to All Sets) |
| **⌘S** | Save current set |
| **⌘I** | Import cards |
| **⌘1** | Home |
| **⌘2** | All Sets |
| **⌘3** | New Set |
| **⌘4** | Stats |
| **⌘5** | Achievements |
| **⌘,** | Settings |
| **⌘F** | Search (in current view) |
| **Space / click** | Flip card in Flashcard Review |
| **← ↑ ↓ →** | Navigate cards in Flashcard Review |

> The View menu also contains developer/testing toggles (e.g. "Show Demo Tools", ⌘7–⌘9). These are used during development/QA and can be hidden from the menu.

---

## Import / Export

- **Export** — any set can be exported as a **JSON file** using the system share sheet (File menu → Export).
- **Import** — a set can be imported back from a JSON file (File menu → Import; the app validates the file structure).
- **Import Cards (text)** — covered in [New Set: Creating Flashcards](#new-set-creating-flashcards).
- **Share** — share an exported set using macOS sharing services.

---

## Data, Storage & Privacy

- **Database** — a local SQLite database (`~/Library/Application Support/`) stores accounts, sets metadata, flashcards, progress, sessions, achievements, and settings. Foreign keys and transactions keep it consistent.
- **Set files** — every set is also persisted as a **JSON file** in `Application Support/appData/<username>/`, organised exactly like your folder tree. A sync layer keeps files and database in step.
- **Media** — attachments live in a per-user media/cache folder and are referenced by path.
- **AI model** — the Qwen 2.5 7B model is downloaded to your local MLX cache on first AI use.
- **Privacy** — nothing is uploaded anywhere. No analytics, no telemetry, no network requests for your data. Delete your account and *everything* (database, sets, media) is removed.
- **Passwords & recovery codes** are stored only as salted SHA-256 hashes.

---

## Frequently Asked Questions

**Do I need an internet connection to use Memorix?**
No — only the first use of the AI features (flashcard generation / AI verification) downloads the model. Everything else is fully offline.

**The AI button says "downloading" — is it stuck?**
The Qwen 2.5 7B model is around 4 GB. The first download takes a while depending on your connection; progress is shown in the UI. Subsequent uses are instant.

**I typed the answer slightly differently and it was marked wrong.**
Typed answers are judged on meaning, not wording. When an answer is close, Memorix flags it as **almost correct** and asks you to accept or reject it. If the on-device AI model is available, it can also verify the semantics of your answer.

**Where is my data stored?**
Locally, on your Mac (see [Data, Storage & Privacy](#data-storage--privacy)). Everything is tied to your local account.

**Can I move my sets to another Mac?**
Yes — export sets as JSON and import them on the other machine.

**Why does a card keep showing up in review?**
SM-2 schedules cards based on your ratings. Cards rated "Blackout" or "Near Miss" come back sooner — that is the algorithm working as intended.

---

## Project Structure

```
Memorix/
├── MemorixApp.swift            App entry point, menus, keyboard shortcuts
├── Achievements/               Achievement definitions (onboarding, performance, volume, consistency)
├── Database/                   SQLite schema and database management
├── Game Modes/                 Game modes + shared session tracking & adaptive card selection
│   ├── Flashcard Review/       Review mode: logic + UI
│   ├── Quiz/                   Quiz mode: logic + UI
│   ├── Blocks/                 Blocks mode: logic + UI
│   ├── Memory Ladder/          Memory Ladder: logic + UI
│   └── TicTacToe/              Tic-Tac-Toe: logic (minimax AI) + UI
├── Search/                     Unified search index and search bar
├── Spaced Repetition Algorithm/  SM-2 scheduler, difficulty labelling
├── Utils/                      Shared utilities: session, settings, media, sounds,
│   │                           markup parser, flashcard generation/AI, notifications
│   └── FlashcardGenerator/     On-device AI generation pipeline
├── Views/                      Feature screens (Home, All Sets, New Set, Stats, Settings, …)
└── Assets.xcassets/            App icon and asset catalog
```

## Technology

- **Swift + SwiftUI** (macOS native), with AppKit integrations where needed
- **SQLite / SQLite.swift** for persistent storage with transactional writes
- **MLX** (Apple) + **Qwen 2.5 7B** for fully on-device AI flashcard generation and answer verification
- **SM-2** spaced repetition with adaptive card selection
- **Minimax + alpha-beta pruning** with temperature-based move selection (AI tic-tac-toe opponent)
- **Rasch model** for ability estimation and adaptive difficulty (Memory Ladder)
- Multi-metric semantic similarity scoring (edit distance, Jaccard, trigram cosine, phrase coverage) for typed answers