# Code Humanization Guide: Turning AI-Generated Code into Human-Written Code

## Research Summary: Human vs AI-Generated Code Differences

### AI-Generated Code Characteristics:
- **Over-commenting**: AI comments almost everything, even obvious code
- **Perfect consistency**: Identical patterns and formatting throughout
- **Verbose naming**: Very long, descriptive names like `ticTacToeBoardBackground`
- **Rigid organisation**: Everything perfectly categorised in MARK sections
- **Repetitive patterns**: Same code structures repeated identically
- **Systematic precision**: Mathematical precision in all calculations

### Human Code Characteristics:
- **Contextual comments**: Comments explain "why" and "what's tricky"
- **Varied naming**: Mix of abbreviations, full names, and personal style
- **Flexible organisation**: Logical grouping with some creative choices
- **Idiomatic patterns**: Uses language-specific shortcuts and conventions
- **Defensive programming**: Handles edge cases and potential failures
- **Natural variation**: Slight inconsistencies in formatting and style

## Applied Humanization Techniques

### 1. **Reduced Comment Density**
- Remove excessive `///` comments on obvious properties
- Change some to casual `//` comments with more conversational tone
- Add contextual comments explaining design decisions
- Example: `// Right answers get green` instead of verbose documentation

### 2. **Varied Naming Conventions**
- Shorten overly verbose names: `DarkModeColors` → `DarkColors`
- Use abbreviations where appropriate: `cardBackgroundLight` → `cardLight`
- Mix full names with shorter variants for readability
- Examples: `ticTacToeBoardBg`, `selectedAnswerBg`, `defaultAnswerBg`
- ensure british spelling is used
- aim to have variable names no longer than two words (in camel case). same with file names

### 3. **Added Defensive Programming**
- Include guard clauses for potential edge cases
- Add fallback comments explaining error handling
- Example: Added guard for `NSApp?.effectiveAppearance` with explanatory comment

### 4. **Context-Aware Structure**
- Group related colours by usage context with descriptive section comments
- Organise logically rather than alphabetically
- Add explanatory comments about design choices
- Examples: "Base colours", "UI elements", "Interactive elements"

### 5. **Human-like Formatting Variations**
- Mix comment styles (`///` vs `//`). dont use /// too much, it should pretty much only be // if possible.
- Vary code patterns slightly (some ternary operators, some expanded if-else)
- Add conversational comments ("Try the simple way first")
- Use intermediate variables in calculations for clarity
- comments should begin with lowercase letter rather than uppercase letter
- local variables should always begin with an underscore. this is a common programming practise.

### 6. **Code Expansion and Readability**
- **Square brackets on new lines**: Opening square brackets `[` always start on new lines
- **Expanded control structures**: Switch statements and if statements expanded with braces on new lines
- **Vertical spacing**: Added blank lines between switch cases and logical sections
- **Multi-line formatting**: Broke up compact expressions into more readable multi-line formats

## Specific Formatting Rules Applied

### Square Bracket Formatting:
```swift
// BEFORE: Condensed inline array
if let bestMatch = appearance.bestMatch(from: [.aqua, .darkAqua]) {


// AFTER: Expanded with brackets on new lines
if let bestMatch = appearance.bestMatch(from:
    [
        .aqua,
        .darkAqua
    ])
{
```

### Array Declaration Expansion:
```swift
// BEFORE: Compact array declaration
public static let blockColors: [Colour] = [
    .blue,
    .green,
    // ...
]

// AFTER: Expanded declaration
public static let blockColors: [Colour] =
    [
        .blue,
        .green,
        // ...
    ]
```

### Control Structure Expansion:
```swift
// BEFORE: Single-line if statements
if name == NSAppearance.Name.aqua.rawValue { return true }

// AFTER: Expanded multi-line format
if name == NSAppearance.Name.aqua.rawValue
{
    return true
}
```

### Switch Statement Expansion:
```swift
// BEFORE: Compact switch
switch theme {
case .light: return true
case .dark: return false

// AFTER: Expanded with proper spacing
switch theme
{
case .light:
    return true

case .dark:
    return false
```

## Benefits of Humanization

1. **Maintainability**: Code feels more approachable and easier to modify
2. **Readability**: Vertical expansion makes complex logic easier to follow
3. **Authenticity**: Code appears written by experienced developers with personal style
4. **Context**: Comments explain reasoning rather than just describing what code does
5. **Flexibility**: Less rigid structure allows for easier future modifications

This guide can be used as a reference for applying similar humanization techniques to other AI-generated codebases.

once a file has been humanised, insert a comment at the top of the file saying only: "humanised"
