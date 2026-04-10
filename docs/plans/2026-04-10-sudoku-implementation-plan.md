# Sudoku Game Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Full rewrite of the Godot 4.6 project into a polished dark-themed Sudoku game with timer, difficulty selector, undo, error counter, and keyboard input.

**Architecture:** Three scripts — `settings.gd` (autoload for global config), `sudoku_generator.gd` (pure puzzle logic, no UI), `game.gd` (all UI, input handling, game state). One scene `game.tscn` with a Control-based layout. All styling via `theme_override` properties, no custom theme resources.

**Tech Stack:** Godot 4.6, GDScript, Forward Plus renderer

**Existing files to delete:** The current `scripts/game.gd`, `scripts/settings.gd`, `scenes/game.tscn`, and all `.uid` files will be replaced entirely.

---

### Task 1: Clean Up Old Files and Update project.godot

**Files:**
- Delete: `scripts/game.gd.uid`, `scripts/settings.gd.uid`
- Modify: `project.godot`

**Step 1: Delete stale UID files**

```bash
rm -f scripts/game.gd.uid scripts/settings.gd.uid
```

**Step 2: Update project.godot**

Replace the entire contents of `project.godot` with:

```ini
; Engine configuration file.
; It's best edited using the editor UI and not directly,
; since the parameters that go here are not all obvious.
;
; Format:
;   [section] ; section goes between []
;   param=value ; assign values to parameters

config_version=5

[application]

config/name="Sudoku"
run/main_scene="res://scenes/game.tscn"
config/features=PackedStringArray("4.6", "Forward Plus")
config/icon="res://icon.svg"

[autoload]

Settings="*res://scripts/settings.gd"

[display]

window/size/viewport_width=800
window/size/viewport_height=900
window/stretch/mode="canvas_items"

[rendering]

environment/defaults/default_clear_color=Color(0.231, 0.229, 0.235, 1)
```

Key changes: window size 800x900, scene path uses `res://` not `uid://`, autoload uses `res://` path, removed physics config (not needed for Sudoku), removed d3d12 override (let Godot pick).

**Step 3: Commit**

```bash
git add -A
git commit -m "chore: clean up old files and update project config for Sudoku rewrite"
```

---

### Task 2: Write settings.gd (Autoload)

**Files:**
- Rewrite: `scripts/settings.gd`

**Step 1: Write settings.gd**

```gdscript
extends Node

enum Difficulty { EASY, MEDIUM, HARD }

var difficulty: Difficulty = Difficulty.EASY

func get_removals() -> int:
	match difficulty:
		Difficulty.EASY:
			return 30
		Difficulty.MEDIUM:
			return 40
		Difficulty.HARD:
			return 50
	return 30
```

**Step 2: Commit**

```bash
git add scripts/settings.gd
git commit -m "feat: rewrite settings autoload with difficulty enum"
```

---

### Task 3: Write sudoku_generator.gd (Puzzle Logic)

**Files:**
- Create: `scripts/sudoku_generator.gd`

This is a pure logic class with no UI references. It generates a valid Sudoku solution, then creates a puzzle by removing cells while ensuring unique solvability.

**Step 1: Write sudoku_generator.gd**

