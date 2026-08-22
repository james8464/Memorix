# Memorix

A flashcard app for macOS built around one idea: if you review a card just before you're about to forget it, you remember it for good. Memorix handles the "just before you forget it" part for you.

You get five different ways to study your cards, an AI that can turn your notes into flashcards, proper stats, and enough small rewards to keep you coming back. Everything lives on your own Mac. No server, no subscription, no ads.

## Quick start

1. Launch Memorix and create an account. It takes about a minute and stays on your machine.
2. Press Command+N, or click New Set in the sidebar.
3. Type a few cards. A card is a term on the front and a definition on the back.
4. Press Command+S to save.
5. Go to Home, click your set, and start with Flashcard Review. That's the gentlest mode.

The rest of this page goes through everything in the order you'll meet it.

## Accounts

Your account exists only on your Mac, so there's no email address or anything to verify.

Usernames need at least 3 characters and can't contain spaces, tabs, or colons. They also have to be unique. Passwords need to be reasonably strong (decent length plus a mix of upper case, lower case, digits, and a special character or two), and Memorix shows a live strength meter while you type. Nothing is ever stored in plain text; passwords are salted and hashed before they're saved.

If you forget your password there's a recovery flow that doesn't need email: you confirm your username, enter the recovery code tied to your account, then set a new password.

Tick Remember Me when you sign in and Memorix logs you in automatically next time. Log out whenever you want from Settings.

A few other account bits live in Settings:

- A profile picture. Click it to replace it.
- Changing your username.
- Changing your password.
- Deleting your account entirely. You have to type "delete" to confirm, and it wipes your sets, stats, media, everything. There's no undo.

## The home screen

Your dashboard after signing in. It shows your current study streak, how many questions you've answered in total, which sets have cards due today, and a list of sets to pick from. You can also jump straight into any game mode from here.

Click any widget for a more detailed view.

One option worth knowing about: the set list on the home screen can show recent sets, recommended sets (due cards first), or the oldest first. That's in Settings, under Home Content.

## Sets and folders

Sets are collections of flashcards. Folders contain sets, and folders can sit inside other folders as deep as you like. All Sets shows your whole tree in a Finder-style column browser, and the divider between columns can be dragged to resize them.

Select any set or folder and the toolbar at the bottom offers: open, rename, duplicate, move, combine (merge two or more sets into one), copy and paste (Command+C / Command+V), delete, lock, and export.

Locking is worth explaining. You can password-protect a single set or a whole folder. Locking a folder protects everything inside it, including nested folders, and you're asked for the password before anything locked opens. Only the hash of your password is stored.

## Making flashcards

The New Set screen is where cards are built, whether it's a brand new set or editing an existing one. Cards can be added, edited, deleted, and reordered by dragging. A preview shows what each card will look like when you're studying, and nothing actually saves until you hit Save, so feel free to experiment.

There are three ways to get cards in.

### Writing them yourself

The straightforward path. Add a card, type the term and definition, done. The preview keeps you honest about how it'll actually look.

### Pasting a list

The Import Cards sheet accepts a whole list at once. The term and definition are separated by a tab or a pipe, and each new line is a new card (a custom separator is available too). Like so:

```
Photosynthesis	Process by which plants convert light into chemical energy
Mitochondria	Organelle that produces energy for the cell
```

Anything blank or malformed is skipped, so you don't have to scrub your list first.

### AI generation

Open the Generate sheet and either paste your notes or drop in a PDF or DOCX (up to 50,000 characters). The app runs a language model on your machine (Qwen 2.5 7B, roughly 4 GB, downloaded once on first use) which reads the text and writes flashcards, phrasing each front as a question or prompt ("What is...?", "How does...?", "List...", "True or false:...") and keeping the backs short.

Generated cards are filtered for quality and shown to you as a preview, so you pick which ones to keep. Nothing gets added without your say-so, and once you're done the model is unloaded from memory so it stops hogging resources.

Your notes never leave your Mac. All of it runs locally.

### Media and formatting

Both sides of a card can carry an image (PNG, JPG, GIF, HEIC), audio (MP3, M4A, WAV, AIFF), or video (MP4, MOV, M4V), with size limits per type. Media plays back in the editor, the preview, and every game mode.

