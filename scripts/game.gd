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
	new_game_button.focus_mode = Control.FOCUS_NONE
	undo_button.focus_mode = Control.FOCUS_NONE
	difficulty_button.focus_mode = Control.FOCUS_NONE
	difficulty_button.selected = Settings.difficulty
	new_game()
	_style_ui_buttons()

func _process(delta: float) -> void:
	if game_active:
		elapsed_seconds += delta
		var minutes = int(elapsed_seconds) / 60
		var seconds = int(elapsed_seconds) % 60
		timer_label.text = "%02d:%02d" % [minutes, seconds]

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
	_add_box_margins(btn, row, col)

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
			btn.focus_mode = Control.FOCUS_NONE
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
		btn.focus_mode = Control.FOCUS_NONE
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
		_add_box_margins(prev_btn, selected_cell.x, selected_cell.y)
	# Select new
	selected_cell = Vector2i(row, col)
	var btn = cell_buttons[row][col]
	var is_clue = puzzle_grid[row][col] != 0
	_style_cell_button(btn, is_clue, true)
	_add_box_margins(btn, row, col)

func _on_number_pressed(number: int) -> void:
	place_number(number)

func _on_difficulty_changed(index: int) -> void:
	Settings.difficulty = index as Settings.Difficulty
	new_game()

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
	_add_box_margins(btn, row, col)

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