```gdscript
class_name SudokuGenerator
extends RefCounted

const GRID_SIZE = 9

var solution_grid: Array = []
var puzzle_grid: Array = []
var _solution_count: int = 0

func generate(removals: int) -> void:
	_create_empty_grid()
	_fill_grid(solution_grid)
	_create_puzzle(removals)

func _create_empty_grid() -> void:
	solution_grid = []
	for i in range(GRID_SIZE):
		var row: Array = []
		for j in range(GRID_SIZE):
			row.append(0)
		solution_grid.append(row)

func _fill_grid(grid: Array) -> bool:
	for i in range(GRID_SIZE):
		for j in range(GRID_SIZE):
			if grid[i][j] == 0:
				var numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9]
				numbers.shuffle()
				for num in numbers:
					if _is_valid(grid, i, j, num):
						grid[i][j] = num
						if _fill_grid(grid):
							return true
						grid[i][j] = 0
				return false
	return true

func _is_valid(grid: Array, row: int, col: int, num: int) -> bool:
	# Check row
	if num in grid[row]:
		return false
	# Check column
	for i in range(GRID_SIZE):
		if grid[i][col] == num:
			return false
	# Check 3x3 subgrid
	var start_row = (row / 3) * 3
	var start_col = (col / 3) * 3
	for r in range(start_row, start_row + 3):
		for c in range(start_col, start_col + 3):
			if grid[r][c] == num:
				return false
	return true

func _create_puzzle(removals: int) -> void:
	puzzle_grid = []
	for row in solution_grid:
		puzzle_grid.append(row.duplicate())
	
	var removed = 0
	while removed < removals:
		var row = randi_range(0, 8)
		var col = randi_range(0, 8)
		if puzzle_grid[row][col] != 0:
			var temp = puzzle_grid[row][col]
			puzzle_grid[row][col] = 0
			if _has_unique_solution(puzzle_grid):
				removed += 1
			else:
				puzzle_grid[row][col] = temp

func _has_unique_solution(grid: Array) -> bool:
	_solution_count = 0
	_try_solve(grid)
	return _solution_count == 1

func _try_solve(grid: Array) -> void:
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if grid[row][col] == 0:
				for num in range(1, 10):
					if _is_valid(grid, row, col, num):
						grid[row][col] = num
						_try_solve(grid)
						grid[row][col] = 0
					if _solution_count > 1:
						return
				return
	_solution_count += 1
```

**Step 2: Verify syntax**

Open the project in Godot editor. The script should load without parse errors in the Output panel.

**Step 3: Commit**

```bash
git add scripts/sudoku_generator.gd
git commit -m "feat: add SudokuGenerator class with puzzle generation and validation"
```

---

### Task 4: Build the Scene Tree (game.tscn)

**Files:**
- Rewrite: `scenes/game.tscn`

Build the full scene tree programmatically in the `.tscn` file. This is a Control-based UI layout.

**Step 1: Write game.tscn**

```
[gd_scene format=3]

[node name="Game" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2

[node name="MarginContainer" type="MarginContainer" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
theme_override_constants/margin_left = 20
theme_override_constants/margin_top = 20
theme_override_constants/margin_right = 20
theme_override_constants/margin_bottom = 20

[node name="VBox" type="VBoxContainer" parent="MarginContainer"]
layout_mode = 2
theme_override_constants/separation = 16

[node name="TopBar" type="HBoxContainer" parent="MarginContainer/VBox"]
layout_mode = 2
theme_override_constants/separation = 12

[node name="DifficultyButton" type="OptionButton" parent="MarginContainer/VBox/TopBar"]
layout_mode = 2
theme_override_font_sizes/font_size = 18
item_count = 3
popup/item_0/text = "Easy"
popup/item_1/text = "Medium"
popup/item_1/id = 1
popup/item_2/text = "Hard"
popup/item_2/id = 2

[node name="Spacer1" type="Control" parent="MarginContainer/VBox/TopBar"]
layout_mode = 2
size_flags_horizontal = 3

[node name="TimerLabel" type="Label" parent="MarginContainer/VBox/TopBar"]
layout_mode = 2
theme_override_font_sizes/font_size = 22
theme_override_colors/font_color = Color(0.8, 0.8, 0.8, 1)
text = "00:00"
horizontal_alignment = 1

[node name="Spacer2" type="Control" parent="MarginContainer/VBox/TopBar"]
layout_mode = 2
size_flags_horizontal = 3

[node name="ErrorLabel" type="Label" parent="MarginContainer/VBox/TopBar"]
layout_mode = 2
theme_override_font_sizes/font_size = 18
theme_override_colors/font_color = Color(0.8, 0.8, 0.8, 1)
text = "Mistakes: 0/3"

[node name="GridPanel" type="Panel" parent="MarginContainer/VBox"]
layout_mode = 2
size_flags_vertical = 3
custom_minimum_size = Vector2(0, 600)

[node name="GridContainer" type="GridContainer" parent="MarginContainer/VBox/GridPanel"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
theme_override_constants/h_separation = 2
theme_override_constants/v_separation = 2
columns = 9

[node name="NumberPad" type="HBoxContainer" parent="MarginContainer/VBox"]
layout_mode = 2
theme_override_constants/separation = 6

[node name="BottomBar" type="HBoxContainer" parent="MarginContainer/VBox"]
layout_mode = 2
theme_override_constants/separation = 12
alignment = 1

[node name="UndoButton" type="Button" parent="MarginContainer/VBox/BottomBar"]
layout_mode = 2
theme_override_font_sizes/font_size = 18
text = "Undo"

[node name="NewGameButton" type="Button" parent="MarginContainer/VBox/BottomBar"]
layout_mode = 2
theme_override_font_sizes/font_size = 18
text = "New Game"

[node name="GameOverOverlay" type="ColorRect" parent="."]
visible = false
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
color = Color(0, 0, 0, 0.7)

[node name="VBox" type="VBoxContainer" parent="GameOverOverlay"]
layout_mode = 1
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -150.0
offset_top = -60.0
offset_right = 150.0
offset_bottom = 60.0
grow_horizontal = 2
grow_vertical = 2
theme_override_constants/separation = 20
alignment = 1

[node name="MessageLabel" type="Label" parent="GameOverOverlay/VBox"]
layout_mode = 2
theme_override_font_sizes/font_size = 32
theme_override_colors/font_color = Color(1, 1, 1, 1)
text = "Game Over"
horizontal_alignment = 1

[node name="TryAgainButton" type="Button" parent="GameOverOverlay/VBox"]
layout_mode = 2
theme_override_font_sizes/font_size = 20
text = "Try Again"
```

