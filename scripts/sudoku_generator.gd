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
	var start_row = int(row / 3) * 3
	var start_col = int(col / 3) * 3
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
	var max_attempts = removals * 10
	var attempts = 0
	while removed < removals and attempts < max_attempts:
		attempts += 1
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
	var grid_copy: Array = []
	for row in grid:
		grid_copy.append(row.duplicate())
	_try_solve(grid_copy)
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
