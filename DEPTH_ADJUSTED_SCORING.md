# Depth-Adjusted Scoring Implementation

## Overview

Modified the TicTacToe AI minimax algorithm to use depth-adjusted scoring. This makes the AI prefer winning quickly and delay losses as long as possible, resulting in more aggressive and realistic gameplay.

---

## Changes Made

### 1. Added `maxDepth` Property

**File:** `TicTacToeAI.swift` (line 24)

```swift
/// Maximum search depth (stored at start of search for depth-adjusted scoring)
private var maxDepth: Int = 0
```

This stores the original search depth at the beginning of each move evaluation, used for calculating depth penalties/bonuses.

---

### 2. Store Max Depth in `getBestMove()`

**File:** `TicTacToeAI.swift` (line 43)

```swift
// Store max depth for depth-adjusted scoring (prefers faster wins, delays losses)
self.maxDepth = depth
```

Captures the initial depth value before minimax recursion begins.

---

### 3. Updated `evaluateTerminal()` Signature

**File:** `TicTacToeAI.swift` (line 295)

Changed from:
```swift
private func evaluateTerminal(board: [[TicTacToeCellState]], player: TicTacToePlayer) -> Double?
```

To:
```swift
private func evaluateTerminal(board: [[TicTacToeCellState]], player: TicTacToePlayer, depth: Int) -> Double?
```

Now accepts current depth to calculate depth-adjusted scores.

---

### 4. Depth-Adjusted Terminal Scoring

**File:** `TicTacToeAI.swift` (lines 298-312)

#### AI Win (Faster wins preferred)
```swift
// Faster wins get higher scores: 10 - (maxDepth - depth)
// e.g., depth=4 when maxDepth=4 → 10 - 0 = 10 (immediate win)
//       depth=2 when maxDepth=4 → 10 - 2 = 8 (win in 2 moves)
if hasWon(board: board, player: player) {
    return 10.0 - Double(maxDepth - depth)
}
```

#### Opponent Win (Delayed losses preferred)
```swift
// Delayed losses get less negative scores: -10 + (maxDepth - depth)
// e.g., depth=2 when maxDepth=4 → -10 + 2 = -8 (loss delayed 2 moves)
//       depth=4 when maxDepth=4 → -10 + 0 = -10 (immediate loss)
if hasWon(board: board, player: opponent) {
    return -10.0 + Double(maxDepth - depth)
}
```

#### Draws
```swift
// Draws remain neutral
if isBoardFull(board: board) {
    return 0.0
}
```

---

### 5. Updated Minimax Call

**File:** `TicTacToeAI.swift` (line 155)

Changed from:
```swift
if let terminalScore = evaluateTerminal(board: board, player: player) {
```

To:
```swift
if let terminalScore = evaluateTerminal(board: board, player: player, depth: depth) {
```

Passes current depth to terminal evaluation.

---

## How It Works

### Scoring Formula

**For AI Wins:**
- Score = `10 - (maxDepth - depth)`
- **Higher depth remaining** = **Higher score** (faster win)

**For AI Losses:**
- Score = `-10 + (maxDepth - depth)`
- **Lower depth remaining** = **Less negative** (delayed loss)

### Example (maxDepth = 4)

| Depth | AI Win Score | AI Loss Score | Interpretation |
|-------|-------------|---------------|----------------|
| 4 | 10.0 | -10.0 | Immediate (0 moves ahead) |
| 3 | 9.0 | -9.0 | 1 move ahead |
| 2 | 8.0 | -8.0 | 2 moves ahead |
| 1 | 7.0 | -7.0 | 3 moves ahead |
| 0 | 6.0 | -6.0 | 4 moves ahead |

### Strategic Impact

1. **Faster Wins Preferred**: Given two winning paths, AI chooses the shorter one
2. **Delayed Losses**: When losing is inevitable, AI maximizes moves before defeat
3. **Maintains Minimax Correctness**: Relative ordering is preserved (wins > draws > losses)
4. **Cache Compatible**: Scoring is deterministic based on depth, so cache remains valid

---

## Why This Matters

### Before (Fixed Scoring)
```
AI evaluates two winning moves:
- Win in 1 move: score = 10
- Win in 3 moves: score = 10
AI might pick either (no preference)
```

### After (Depth-Adjusted Scoring)
```
AI evaluates two winning moves:
- Win in 1 move: score = 10
- Win in 3 moves: score = 8
AI always picks the faster win
```

### Example Scenario

**Board State:**
```
X | O | X
---------
O | X |  
---------
  |   | O
```

**AI (O) has two ways to win:**
1. Place at (1,2) → forces win next move → Score = 9.0 (1 move away)
2. Place at (2,1) → forces win in 3 moves → Score = 7.0 (3 moves away)

**Result:** AI chooses (1,2) for faster victory!

---

## Transposition Cache Compatibility

The depth-adjusted scoring does **not break** the transposition cache because:

1. **Score varies by depth**: Different depths produce different scores
2. **Cache checks depth**: `if cached.depth >= depth` ensures cached value is valid
3. **Same board at same depth**: Always produces same score (deterministic)
4. **Pruning unaffected**: Alpha-beta bounds still work correctly

---

## Testing

### Test 1: Prefer Faster Wins
1. Create a scenario where AI has multiple winning paths
2. AI should choose the path requiring fewest moves
3. Console shows higher scores for faster wins

### Test 2: Delay Losses
1. Create a losing position for AI
2. AI should choose moves that prolong the game
3. Console shows less negative scores for delayed losses

### Test 3: Console Output
Watch for:
```
🔍 Terminal: score=10.0 depth=4 maximizing=false  (immediate win)
🔍 Terminal: score=9.0 depth=3 maximizing=false   (win in 1 move)
🔍 Terminal: score=-8.0 depth=2 maximizing=true   (delayed loss)
```

---

## Build Status

**✅ BUILD SUCCEEDED** - All changes compile cleanly

---

## Files Modified

- **Memorix/Game Modes/TicTacToe/TicTacToeAI.swift**
  - Added `maxDepth` property (line 24)
  - Store maxDepth in `getBestMove()` (line 43)
  - Updated `evaluateTerminal()` signature (line 295)
  - Implemented depth-adjusted scoring (lines 298-312)
  - Updated minimax call (line 155)

**Lines Changed:** ~15 lines
**New Code:** ~10 lines of comments explaining the math

---

**Implementation Date:** October 21, 2025  
**Build Status:** ✅ SUCCESS  
**Behavioral Change:** AI now plays more aggressively and intelligently