Card text supports simple markup: bold, italic, underlined, strikethrough, headings, bullet and numbered lists, code, links, and highlight colours. Rather than typing the syntax by hand, use the formatting toolbar under the editor, which inserts it for you.

## Game modes

All five modes pick cards the same smart way: the most overdue cards, matching your difficulty level, come first. Beyond that each mode plays differently, so pick whichever keeps you engaged.

**Flashcard Review.** The classic. A card shows its term, you flip it (click or press Space), and rate how it went: Perfect, Good, Hard, Near Miss, or Blackout. The scheduler turns each rating into the card's next review date. You get a session summary at the end, and quitting early asks first (ratings you've already given are kept).

**Quiz.** Configurable before each run: shuffle or not, term-to-definition, definition-to-term, or both, how many questions, and typed versus multiple choice. Typed answers are judged on meaning rather than exact wording (a mix of edit distance, token overlap, character trigrams, and phrase coverage), and a close-but-not-perfect answer gets an accept/reject prompt. If the AI model is downloaded it can also double-check tricky answers. Wrong answers always show the correct one afterwards.

**Blocks.** Tetris with questions attached. Answer the popup correctly and you earn a block shape; three shapes are offered at a time and each can be rotated before you drop it. Fill a full row or column and it clears. A hint system analyses the board and points at sensible spots if you get stuck. The game ends when the grid fills, and the summary tracks score, blocks placed, lines cleared, and hint usage.

**Memory Ladder.** Eight levels from Beginner to Grandmaster. Each level is a batch of multiple choice questions with a countdown, and the timer gets harsher as you climb (20 seconds at the bottom, 5 at the top). Answer well and you're promoted; mess up and you're demoted. Behind the scenes the app estimates your ability as you play and tunes difficulty to match, so you keep getting pushed without being buried.

**Tic-Tac-Toe.** Answer a question correctly to claim a square. Play another person on the same device, or the AI, which works through a minimax game tree with alpha-beta pruning and adjusts how hard it tries based on your performance. There's a little thinking indicator while it considers its move. Correct answers put your mark down; wrong ones hand the turn over. Games are saved move by move so you can replay them in Stats.

## How the scheduling works

You don't need to read this to use the app, but it explains why cards show up when they do.

Every answer you give earns a quality score from 1 to 5 (the five Flashcard Review ratings map straight onto it). The app keeps two numbers per card: an ease factor and a review interval. Easy answers push the ease factor up and the interval out, so cards you know come back later. Struggles do the opposite and drag them back sooner. New cards are reviewed frequently at first, and the gap grows as you prove you know them.

That's the whole trick of SM-2, the classic algorithm under the hood. The result is you review less overall while actually remembering more.

## Search

The search bar in the sidebar and on All Sets covers set names, folder names, terms, and definitions. Command+F opens it wherever you are. Results are ranked so exact and shallow matches sit on top, and choosing one navigates straight to the matching set or folder.

## Stats and achievements

Stats is split by mode:

- Flashcard Review: cards reviewed, accuracy, average difficulty, review history.
- Quiz: sessions, perfect scores, average accuracy, score progression.
- Blocks: high scores, lines cleared, blocks placed, score charts, and a heat map of where you tend to place pieces on the grid.
- Memory Ladder: rounds, highest and average level reached, scores.
- Tic-Tac-Toe: games played, win/loss ratio, saved move history.

There's also a unified view with the big cumulative numbers: questions answered, sessions completed, time spent studying. Every session is stored in detail, so click one to open it up and filter by set where it matters.

Achievements unlock themselves while you study, with a system notification and a sound when one lands. They fall into four groups: onboarding (first login, first set, first time in each mode), performance (perfect scores, accuracy thresholds, Blocks scores past 500, Ladder past level 5), volume (questions answered, sessions completed, hours studied), and consistency (streaks, playing three modes in a day). Each has a progress bar, so it's usually obvious what's one good session away from unlocking.

## Settings

Four areas:

**Notifications.** A master switch, then streak reminders (including a custom reminder time), daily study reminders at a time you choose, and a toggle for whether weekends count. macOS asks for notification permission the first time.

