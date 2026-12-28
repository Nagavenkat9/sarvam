extends Node
# Global game state: language, unlocked levels, best grades.

var lang := "en"
var unlocked := [1, 2]
var best := {}
var voice_ok := false   # true after the player allows voice once

func save_grade(level: int, grade: String) -> void:
	var old: String = best.get(level, "")
	if old == "" or _rank(grade) > _rank(old):
		best[level] = grade

func _rank(grade: String) -> int:
	return "DCBAS".find(grade)