**Step 2: Verify in Godot editor**

Open the project in Godot. The scene tree should show all nodes without errors. The layout should fill the window.

**Step 3: Commit**

```bash
git add scenes/game.tscn
git commit -m "feat: build complete scene tree for Sudoku UI"
```

---

### Task 5: Write game.gd — Initialization and Grid Rendering

**Files:**
- Rewrite: `scripts/game.gd`

This is the largest task. We build game.gd in stages. This step covers: node references, game state variables, grid cell creation with styling, and the `new_game()` flow.

**Step 1: Write game.gd with initialization and grid rendering**

```gdscript
extends Control

# -- Node References --
@onready var grid_container: GridContainer = %GridContainer
@onready var timer_label: Label = %TimerLabel
@onready var error_label: Label = %ErrorLabel
@onready var difficulty_button: OptionButton = %DifficultyButton
@onready var number_pad: HBoxContainer = %NumberPad
@onready var new_game_button: Button = %NewGameButton
@onready var undo_button: Button = %UndoButton
@onready var grid_panel: Panel = %GridPanel
@onready var game_over_overlay: ColorRect = %GameOverOverlay
@onready var game_over_message: Label = %MessageLabel
@onready var try_again_button: Button = %TryAgainButton

# -- Constants --
const GRID_SIZE = 9
const MAX_MISTAKES = 3

# -- Colors --
const COLOR_CELL_NORMAL = Color("#4A494B")
const COLOR_CELL_HOVER = Color("#5A595B")
const COLOR_CELL_SELECTED = Color("#6A6A8A")
const COLOR_CELL_CORRECT = Color("#2E7D4A")
const COLOR_CELL_WRONG = Color("#8B2E2E")
const COLOR_GRID_PANEL = Color("#2A292B")
const COLOR_CELL_BORDER = Color("#555555")
const COLOR_BOX_BORDER = Color("#888888")
const COLOR_CLUE_TEXT = Color("#FFFFFF")
const COLOR_PLAYER_TEXT = Color("#B0C4FF")
const COLOR_ACCENT = Color("#7A7ABA")
const COLOR_UI_TEXT = Color("#CCCCCC")

# -- Game State --
var generator: SudokuGenerator
var solution_grid: Array = []
var puzzle_grid: Array = []
var player_grid: Array = []
var cell_buttons: Array = []  # 2D array of Button references
var selected_cell: Vector2i = Vector2i(-1, -1)
var move_history: Array = []
var mistakes: int = 0
var elapsed_seconds: float = 0.0
var game_active: bool = false

func _ready() -> void:
	generator = SudokuGenerator.new()
	_style_grid_panel()
	_create_number_pad()
	_connect_signals()
	new_game()

func _style_grid_panel() -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = COLOR_GRID_PANEL
	style.border_color = COLOR_BOX_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	grid_panel.add_theme_stylebox_override("panel", style)

func _connect_signals() -> void:
	new_game_button.pressed.connect(new_game)
	undo_button.pressed.connect(undo_move)
	difficulty_button.item_selected.connect(_on_difficulty_changed)
	try_again_button.pressed.connect(new_game)

func new_game() -> void:
	# Reset state
	mistakes = 0
	elapsed_seconds = 0.0
	game_active = true
	move_history.clear()
	selected_cell = Vector2i(-1, -1)
	game_over_overlay.visible = false
	
	# Update UI
	error_label.text = "Mistakes: 0/%d" % MAX_MISTAKES
	timer_label.text = "00:00"
	
	# Generate puzzle
	generator.generate(Settings.get_removals())
	solution_grid = generator.solution_grid
	puzzle_grid = generator.puzzle_grid
	
	# Create player grid (copy of puzzle)
	player_grid = []
	for row in puzzle_grid:
		player_grid.append(row.duplicate())
	
	# Build grid UI
	_build_grid()

func _build_grid() -> void:
	# Clear existing children
	for child in grid_container.get_children():
		child.queue_free()
	
	cell_buttons = []
	for row in range(GRID_SIZE):
		var button_row: Array = []
		for col in range(GRID_SIZE):
			var btn = Button.new()
			btn.custom_minimum_size = Vector2(72, 64)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			
			var is_clue = puzzle_grid[row][col] != 0
			
			# Set text
			if is_clue:
				btn.text = str(puzzle_grid[row][col])
			else:
				btn.text = ""
			
			# Style the button
			_style_cell_button(btn, is_clue, false)
			
			# Add 3x3 box margin separation
			_add_box_margins(btn, row, col)
			
			btn.pressed.connect(_on_cell_pressed.bind(row, col))
			grid_container.add_child(btn)
			button_row.append(btn)
		cell_buttons.append(button_row)

func _style_cell_button(btn: Button, is_clue: bool, is_selected: bool) -> void:
	# Normal style
	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = COLOR_CELL_SELECTED if is_selected else COLOR_CELL_NORMAL
	normal_style.border_color = COLOR_CELL_BORDER
	normal_style.set_border_width_all(1)
	normal_style.set_corner_radius_all(2)
	btn.add_theme_stylebox_override("normal", normal_style)
	
	# Hover style
	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = COLOR_CELL_SELECTED if is_selected else COLOR_CELL_HOVER
	hover_style.border_color = COLOR_CELL_BORDER
	hover_style.set_border_width_all(1)
	hover_style.set_corner_radius_all(2)
	btn.add_theme_stylebox_override("hover", hover_style)
	
	# Pressed style (same as hover)
	btn.add_theme_stylebox_override("pressed", hover_style.duplicate())
	
	# Focus style (same as selected)
	var focus_style = StyleBoxFlat.new()
	focus_style.bg_color = COLOR_CELL_SELECTED
	focus_style.border_color = COLOR_ACCENT
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(2)
	btn.add_theme_stylebox_override("focus", focus_style)
	
	# Text styling
	btn.add_theme_font_size_override("font_size", 28)
	if is_clue:
		btn.add_theme_color_override("font_color", COLOR_CLUE_TEXT)
	else:
		btn.add_theme_color_override("font_color", COLOR_PLAYER_TEXT)

func _add_box_margins(btn: Button, row: int, col: int) -> void:
	# Add extra margin after every 3rd column and row to visually separate 3x3 boxes
	# We do this by adjusting the button's content margin on the relevant side
	var styles = ["normal", "hover", "pressed", "focus"]
	var right_margin = 6 if col % 3 == 2 and col != 8 else 0
	var bottom_margin = 6 if row % 3 == 2 and row != 8 else 0
	
	for style_name in styles:
		var style: StyleBoxFlat = btn.get_theme_stylebox(style_name)
		if style:
			style.content_margin_right += right_margin
			style.content_margin_bottom += bottom_margin

func _create_number_pad() -> void:
	for i in range(1, 10):
		var btn = Button.new()
		btn.text = str(i)
		btn.custom_minimum_size = Vector2(72, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 24)
		
		var style = StyleBoxFlat.new()
		style.bg_color = COLOR_CELL_NORMAL
		style.border_color = COLOR_CELL_BORDER
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", style)
		
		var hover = StyleBoxFlat.new()
		hover.bg_color = COLOR_CELL_HOVER
		hover.border_color = COLOR_CELL_BORDER
		hover.set_border_width_all(1)
		hover.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover.duplicate())
		
		btn.add_theme_color_override("font_color", COLOR_UI_TEXT)
		btn.pressed.connect(_on_number_pressed.bind(i))
		number_pad.add_child(btn)

func _on_cell_pressed(row: int, col: int) -> void:
	if not game_active:
		return
	# Deselect previous
	if selected_cell != Vector2i(-1, -1):
		var prev_btn = cell_buttons[selected_cell.x][selected_cell.y]
		var is_clue = puzzle_grid[selected_cell.x][selected_cell.y] != 0
		_style_cell_button(prev_btn, is_clue, false)
	# Select new
	selected_cell = Vector2i(row, col)
	var btn = cell_buttons[row][col]
	var is_clue = puzzle_grid[row][col] != 0
	_style_cell_button(btn, is_clue, true)

func _on_number_pressed(number: int) -> void:
	place_number(number)

func _on_difficulty_changed(index: int) -> void:
	Settings.difficulty = index as Settings.Difficulty
	new_game()

# Placeholder stubs for next tasks
func place_number(_number: int) -> void:
	pass

func undo_move() -> void:
	pass
```