**Sounds.** A global sound effects switch plus per-mode toggles for Quiz, Blocks, Tic-Tac-Toe, Memory Ladder, and Flashcard Review.

**Display.** Light, dark, or system theme (the app also reacts live when macOS switches), and the Home Content option mentioned earlier.

**Account.** Profile picture, username, password, log out. Account deletion lives here too, with the "delete" confirmation and all.

## Keyboard shortcuts

| Shortcut | What it does |
| --- | --- |
| Command+N | New set |
| Command+O | Go to All Sets |
| Command+S | Save the current set |
| Command+I | Import cards |
| Command+1 ... Command+5 | Home, All Sets, New Set, Stats, Achievements |
| Command+, | Settings |
| Command+F | Search |
| Space | Flip the card in Flashcard Review |
| Arrow keys | Move between cards in Flashcard Review |

The View menu has a few extra toggles labelled for testing and demos. They exist for development and can be ignored, or hidden from the menu.

## Importing and exporting

Export turns any set into a JSON file you can keep or send. Import reads those files back (both live in the File menu), which is also how you'd move sets from one Mac to another. Importing plain text lists of cards is a separate thing, described under Making flashcards above.

## Where your data lives

Everything is on your Mac:

- The database (accounts, set metadata, cards, progress, sessions, achievements, settings) is a SQLite file in ~/Library/Application Support/.
- Sets are also kept as JSON files under Application Support/appData/<your username>, mirroring your folder tree.
- Media attachments sit in your user folder, referenced by each card.
- The AI model goes into the local MLX cache, once.

Nothing is uploaded anywhere. No analytics, no telemetry. Delete your account and all of it goes with it.

## Common questions

**Does Memorix need the internet?** Only once, to download the AI model for generation. Everything else works offline.

**AI generation is stuck on "downloading".** It's a roughly 4 GB model, so the first download genuinely takes a while. The progress bar is real, and it won't be this slow again.

**I gave a nearly right answer and it was marked wrong.** Typed answers are judged on meaning, and close answers trigger an "almost correct" prompt where you accept or reject them. If the AI model is around it can also have a look, but the accept/reject prompt exists exactly for this situation.

**Why does a card keep coming back?** Because you rated it hard, near miss, or blackout. The scheduler wants to see it again before you lose it, and it'll space out as you prove you know it.

**Where's my data?** On your Mac. See the section above.

**Can I move my sets to a new Mac?** Export them as JSON, import them over there.

## Building from source

Needs macOS 26 or later and Xcode 26. Open Memorix.xcodeproj and hit run. The dependencies (MLX, SQLite.swift, and a few supporting Swift packages) resolve themselves via Swift Package Manager.

Apple Silicon is recommended and effectively required for the AI features, since those run a local model. Everything else works on any supported Mac.

## Project structure

```
Memorix/
├── MemorixApp.swift            App entry point, menus, keyboard shortcuts
├── Achievements/               Achievement definitions, by category
├── Database/                   SQLite schema and database management
├── Game Modes/                 The five game modes plus shared session tracking
│   ├── Flashcard Review/       Logic and UI
│   ├── Quiz/                   Logic and UI
│   ├── Blocks/                 Logic and UI
│   ├── Memory Ladder/          Logic and UI
│   └── TicTacToe/              Logic (including the minimax AI) and UI
├── Search/                     Unified search index and search bar
├── Spaced Repetition Algorithm/  SM-2 scheduler and difficulty labels
├── Utils/                      Shared helpers: session, settings, media, sounds,
│   │                           markup parser, notifications, AI generation
│   └── FlashcardGenerator/     The on-device AI generation pipeline
├── Views/                      Screens: Home, All Sets, New Set, Stats, Settings, and the rest
└── Assets.xcassets/            App icon and asset catalog
```

## Under the hood

Swift and SwiftUI for the app itself, SQLite for storage, and MLX with Qwen 2.5 7B for the on-device AI. The scheduler is SM-2 with an adaptive card selector on top, the tic-tac-toe AI is minimax with alpha-beta pruning, Memory Ladder tunes difficulty with a Rasch model, and typed answers are scored with a mix of edit distance, Jaccard similarity, trigram cosine, and phrase coverage.