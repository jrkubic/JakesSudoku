extends Control

# -- Node References --
@onready var grid_container: GridContainer = %GridContainer
@onready var timer_label: Label = %TimerLabel
@onready var difficulty_button: OptionButton = %DifficultyButton
@onready var new_game_button: Button = %NewGameButton
@onready var grid_panel: Panel = %GridPanel
@onready var game_over_overlay: ColorRect = %GameOverOverlay
@onready var game_over_message: Label = %MessageLabel
@onready var continue_button: Button = %ContinueButton
@onready var try_again_button: Button = %TryAgainButton

# -- Constants --
const GRID_SIZE = 9
const BOX_BORDER_WIDTH = 3
const CELL_BORDER_WIDTH = 1

# -- Colors --
const COLOR_CELL_NORMAL = Color("#4A494B")
const COLOR_CELL_HOVER = Color("#5A595B")
const COLOR_CELL_SELECTED = Color("#6A6A8A")
const COLOR_GRID_PANEL = Color("#2A292B")
const COLOR_CELL_BORDER = Color("#555555")
const COLOR_BOX_BORDER = Color("#888888")
const COLOR_CLUE_TEXT = Color("#FFFFFF")
const COLOR_PLAYER_TEXT = Color("#B0C4FF")
const COLOR_ACCENT = Color("#7A7ABA")
const COLOR_UI_TEXT = Color("#CCCCCC")
const COLOR_INCORRECT = Color("#8B2E2E")

# -- Game State --
var generator: SudokuGenerator
var solution_grid: Array = []
var puzzle_grid: Array = []
var player_grid: Array = []
var cell_buttons: Array = []  # 2D array of Button references
var selected_cell: Vector2i = Vector2i(-1, -1)
var move_history: Array = []
var elapsed_seconds: float = 0.0
var game_active: bool = false

func _ready() -> void:
	generator = SudokuGenerator.new()
	_style_grid_panel()
	_connect_signals()
	new_game_button.focus_mode = Control.FOCUS_NONE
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
	_add_box_borders(btn, row, col)

func _style_grid_panel() -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = COLOR_BOX_BORDER
	style.border_color = COLOR_BOX_BORDER
	style.set_border_width_all(BOX_BORDER_WIDTH)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(0)
	grid_panel.add_theme_stylebox_override("panel", style)

func _connect_signals() -> void:
	new_game_button.pressed.connect(new_game)
	difficulty_button.item_selected.connect(_on_difficulty_changed)
	try_again_button.pressed.connect(new_game)
	continue_button.pressed.connect(_continue_editing)

func new_game() -> void:
	# Reset state
	elapsed_seconds = 0.0
	game_active = true
	move_history.clear()
	selected_cell = Vector2i(-1, -1)
	game_over_overlay.visible = false
	continue_button.visible = false

	# Update UI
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

			# Add 3x3 box border styling
			_add_box_borders(btn, row, col)

			btn.pressed.connect(_on_cell_pressed.bind(row, col))
			grid_container.add_child(btn)
			button_row.append(btn)
		cell_buttons.append(button_row)

func _style_cell_button(btn: Button, is_clue: bool, is_selected: bool) -> void:
	# Normal style
	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = COLOR_CELL_SELECTED if is_selected else COLOR_CELL_NORMAL
	normal_style.border_color = COLOR_CELL_BORDER
	normal_style.set_border_width_all(CELL_BORDER_WIDTH)
	normal_style.set_corner_radius_all(0)
	btn.add_theme_stylebox_override("normal", normal_style)

	# Hover style
	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = COLOR_CELL_SELECTED if is_selected else COLOR_CELL_HOVER
	hover_style.border_color = COLOR_CELL_BORDER
	hover_style.set_border_width_all(CELL_BORDER_WIDTH)
	hover_style.set_corner_radius_all(0)
	btn.add_theme_stylebox_override("hover", hover_style)

	# Pressed style (same as hover)
	btn.add_theme_stylebox_override("pressed", hover_style.duplicate())

	# Focus style
	var focus_style = StyleBoxFlat.new()
	focus_style.bg_color = COLOR_CELL_SELECTED
	focus_style.border_color = COLOR_ACCENT
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(0)
	btn.add_theme_stylebox_override("focus", focus_style)

	# Text styling
	btn.add_theme_font_size_override("font_size", 28)
	if is_clue:
		btn.add_theme_color_override("font_color", COLOR_CLUE_TEXT)
	else:
		btn.add_theme_color_override("font_color", COLOR_PLAYER_TEXT)

