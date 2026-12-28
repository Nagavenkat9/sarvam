extends Node3D
# A clue. Shows res://models/<model_name>.glb when it exists, else the grey box.
# Emits `used` when the hero presses E.

signal used(clue)

const Models = preload("res://scripts/models.gd")

var clue_id := ""
var title := ""
var text := ""
var found := false
var model_name := ""
var model_dir := "res://models/"
var model: Node3D = null

func _ready() -> void:
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.text = title
	_try_model()

func _try_model() -> void:
	if model_name == "":
		return
	var m := Models.load_model(model_name, model_dir)
	if m == null:
		return
	model = m
	add_child(m)
	for part_name in ["Box", "Post"]:
		var part_node := get_node_or_null(part_name) as Node3D
		if part_node != null:
			part_node.visible = false
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		var top := Models.top_of(m)
		if top > 0.0:
			tag.position.y = maxf(tag.position.y, top + 0.4)

func can_use() -> bool:
	return not found

func prompt() -> String:
	return "Read clue: " + title

func interact() -> void:
	used.emit(self)

func mark_found() -> void:
	found = true
	if model != null:
		# Dim the model so it reads as already seen.
		for child in model.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).transparency = 0.4
		return
	# Dim the box so it reads as already seen.
	var box := get_node_or_null("Box") as MeshInstance3D
	if box != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.28, 0.28, 0.3)
		mat.roughness = 1.0
		box.material_override = mat
