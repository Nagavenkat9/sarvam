extends Node
# Loads the VeerOS boot screen first. Boot leads to the desktop, the desktop to
# My Kingdom (the level explorer), and the explorer to a level.

func _ready() -> void:
	get_tree().call_deferred("change_scene_to_file", "res://scenes/boot.tscn")
