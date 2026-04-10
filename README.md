# Jake's Sudoku

A simple Sudoku puzzle game built with Godot 4.6 as a learning project to explore the basics of 2D game development and the Godot engine.

![Sudoku gameplay screenshot](assets/screenshot.png)

## About

This is my first game development project. I built it to get hands-on experience with:

- **Godot Engine** -- scene trees, Control nodes, and UI layout
- **GDScript** -- Godot's built-in scripting language
- **2D game architecture** -- separating game logic from UI
- **Puzzle generation** -- recursive backtracking to create valid Sudoku grids with unique solutions

## Features

- Classic 9x9 Sudoku with proper 3x3 box borders
- Three difficulty levels (Easy, Medium, Hard)
- Keyboard input (arrow keys to navigate, number keys to place, Backspace to clear, Ctrl+Z to undo)
- "Check My Solution" button to validate your answer
- Arcade-style 3-character name entry on completion
- Records system tracking your best times per difficulty
- Game timer
- New Game confirmation dialog to prevent accidental resets

## How to Play

1. Open the project in Godot 4.6 and press F5, or run the exported `.exe`
2. Select a difficulty from the dropdown
3. Click a cell and type a number (1-9) to fill it in
4. Use Backspace to clear a cell, Ctrl+Z to undo
5. When the board is full, click "Check My Solution"
6. Enter your initials and save your time to the records
