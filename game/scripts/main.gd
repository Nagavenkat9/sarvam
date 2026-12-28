extends Node
# Loads the main menu first. The menu leads to the map, and the map to a level.

func _ready() -> void:
	get_tree().call_deferred("change_scene_to_file", "res://scenes/menu.tscn")
