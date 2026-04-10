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
