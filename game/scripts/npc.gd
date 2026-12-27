extends Node3D
# A grey-box person. Emits `used` when the hero presses E.

signal used(npc)

var npc_id := ""
var part := "main"   # "main" or "flip"
var display_name := ""
var greet := ""

func _ready() -> void:
	var tag := get_node_or_null("Name") as Label3D
	if tag != null:
		tag.text = display_name

func can_use() -> bool:
	return true

func prompt() -> String:
	return "Talk to " + display_name

func interact() -> void:
	used.emit(self)
