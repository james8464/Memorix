# Working on Memorix

Start with the part of the app you want to change. The [project map](README.md#project-structure) lists the folders.

## Reviewing cards

The review screen records a rating. [SM2Scheduler.swift](Memorix/Spaced%20Repetition%20Algorithm/SM2Scheduler.swift) calculates when the card is due again. Keep that calculation in one place so each screen shows the same due date.

After changing the scheduler, review two cards with different ratings. Leave the session, reopen the set and check the saved ratings and due dates. Also check a new card with no review history.

## Pasting a list

Run `ImportCardsParserTests` in the MemorixTests target. The parser only needs Foundation. The preview and the import button both read the same parsed rows.

For a quick manual check, paste the [four example rows](README.md#pasting-a-list) into an empty set. Add a definition to row 3 and tick **Skip exact repeats**. Import the three cards. Paste the same text again and check that all three match the set, with the import button disabled while repeats are excluded. Cancel and check that the original three cards are unchanged.

## Storage

SQLite applies `PRAGMA foreign_keys` to one connection at a time. Enable it whenever you open a new connection, even if another screen already opened the same database.

Use bound values for SQL parameters. Keep each query close to the code that reads its columns. Test changes with a temporary local account and a small set you can export and import again. Keep personal databases and generated study material out of commits.

## Swift changes

Follow the surrounding file’s naming and indentation. Explain a surprising constraint in a comment, such as why a write must happen before the user leaves a session. Keep changes to formatting separate from changes to behaviour.
