extends Node3D
# A person. Shows res://models/<model_name>.glb when it exists, else the grey box.
# Emits `used` when the hero presses E.

signal used(npc)

const Models = preload("res://scripts/models.gd")

var npc_id := ""
var part := "main"   # "main" or "flip"
var display_name := ""
var greet := ""
var model_name := ""
var model_dir := "res://models/"
var model: Node3D = null

func _ready() -> void:
	var tag := get_node_or_null("Name") as Label3D
	if tag != null:
		tag.text = display_name
	_try_model()

func _try_model() -> void:
	if model_name == "":
		return
	var m := Models.load_model(model_name, model_dir)
	if m == null:
		return
	model = m
	add_child(m)
	for part_name in ["Body", "Head"]:
		var part_node := get_node_or_null(part_name) as Node3D
		if part_node != null:
			part_node.visible = false
	var tag := get_node_or_null("Name") as Label3D
	if tag != null:
		var top := Models.top_of(m)
		if top > 0.0:
			tag.position.y = maxf(tag.position.y, top + 0.45)

func can_use() -> bool:
	return true

func prompt() -> String:
	return "Talk to " + display_name

func interact() -> void:
	used.emit(self)
