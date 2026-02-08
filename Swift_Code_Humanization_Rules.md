UNIFIED SWIFT CODE FORMATTING & HUMANISATION RULES
=================================================


Purpose
-------
These rules define how Swift code should be formatted and commented so that it
resembles natural, student-written code suitable for an A-level NEA project.
The goal is to preserve exact functionality while removing AI- or tutorial-like
patterns and ensuring clarity, readability, and beginner-friendly structure.

General Principles
------------------
- Exact same functionality must be preserved at all times
- Code should reflect student-level complexity and readability
- No new frameworks, abstractions, or files may be introduced
- Formatting and structure should look deliberate and consistent
- Debug-only, unreachable, or tutorial-style code should be removed

Comments
--------
- Comments are short and simple, explaining intent rather than implementation
- Comments start with a lowercase letter
- Comments do not end with punctuation
- Comments are written in the third person (no “i”, “we”, “us”, or “our”)
- Comments are placed above the line or block they describe
- Avoid consecutive comment lines — never place two comment lines next to each other
- Comments are used frequently but lightly, only where clarity is needed
- Avoid numbered comments or step-based explanations
- Remove tutorial-style comments, framework references, or replacement notes
- Remove long explanatory comment blocks, especially file headers
- Comments should explain what is happening, not how it is implemented
- No AI-identifying comments or labels should remain

Braces and Code Structure
------------------------
- Uses Allman brace style (opening brace on a new line)
- else must always start on a new line
- Avoid compressed one-line conditionals
- Indentation should be consistent and evenly spaced
- Structure should appear deliberate and easy to follow

Line Breaks and Spacing
----------------------
- New lines are used only when they improve readability
- Function calls should be kept on one line where reasonable
- Avoid artificial line breaks for every parameter or argument
- Line breaks may be used for:
  - Long SQL queries
  - Long conditionals
  - Logical separation of steps
- Group related logic naturally rather than mechanically

Variables and Naming
-------------------
- Local variable names should begin with an underscore (_)
- Variable names must be descriptive and readable
- Avoid generic names such as result1, temp, data2
- Explicit type annotations should be used in non-UI / logic code where helpful
- UI code (SwiftUI views or view models) may rely on type inference for brevity
- Avoid overly clever or condensed expressions

SQL Formatting
--------------
- SQL queries should be written as multi-line strings
- Main SQL clauses must be placed on separate lines:
  SELECT, FROM, WHERE, ORDER BY, LIMIT
- Column lists should remain on one line unless excessively long
- SQL formatting should prioritise readability over compactness
- Avoid unnecessary verbosity such as one column per line

Functions and Parameters
------------------------
- Function parameters should remain on one line when reasonable
- Split parameters only when the line becomes too long or unreadable
- Group parameters logically rather than forcing symmetry
- Avoid excessive vertical spacing in function calls

Beginner-Friendly Logic
----------------------
- Prefer simple, explicit control flow
- Avoid functional shortcuts (map, filter, reduce) where loops are clearer
- Use explicit loops and clear intermediate steps
- Avoid complex one-liners that reduce readability

Loop Control and Break Usage
----------------------------
- Avoid unnecessary break statements
- Prefer loop conditions or boolean flags to control flow
- Behaviour must remain identical even when restructuring loops

Warnings, Linting, and Cleanup
------------------------------
- Fix “result of try? is unused” warnings explicitly
- Remove variables that are defined but never used
- Remove dead or unreachable debug code
- No new warnings or linter errors should be introduced

Types and Ambiguity Resolution
------------------------------
- Resolve SwiftUI ambiguity by qualifying types explicitly where needed
- Use Swift.Result explicitly when Result conflicts exist
- Cast SQLite row values carefully and explicitly
- Avoid complex generics or helpers that obscure clarity

File Scope and Application Rules
--------------------------------
- Apply changes only to the current file being modified
- Do not introduce large abstractions or refactors
- If another file must change for compilation, note it explicitly
- Maintain consistent formatting throughout the file

Quality Checklist
-----------------
- No adjacent comment lines
- No first-person language in comments
- Allman braces used consistently
- SQL queries correctly formatted
- No unnecessary break statements
- Beginner-friendly structures preferred
- No linter warnings present
- Type ambiguities resolved
- Exact functionality preserved
- everything should be written/named with british english spellings