Note: The scene file needs `unique_name_in_owner = true` on nodes that use `%` references. We'll update the `.tscn` to add this.

**Step 2: Update game.tscn to attach the script and set unique names**

Add to the `[node name="Game"]` line in game.tscn:
```
script = ExtResource("1_game")
```

Add an `[ext_resource]` at the top:
```
[ext_resource type="Script" path="res://scripts/game.gd" id="1_game"]
```

Add `unique_name_in_owner = true` to these nodes: `GridContainer`, `TimerLabel`, `ErrorLabel`, `DifficultyButton`, `NumberPad`, `NewGameButton`, `UndoButton`, `GridPanel`, `GameOverOverlay`, `MessageLabel`, `TryAgainButton`.

**Step 3: Run the project in Godot**

Expected: The game launches with an 800x900 window, dark background, a grid of 81 styled buttons with the puzzle displayed (clue cells in white, empty cells blank), a number pad of 9 buttons below, top bar with difficulty dropdown / timer / error label, and bottom bar with Undo and New Game buttons. Clicking a cell highlights it. No game logic works yet beyond display.

**Step 4: Commit**

```bash
git add scripts/game.gd scenes/game.tscn
git commit -m "feat: implement game initialization, grid rendering, and cell selection"
```

---

### Task 6: Implement Number Placement and Error Checking

