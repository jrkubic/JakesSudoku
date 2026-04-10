extends Control

const RECORDS_PATH = "user://records.json"

# -- Node References --
@onready var grid_container: GridContainer = %GridContainer
@onready var timer_label: Label = %TimerLabel
@onready var difficulty_button: OptionButton = %DifficultyButton
@onready var new_game_button: Button = %NewGameButton
@onready var check_button: Button = %CheckButton
@onready var records_button: Button = %RecordsButton
@onready var grid_panel: Panel = %GridPanel
@onready var game_over_overlay: ColorRect = %GameOverOverlay
@onready var game_over_message: Label = %MessageLabel
@onready var name_input: LineEdit = %NameInput
@onready var save_button: Button = %SaveButton
@onready var new_game_button_2: Button = %NewGameButton2
@onready var confirm_overlay: ColorRect = %ConfirmOverlay
@onready var confirm_yes: Button = %ConfirmYes
@onready var confirm_no: Button = %ConfirmNo
@onready var records_overlay: ColorRect = %RecordsOverlay
@onready var records_list: RichTextLabel = %RecordsList
@onready var close_records: Button = %CloseRecords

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
const COLOR_CHECK = Color("#2E7D4A")
const COLOR_CHECK_WRONG = Color("#8B2E2E")

# -- Game State --
var generator: SudokuGenerator
var solution_grid: Array = []
var puzzle_grid: Array = []
var player_grid: Array = []
var cell_buttons: Array = []
var selected_cell: Vector2i = Vector2i(-1, -1)
var move_history: Array = []
var elapsed_seconds: float = 0.0
var game_active: bool = false
var records: Array = []
var pending_record_time: float = 0.0

