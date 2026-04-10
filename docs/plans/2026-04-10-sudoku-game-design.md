# Sudoku Game Design

Full rewrite of the first-game-attempt Godot project into a polished Sudoku game with dark theme.

## Architecture

### File Structure

```
first-game-attempt/
├── project.godot
├── scenes/
│   └── game.tscn          # Main (and only) scene
├── scripts/
│   ├── game.gd            # Main game logic, UI wiring, input handling
│   ├── sudoku_generator.gd # Pure puzzle generation & validation (no UI)
│   └── settings.gd        # Autoload — difficulty, hints toggle
```

### Key Decisions

- Single scene — no scene transitions needed for Sudoku
- Separation of concerns — `sudoku_generator.gd` is a pure logic class with no UI references; `game.gd` handles all UI and delegates puzzle logic to the generator
- Settings autoload for global access to difficulty and preferences
- No custom theme resource — `theme_override` properties directly on nodes

### Scene Tree

```
Game (Control, anchored full-rect)
├── VBoxContainer (centers everything)
│   ├── TopBar (HBoxContainer)
│   │   ├── DifficultyButton (OptionButton: Easy/Medium/Hard)
│   │   ├── Spacer (Control, h_expand)
│   │   ├── TimerLabel (Label: "00:00")
│   │   ├── Spacer
│   │   └── ErrorLabel (Label: "Mistakes: 0/3")
│   ├── GridPanel (Panel — dark bordered container)
│   │   └── GridContainer (9 columns of 81 Buttons)
│   ├── NumberPad (HBoxContainer)
│   │   └── Buttons 1-9
│   └── BottomBar (HBoxContainer)
│       ├── NewGameButton
│       └── UndoButton
```

## Game Logic & Data Flow

### Puzzle Generation

- Generate a complete valid 9x9 solution grid using recursive backtracking with randomized number ordering
- Create the puzzle by removing cells from the solution, validating that each removal still yields a unique solution
- Difficulty controls removals: Easy (~30), Medium (~40), Hard (~50)

### Game State

- `solution_grid: Array[Array]` — the answer key (9x9 ints)
- `puzzle_grid: Array[Array]` — the starting puzzle (0 = empty cell)
- `player_grid: Array[Array]` — tracks player entries (separate from puzzle to know which cells are editable)
- `move_history: Array[Dictionary]` — stack of `{row, col, old_value, new_value}` for undo
- `mistakes: int` — current mistake count (max 3, then game over)
- `elapsed_seconds: float` — for the timer
- `game_active: bool` — false when game is won or 3 mistakes reached

### Input Flow

1. Player clicks a cell button OR presses arrow keys to navigate → updates `selected_cell`
2. Player clicks a number pad button OR presses 1-9 on keyboard → triggers `place_number()`
3. `place_number()` checks if cell is editable (not a given clue), pushes to `move_history`, updates `player_grid`, checks against `solution_grid`
4. If wrong: increment `mistakes`, flash cell red. At 3 mistakes: game over overlay
5. If right: color cell green, check if puzzle is fully solved
6. Win: stop timer, show congratulations

### Undo

- Pops from `move_history`, restores the cell's previous value, resets any color styling on that cell

## Visual Design

### Color Palette

| Element | Color |
|---------|-------|
| Window background | `#3B3A3C` |
| Grid panel background | `#2A292B` |
| Cell button normal | `#4A494B` |
| Cell button hover | `#5A595B` |
| Cell selected | `#6A6A8A` |
| Given clue text | `#FFFFFF` (bold) |
| Player-entered text | `#B0C4FF` |
| Correct flash | `#2E7D4A` |
| Wrong flash | `#8B2E2E` |
| 3x3 box borders | `#888888` |
| Cell borders | `#555555` |
| UI text/labels | `#CCCCCC` |
| Accent | `#7A7ABA` |

### Grid Appearance

- 81 square buttons in a 9-column GridContainer
- Thicker visual separation for 3x3 boxes via margin/padding on every 3rd row and column
- Selected cell gets accent background
- Given clues: non-interactive, white bold text
- Player entries: light blue text

### Number Pad

- 9 equally-sized buttons in a horizontal row below the grid
- Same styling as grid cells but slightly larger
- Currently selected number gets accent highlight

### Layout

- Top/bottom bars: flat, minimal labels and buttons
- Font sizes: 28px grid cells, 18px controls, 16px labels
- Window size: 800x900

## Features

### Timer

- Counts up from `00:00` on new game, format `MM:SS`
- Pauses on game over or win
- Resets on New Game

### Difficulty Selector

- OptionButton: Easy (30 removals), Medium (40 removals), Hard (50 removals)
- Changing difficulty starts a new game immediately
- Stored in Settings autoload

### Error Counter

- Displays `Mistakes: 0/3`
- At 3 mistakes: game stops, "Game Over" overlay with "Try Again" button
- Resets on New Game

### Undo

- Bottom bar button + Ctrl+Z
- Restores previous cell value, clears correct/incorrect coloring
- No-op if history is empty or game is over

### Win Detection

- After every correct placement, check all 81 cells against solution
- On win: stop timer, "Congratulations!" overlay with final time and "New Game" button

### Keyboard Input

- Arrow keys: navigate selected cell
- 1-9: place a number
- Backspace/Delete: clear a player-entered cell
- Ctrl+Z: undo

### New Game Button

- Regenerates puzzle, resets timer, mistakes, move history, and player grid