**Files:**
- Modify: `scripts/game.gd` — replace `place_number()` stub

**Step 1: Implement place_number()**

Replace the `place_number` stub with:

```gdscript
func place_number(number: int) -> void:
	if not game_active:
		return
	if selected_cell == Vector2i(-1, -1):
		return
	
	var row = selected_cell.x
	var col = selected_cell.y
	
	# Can't overwrite given clues
	if puzzle_grid[row][col] != 0:
		return
	
	var old_value = player_grid[row][col]
	player_grid[row][col] = number
	
	# Record move for undo
	move_history.append({
		"row": row,
		"col": col,
		"old_value": old_value,
		"new_value": number
	})
	
	var btn = cell_buttons[row][col]
	btn.text = str(number)
	
	# Check correctness
	if number == solution_grid[row][col]:
		_flash_cell(btn, COLOR_CELL_CORRECT)
		_check_win()
	else:
		_flash_cell(btn, COLOR_CELL_WRONG)
		mistakes += 1
		error_label.text = "Mistakes: %d/%d" % [mistakes, MAX_MISTAKES]
		if mistakes >= MAX_MISTAKES:
			_game_over()

func _flash_cell(btn: Button, color: Color) -> void:
	var style: StyleBoxFlat = btn.get_theme_stylebox("normal").duplicate()
	style.bg_color = color
	btn.add_theme_stylebox_override("normal", style)

func _check_win() -> void:
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if player_grid[row][col] != solution_grid[row][col]:
				return
	# Win!
	game_active = false
	var minutes = int(elapsed_seconds) / 60
	var seconds = int(elapsed_seconds) % 60
	game_over_message.text = "Congratulations!\nTime: %02d:%02d" % [minutes, seconds]
	try_again_button.text = "New Game"
	game_over_overlay.visible = true

func _game_over() -> void:
	game_active = false
	game_over_message.text = "Game Over"
	try_again_button.text = "Try Again"
	game_over_overlay.visible = true
```