func _ready() -> void:
	generator = SudokuGenerator.new()
	_load_records()
	_style_grid_panel()
	_connect_signals()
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

		if key_event.keycode >= KEY_1 and key_event.keycode <= KEY_9:
			place_number(key_event.keycode - KEY_0)
			get_viewport().set_input_as_handled()
		elif key_event.keycode >= KEY_KP_1 and key_event.keycode <= KEY_KP_9:
			place_number(key_event.keycode - KEY_KP_0)
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_BACKSPACE or key_event.keycode == KEY_DELETE:
			_clear_selected_cell()
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_Z and key_event.ctrl_pressed:
			undo_move()
			get_viewport().set_input_as_handled()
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
		return
	if player_grid[row][col] == 0:
		return

	move_history.append({
		"row": row, "col": col,
		"old_value": player_grid[row][col], "new_value": 0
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
	new_game_button.pressed.connect(_request_new_game)
	check_button.pressed.connect(_on_check_pressed)
	difficulty_button.item_selected.connect(_on_difficulty_changed)
	confirm_yes.pressed.connect(_confirm_new_game)
	confirm_no.pressed.connect(_cancel_new_game)
	records_button.pressed.connect(_show_records)
	close_records.pressed.connect(_hide_records)
	save_button.pressed.connect(_on_save_record)
	new_game_button_2.pressed.connect(new_game)

func _request_new_game() -> void:
	if move_history.is_empty():
		new_game()
		return
	confirm_overlay.visible = true

func _confirm_new_game() -> void:
	confirm_overlay.visible = false
	new_game()

func _cancel_new_game() -> void:
	confirm_overlay.visible = false

func new_game() -> void:
	elapsed_seconds = 0.0
	game_active = true
	move_history.clear()
	selected_cell = Vector2i(-1, -1)
	game_over_overlay.visible = false
	confirm_overlay.visible = false
	pending_record_time = 0.0

	timer_label.text = "00:00"
	_reset_check_button()

	generator.generate(Settings.get_removals())
	solution_grid = generator.solution_grid
	puzzle_grid = generator.puzzle_grid

	player_grid = []
	for row in puzzle_grid:
		player_grid.append(row.duplicate())

	_build_grid()

func _build_grid() -> void:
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
			btn.text = str(puzzle_grid[row][col]) if is_clue else ""

			_style_cell_button(btn, is_clue, false)
			_add_box_borders(btn, row, col)

			btn.pressed.connect(_on_cell_pressed.bind(row, col))
			grid_container.add_child(btn)
			button_row.append(btn)
		cell_buttons.append(button_row)

func _style_cell_button(btn: Button, is_clue: bool, is_selected: bool) -> void:
	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = COLOR_CELL_SELECTED if is_selected else COLOR_CELL_NORMAL
	normal_style.border_color = COLOR_CELL_BORDER
	normal_style.set_border_width_all(CELL_BORDER_WIDTH)
	normal_style.set_corner_radius_all(0)
	btn.add_theme_stylebox_override("normal", normal_style)

	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = COLOR_CELL_SELECTED if is_selected else COLOR_CELL_HOVER
	hover_style.border_color = COLOR_CELL_BORDER
	hover_style.set_border_width_all(CELL_BORDER_WIDTH)
	hover_style.set_corner_radius_all(0)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", hover_style.duplicate())

	var focus_style = StyleBoxFlat.new()
	focus_style.bg_color = COLOR_CELL_SELECTED
	focus_style.border_color = COLOR_ACCENT
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(0)
	btn.add_theme_stylebox_override("focus", focus_style)

	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", COLOR_CLUE_TEXT if is_clue else COLOR_PLAYER_TEXT)

func _add_box_borders(btn: Button, row: int, col: int) -> void:
	var styles = ["normal", "hover", "pressed", "focus"]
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
			if left_thick or right_thick or top_thick or bottom_thick:
				style.border_color = COLOR_BOX_BORDER

func _on_cell_pressed(row: int, col: int) -> void:
	if not game_active:
		return
	if selected_cell != Vector2i(-1, -1):
		var prev_btn = cell_buttons[selected_cell.x][selected_cell.y]
		var is_clue = puzzle_grid[selected_cell.x][selected_cell.y] != 0
		_style_cell_button(prev_btn, is_clue, false)
		_add_box_borders(prev_btn, selected_cell.x, selected_cell.y)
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
	if puzzle_grid[row][col] != 0:
		return

	var old_value = player_grid[row][col]
	player_grid[row][col] = number

	move_history.append({
		"row": row, "col": col,
		"old_value": old_value, "new_value": number
	})

	cell_buttons[row][col].text = str(number)

	# Reset check button if it was showing "Incorrect"
	_reset_check_button()

# -- Check Solution --

func _on_check_pressed() -> void:
	if not game_active:
		return

	# Must have all cells filled
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if player_grid[row][col] == 0:
				check_button.text = "Fill all cells first!"
				return

	# Check correctness
	for row in range(GRID_SIZE):
		for col in range(GRID_SIZE):
			if player_grid[row][col] != solution_grid[row][col]:
				# Wrong -- flash the button red
				check_button.text = "Incorrect!"
				_style_check_button(COLOR_CHECK_WRONG)
				return

	# Correct -- win!
	game_active = false
	pending_record_time = elapsed_seconds
	var minutes = int(elapsed_seconds) / 60
	var seconds = int(elapsed_seconds) % 60
	game_over_message.text = "Congratulations!\nTime: %02d:%02d" % [minutes, seconds]
	name_input.text = "AAA"
	name_input.grab_focus()
	name_input.select_all()
	game_over_overlay.visible = true

func _reset_check_button() -> void:
	check_button.text = "Check My Solution"
	_style_check_button(COLOR_CHECK)

func _style_check_button(color: Color) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	check_button.add_theme_stylebox_override("normal", style)

	var hover = StyleBoxFlat.new()
	hover.bg_color = color.lightened(0.15)
	hover.set_corner_radius_all(4)
	hover.set_content_margin_all(8)
	check_button.add_theme_stylebox_override("hover", hover)
	check_button.add_theme_stylebox_override("pressed", hover.duplicate())

# -- Save Record with Name --

func _on_save_record() -> void:
	var name_text = name_input.text.strip_edges().to_upper()
	if name_text.length() == 0:
		name_text = "AAA"
	# Pad to 3 chars if shorter
	while name_text.length() < 3:
		name_text += "A"
	# Truncate to 3
	name_text = name_text.substr(0, 3)

	_save_record(pending_record_time, name_text)
	game_over_overlay.visible = false
	new_game()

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
	btn.text = "" if old_value == 0 else str(old_value)

	_style_cell_button(btn, false, selected_cell == Vector2i(row, col))
	_add_box_borders(btn, row, col)
	_reset_check_button()

# -- Records --

func _load_records() -> void:
	if not FileAccess.file_exists(RECORDS_PATH):
		records = []
		return
	var file = FileAccess.open(RECORDS_PATH, FileAccess.READ)
	var json = JSON.new()
	if json.parse(file.get_as_text()) == OK:
		records = json.data
	else:
		records = []

func _save_record(time_seconds: float, player_name: String) -> void:
	var difficulty_names = ["Easy", "Medium", "Hard"]
	var record = {
		"name": player_name,
		"difficulty": difficulty_names[Settings.difficulty],
		"time_seconds": time_seconds,
		"date": Time.get_datetime_string_from_system(false, true)
	}
	records.append(record)

	var file = FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(records, "\t"))

func _show_records() -> void:
	_update_records_display()
	records_overlay.visible = true

func _hide_records() -> void:
	records_overlay.visible = false

func _update_records_display() -> void:
	if records.is_empty():
		records_list.text = "No records yet. Complete a puzzle to set a time!"
		return

	var by_difficulty = {"Easy": [], "Medium": [], "Hard": []}
	for r in records:
		if r["difficulty"] in by_difficulty:
			by_difficulty[r["difficulty"]].append(r)

	var text = ""

	for diff in ["Easy", "Medium", "Hard"]:
		var diff_records = by_difficulty[diff]
		if diff_records.is_empty():
			continue

		diff_records.sort_custom(func(a, b): return a["time_seconds"] < b["time_seconds"])

		var best = diff_records[0]
		var best_min = int(best["time_seconds"]) / 60
		var best_sec = int(best["time_seconds"]) % 60
		var best_name = best.get("name", "???")

		text += "[b]%s[/b]  —  Best: %s %02d:%02d  (%d games)\n" % [diff, best_name, best_min, best_sec, diff_records.size()]

		var recent = diff_records.duplicate()
		recent.sort_custom(func(a, b): return a["date"] > b["date"])
		var show_count = mini(recent.size(), 5)
		for i in range(show_count):
			var r = recent[i]
			var t_min = int(r["time_seconds"]) / 60
			var t_sec = int(r["time_seconds"]) % 60
			var r_name = r.get("name", "???")
			text += "  %s  %02d:%02d  —  %s\n" % [r_name, t_min, t_sec, r["date"]]
		text += "\n"

	records_list.text = text

func _style_ui_buttons() -> void:
	var accent_buttons = [new_game_button, records_button, confirm_yes, confirm_no, close_records, save_button, new_game_button_2]
	for btn in accent_buttons:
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
		btn.focus_mode = Control.FOCUS_NONE

	# Check button gets its own green style
	_style_check_button(COLOR_CHECK)
	check_button.add_theme_color_override("font_color", Color.WHITE)
	check_button.focus_mode = Control.FOCUS_NONE
