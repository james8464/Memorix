# Clean, Correct, Final Plans for Diagrams 7–12

Format: ordered process → visual design → layout/blocks/notes, Apple-like style, varied (not all straight lines). All steps reflect actual code.

🟦 DIAGRAM 11 — Achievement Unlock Pipeline


(How achievements are evaluated and unlocked)

⸻

PROCESS ILLUSTRATED
	1.	Study event occurs (quiz/review/blocks/tictactoe)
	2.	Evaluate achievement rules
	3.	Check if conditions met
	4.	Unlock achievement
	5.	Update user statistics
	6.	Display updated achievements UI

⸻


VISUAL DESIGN

Layout

Vertical pipeline with rule evaluation grouped in grey container. Conditional branch at decision point.

Colour Coding & Blocks

Top Section:
	•	"Study event" → **Green rounded rectangle** (external input)
		- Contains: game mode icons (quiz, review, blocks, tictactoe) as small badges
		- Arrow pointing down (grey)

Middle Section:
	•	**Grey container** (rounded rectangle with subtle shadow) labeled "Achievement Engine"
		- Inside: **Large grey rounded rectangle** labeled "Evaluate rules"
		- Small text: "First session, Perfect score, Session count, Accuracy, Score, Volume, Time, Streak, Variety"
		- Arrow pointing down from container (grey)

	•	"Gather facts" → **Blue rounded rectangle** (processing)
		- Contains: SQL query icon
		- Arrow pointing down (grey)

Path Split Point:
	•	"Conditions met?" → **Blue diamond shape** (decision point)
		- Two small labels on sides: "Yes" (green checkmark, left) and "No" (red X, right)
		- **Two branches:**
			•	"Yes" branch (left, curves down): continues to unlock
			•	"No" branch (right, curves down): skips unlock, merges back
		- Both branches merge below (grey)

Bottom Section:
	•	"Unlock achievement" → **Purple rounded rectangle** (outcome)
		- Contains: trophy or badge icon
		- Arrow pointing down (grey)

	•	"Update statistics" → **Blue rounded rectangle** (processing)
		- Contains: chart/graph icon
		- Arrow pointing down (grey)

	•	"Display updated UI" → **Purple rounded rectangle** (outcome)
		- Contains: screen with achievement badge icon

Grouping

	•	"Achievement Engine" grey container groups the rule evaluation logic
	•	Main pipeline ungrouped for clarity
	•	Decision diamond clearly shows branching

Icons


	•	Study event: game mode badges (quiz, review, blocks, tictactoe)
	•	Gather facts: SQL query or database icon
	•	Unlock: trophy or achievement badge icon
	•	Update stats: chart or graph icon
	•	Display UI: screen with badge icon

Notes
	•	Grey container emphasizes the rule engine as core system
	•	Branching is minimal (Yes/No) but clearly shown
	•	"No" path still updates stats (just no unlock)

⸻

🟦 DIAGRAM 12 — Database Write/Read Pipeline (SQLite)


(How actions persist and return data)

⸻

PROCESS ILLUSTRATED
	1.	User performs action (create/edit/etc.)
	2.	Format data for DB
	3.	Write to SQLite
	4.	Read updated data
	5.	Return results to UI

⸻


VISUAL DESIGN


Layout


Horizontal pipeline with SQLite database in centre container. Flow left to right, then loops back.

Colour Coding & Blocks

Left Section:
	•	"User action" → **Green rounded rectangle** (external input)
		- Contains: hand tap or edit icon
		- **Grey arrow** pointing right

	•	"Format data" → **Blue rounded rectangle** (processing)
		- Contains: document with gear icon
		- **Grey arrow** pointing right

Centre Section (Container):
	•	**Grey container** (rounded rectangle with subtle shadow) labeled "SQLite Database"
		- Inside: **Grey rounded rectangle** with database cylinder icon
		- **Two arrows:**
			•	"Write" arrow (grey) pointing into container from left
			•	"Read" arrow (grey) pointing out of container to right
		- Small text: "Persistent storage"

Right Section:
	•	"Read updated data" → **Blue rounded rectangle** (processing)
		- Contains: document with checkmark icon
		- **Grey arrow** pointing right

	•	"Return to UI" → **Purple rounded rectangle** (outcome)
		- Contains: screen or document card icon

Grouping

	•	SQLite database grouped in grey container (emphasizes persistence layer)
	•	Write/Read arrows clearly show bidirectional access
	•	Main pipeline ungrouped for clarity

Icons

	•	User action: hand tap or edit icon
	•	Format data: document with gear icon
	•	SQLite: database cylinder icon
	•	Read data: document with checkmark icon
	•	Return to UI: screen or result card icon


Notes
	•	Container around SQLite emphasizes it as the persistence engine
	•	Horizontal layout matches typical I/O pipeline style
	•	Write/Read clearly separated but shown as part of same system

⸻