func _add_box_borders(btn: Button, row: int, col: int) -> void:
	# Thicken borders on edges that sit on 3x3 box boundaries
	var styles = ["normal", "hover", "pressed", "focus"]

	# Determine which sides of this cell are on a box boundary
	var left_thick = (col % 3 == 0)
	var right_thick = (col % 3 == 2)
	var top_thick = (row % 3 == 0)
	var bottom_thick = (row % 3 == 2)

	for style_name in styles:
		var style: StyleBoxFlat = btn.get_theme_stylebox(style_name)
		if style:
			style.border_color = COLOR_CELL_BORDER
			style.border_width_left = BOX_BORDER_WIDTH if left_thick else CELL_BORDER_WIDTH
			style.border_width_right = BOX_BORDER_WIDTH if right_thick else CELL_BORDER_WIDTH
			style.border_width_top = BOX_BORDER_WIDTH if top_thick else CELL_BORDER_WIDTH
			style.border_width_bottom = BOX_BORDER_WIDTH if bottom_thick else CELL_BORDER_WIDTH

			# Use the thicker border color on box edges
			if left_thick or right_thick or top_thick or bottom_thick:
				style.border_color = COLOR_BOX_BORDER

func _on_cell_pressed(row: int, col: int) -> void:
	if not game_active:
		return
	# Deselect previous
	if selected_cell != Vector2i(-1, -1):
		var prev_btn = cell_buttons[selected_cell.x][selected_cell.y]
		var is_clue = puzzle_grid[selected_cell.x][selected_cell.y] != 0
		_style_cell_button(prev_btn, is_clue, false)
		_add_box_borders(prev_btn, selected_cell.x, selected_cell.y)
	# Select new
	selected_cell = Vector2i(row, col)
	var btn = cell_buttons[row][col]
	var is_clue = puzzle_grid[row][col] != 0
	_style_cell_button(btn, is_clue, true)
	_add_box_borders(btn, row, col)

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

	# Check if all cells are filled
	_check_completion()

func _check_completion() -> void:
	# Are all cells filled?
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if player_grid[row][col] == 0:
				return  # Not all filled yet

	# All cells filled -- check if correct
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if player_grid[row][col] != solution_grid[row][col]:
				# Incorrect solution -- highlight wrong cells
				_show_incorrect_cells()
				game_over_message.text = "Incorrect Solution"
				try_again_button.text = "Try Again (Reset)"
				continue_button.visible = true
				game_over_overlay.visible = true
				game_active = false
				return

	# Correct -- win!
	game_active = false
	var minutes = int(elapsed_seconds) / 60
	var seconds = int(elapsed_seconds) % 60
	game_over_message.text = "Congratulations!\nTime: %02d:%02d" % [minutes, seconds]
	try_again_button.text = "New Game"
	continue_button.visible = false
	game_over_overlay.visible = true

func _show_incorrect_cells() -> void:
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if player_grid[row][col] != solution_grid[row][col]:
				var btn = cell_buttons[row][col]
				var style: StyleBoxFlat = btn.get_theme_stylebox("normal").duplicate()
				style.bg_color = COLOR_INCORRECT
				btn.add_theme_stylebox_override("normal", style)

func _continue_editing() -> void:
	# Dismiss overlay and let the player keep editing their current grid
	game_over_overlay.visible = false
	game_active = true
	# Reset incorrect cell highlighting back to normal
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if puzzle_grid[row][col] == 0:
				var btn = cell_buttons[row][col]
				_style_cell_button(btn, false, selected_cell == Vector2i(row, col))
				_add_box_borders(btn, row, col)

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
	_add_box_borders(btn, row, col)

func _style_ui_buttons() -> void:
	for btn in [new_game_button, try_again_button, continue_button]:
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