**Step 2: Run the project**

Expected: Click a cell, then click a number pad button. If correct, cell flashes green. If wrong, cell flashes red and mistake counter increments. At 3 mistakes, the Game Over overlay appears.

**Step 3: Commit**

```bash
git add scripts/game.gd
git commit -m "feat: implement number placement with correctness checking and game over"
```

---

### Task 7: Implement Undo

**Files:**
- Modify: `scripts/game.gd` — replace `undo_move()` stub

**Step 1: Implement undo_move()**

Replace the `undo_move` stub with:

```gdscript
func undo_move() -> void:
	if not game_active:
		return
	if move_history.is_empty():
		return
	
	var last_move = move_history.pop_back()
	var row = last_move["row"]
	var col = last_move["col"]
	var old_value = last_move["old_value"]
	
	player_grid[row][col] = old_value
	
	var btn = cell_buttons[row][col]
	if old_value == 0:
		btn.text = ""
	else:
		btn.text = str(old_value)
	
	# Reset cell styling back to normal
	_style_cell_button(btn, false, selected_cell == Vector2i(row, col))
```

**Step 2: Run the project**

Expected: Place a number, then click Undo. The cell reverts to its previous state (empty or prior number) and any red/green coloring is cleared.

**Step 3: Commit**

```bash
git add scripts/game.gd
git commit -m "feat: implement undo functionality"
```

---

### Task 8: Implement Timer

**Files:**
- Modify: `scripts/game.gd` — update `_process()`

**Step 1: Implement the timer in _process()**

Add/replace the `_process` function:

```gdscript
func _process(delta: float) -> void:
	if game_active:
		elapsed_seconds += delta
		var minutes = int(elapsed_seconds) / 60
		var seconds = int(elapsed_seconds) % 60
		timer_label.text = "%02d:%02d" % [minutes, seconds]
```

**Step 2: Run the project**

Expected: Timer counts up from 00:00. Stops when game is won or 3 mistakes reached. Resets to 00:00 on New Game.

**Step 3: Commit**

```bash
git add scripts/game.gd
git commit -m "feat: implement game timer"
```

---

### Task 9: Implement Keyboard Input

**Files:**
- Modify: `scripts/game.gd` — add `_unhandled_input()`

**Step 1: Add keyboard input handler**

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if not game_active:
		return
	
	if event is InputEventKey and event.pressed:
		var key_event = event as InputEventKey
		
		# Number keys 1-9
		if key_event.keycode >= KEY_1 and key_event.keycode <= KEY_9:
			var number = key_event.keycode - KEY_0
			place_number(number)
			get_viewport().set_input_as_handled()
		
		# Numpad 1-9
		elif key_event.keycode >= KEY_KP_1 and key_event.keycode <= KEY_KP_9:
			var number = key_event.keycode - KEY_KP_0
			place_number(number)
			get_viewport().set_input_as_handled()
		
		# Backspace/Delete — clear cell
		elif key_event.keycode == KEY_BACKSPACE or key_event.keycode == KEY_DELETE:
			_clear_selected_cell()
			get_viewport().set_input_as_handled()
		
		# Ctrl+Z — undo
		elif key_event.keycode == KEY_Z and key_event.ctrl_pressed:
			undo_move()
			get_viewport().set_input_as_handled()
		
		# Arrow keys — navigate
		elif key_event.keycode == KEY_UP:
			_move_selection(Vector2i(-1, 0))
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_DOWN:
			_move_selection(Vector2i(1, 0))
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_LEFT:
			_move_selection(Vector2i(0, -1))
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_RIGHT:
			_move_selection(Vector2i(0, 1))
			get_viewport().set_input_as_handled()

func _move_selection(direction: Vector2i) -> void:
	var new_pos: Vector2i
	if selected_cell == Vector2i(-1, -1):
		new_pos = Vector2i(0, 0)
	else:
		new_pos = selected_cell + direction
	
	new_pos.x = clampi(new_pos.x, 0, GRID_SIZE - 1)
	new_pos.y = clampi(new_pos.y, 0, GRID_SIZE - 1)
	
	_on_cell_pressed(new_pos.x, new_pos.y)

