extends Node3D
# A grey box the player can read. Emits `used` when the hero presses E.

signal used(clue)

var clue_id := ""
var title := ""
var text := ""
var found := false

func _ready() -> void:
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.text = title

func can_use() -> bool:
	return not found

func prompt() -> String:
	return "Read clue: " + title

func interact() -> void:
	used.emit(self)

func mark_found() -> void:
	found = true
	# Dim the box so it reads as already seen.
	var box := get_node_or_null("Box") as MeshInstance3D
	if box != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.28, 0.28, 0.3)
		mat.roughness = 1.0
		box.material_override = mat
