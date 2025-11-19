## Optimizations

### Transposition Table

The transposition table caches previously evaluated board positions to avoid redundant calculations. Each board state is converted to a hash string by representing empty cells as underscores, X pieces as "X", and O pieces as "O". This hash is used as a key to store the evaluation score and depth at which it was calculated.

For example, consider this board position:

```
    X | O |  
   ---+---+---
    O | X |  
   ---+---+---
      |   | X
```

This board is converted to the hash string `"XO_OX__X"` by reading the board row by row from top to bottom, left to right. The hash uniquely identifies this board state regardless of how it was reached, allowing the algorithm to recognize when it has already evaluated this position.

Before evaluating a position, the algorithm checks the transposition table. If a cached result exists for the same board state at an equal or greater depth, it returns the cached score immediately, avoiding the need to re-evaluate the position. This is particularly effective in TicTacToe where the same board positions can be reached through different move sequences. The cache is cleared at the start of each new game to prevent stale data from affecting new games.

**Code reference:** `TicTacToeAI.swift` - `transpositionCache` property (line 16), `hashBoard(board:)` function (lines 486-501), cache lookup (lines 164-168), and `clearCache()` function (lines 143-146)

### Depth-Adjusted Scoring

The evaluation function adjusts scores based on how quickly a win or loss occurs. This encourages the AI to win faster and delay losses. When the AI wins, the score is calculated as `10 - (maxDepth - currentDepth)`. An immediate win (when currentDepth equals maxDepth) receives a score of 10, while a win that takes longer receives a proportionally lower score. For example, if the maximum depth is 4 and the AI wins at depth 2, the score would be 10 - (4 - 2) = 8.

Similarly, when the opponent wins, the score is calculated as `-10 + (maxDepth - currentDepth)`. An immediate loss receives a score of -10, while a delayed loss receives a less negative score. This means the AI prefers positions where losses are delayed, giving it more opportunities to potentially turn the game around. Draws always receive a score of 0.

**Code reference:** `TicTacToeAI.swift` - `evaluateTerminal(board:player:depth:)` function (lines 312-338)

### Static Evaluation Heuristic

For positions that are not game over but have reached the depth limit, the AI uses a heuristic evaluation function that analyzes potential threats. The function evaluates all rows, columns, and diagonals, counting potential winning lines. For each line where the AI has 2 pieces and 1 empty cell (creating a threat), the function adds 1 point. For each line where the opponent has 2 pieces and 1 empty cell (requiring a block), it subtracts 1 point. This simple heuristic provides a reasonable estimate of position strength when the search cannot reach game over positions.

**Code reference:** `TicTacToeAI.swift` - `staticEvaluation(board:player:)` function (lines 344-370) and `evaluateLine(_:player:opponent:)` function (lines 374-403)

---

## Complete Move Selection Flow

The complete flow for selecting an AI move begins by resetting all statistics counters and storing the maximum depth for depth-adjusted scoring. The algorithm then gets all empty positions on the board.

The first priority is checking for immediate wins. The AI iterates through each empty position, simulates placing its piece there, and checks if this results in a win. If a winning move is found, it is returned immediately.

If no immediate win exists, the second priority is blocking the opponent. The AI iterates through empty positions, simulates the opponent placing their piece there, and checks if this would result in the opponent winning. If such a position is found, it is returned as a blocking move.

For all other positions, the third priority uses strategic minimax evaluation. Each empty position is evaluated by creating a test board with the AI's piece placed there, then calling the minimax function with the appropriate depth and bounds. All moves are collected with their scores, then sorted by score in descending order.

Moves with very low scores (below -5.0) are filtered out as losing positions, unless no viable moves exist, in which case the best of the bad options is used. Finally, the move is selected using temperature-based softmax sampling, which introduces controlled randomness based on the player's skill level.

**Code reference:** `TicTacToeAI.swift` - `getBestMove(board:depth:tau:player:)` function (lines 29-141)