func _clear_selected_cell() -> void:
	if selected_cell == Vector2i(-1, -1):
		return
	var row = selected_cell.x
	var col = selected_cell.y
	if puzzle_grid[row][col] != 0:
		return  # Can't clear a given clue
	if player_grid[row][col] == 0:
		return  # Already empty
	
	# Record as undo-able move
	move_history.append({
		"row": row,
		"col": col,
		"old_value": player_grid[row][col],
		"new_value": 0
	})
	
	player_grid[row][col] = 0
	var btn = cell_buttons[row][col]
	btn.text = ""
	_style_cell_button(btn, false, true)
```

**Step 2: Run the project**

Expected: Arrow keys move the selected cell. Number keys and numpad keys place numbers. Backspace/Delete clears a player-entered cell. Ctrl+Z undoes the last move.

**Step 3: Commit**

```bash
git add scripts/game.gd
git commit -m "feat: implement keyboard input (arrows, numbers, delete, ctrl+z)"
```

---

### Task 10: Style the Bottom Bar Buttons and Number Pad Accent

**Files:**
- Modify: `scripts/game.gd`

**Step 1: Add button styling to _ready() and _connect_signals()**

Add these helper calls at the end of `_ready()`, after `new_game()`:

```gdscript
func _style_ui_buttons() -> void:
	for btn in [new_game_button, undo_button, try_again_button]:
		var style = StyleBoxFlat.new()
		style.bg_color = COLOR_ACCENT
		style.set_corner_radius_all(4)
		style.set_content_margin_all(8)
		btn.add_theme_stylebox_override("normal", style)
		
		var hover = StyleBoxFlat.new()
		hover.bg_color = COLOR_ACCENT.lightened(0.2)
		hover.set_corner_radius_all(4)
		hover.set_content_margin_all(8)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover.duplicate())
		
		btn.add_theme_color_override("font_color", Color.WHITE)
```

Call `_style_ui_buttons()` from `_ready()` after `new_game()`.

**Step 2: Run the project**

Expected: Undo, New Game, and Try Again buttons have the purple accent color. Number pad buttons are styled consistently.

**Step 3: Commit**

```bash
git add scripts/game.gd
git commit -m "feat: style UI buttons with accent color"
```

---

### Task 11: Final Polish — Difficulty Sync and Edge Cases

**Files:**
- Modify: `scripts/game.gd`

**Step 1: Sync difficulty button with Settings on startup**

In `_ready()`, after creating the generator, add:

```gdscript
difficulty_button.selected = Settings.difficulty
```

**Step 2: Prevent button focus from stealing keyboard input**

In `_build_grid()`, after creating each button, add:

```gdscript
btn.focus_mode = Control.FOCUS_NONE
```

Do the same in `_create_number_pad()`:

```gdscript
btn.focus_mode = Control.FOCUS_NONE
```

And for `new_game_button`, `undo_button`, `try_again_button` in `_ready()`:

```gdscript
new_game_button.focus_mode = Control.FOCUS_NONE
undo_button.focus_mode = Control.FOCUS_NONE
difficulty_button.focus_mode = Control.FOCUS_NONE
```

**Step 3: Run the project end-to-end**

Verify all features:
- Grid renders with 3x3 box separation
- Click cell to select, click number to place
- Arrow keys navigate, 1-9 keys place, Backspace clears, Ctrl+Z undoes
- Wrong answers increment mistake counter and flash red
- 3 mistakes shows Game Over overlay
- Completing puzzle shows Congratulations with time
- Difficulty dropdown changes difficulty and starts new game
- Timer counts up and stops on game end
- New Game button resets everything
- Undo restores previous cell state

**Step 4: Commit**

```bash
git add scripts/game.gd
git commit -m "feat: final polish — difficulty sync, focus handling, edge cases"
```

---

### Task 12: Commit All Files and Clean Up

**Step 1: Add all remaining project files to git**

```bash
git add project.godot icon.svg icon.svg.import .gitignore .gitattributes .editorconfig
git commit -m "chore: add remaining project files"
```

**Step 2: Verify clean git state**

```bash
git status
```

Expected: clean working tree (`.godot/` should be in `.gitignore`).
