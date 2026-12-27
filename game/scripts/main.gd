extends Node
# Loads everything else. Menus and the map come in step 8.

func _ready() -> void:
	var level := preload("res://scenes/level.tscn").instantiate()
	add_child(level)
