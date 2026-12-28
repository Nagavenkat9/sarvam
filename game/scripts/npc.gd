extends Node3D
# A person. Shows res://models/<model_name>.glb when it exists, else a coloured box.
# Gives the model life in code: breath, talk lean and a quick turn to the hero.

signal used(npc)

const Models = preload("res://scripts/models.gd")
const FALLBACK_COLORS := {
	"merchant": Color(0.55, 0.2, 0.18),
	"old_woman": Color(0.9, 0.88, 0.82),
	"minister": Color(0.3, 0.25, 0.55),
	"foreman": Color(0.7, 0.4, 0.22),
	"builder": Color(0.45, 0.5, 0.58),
	"old_man": Color(0.82, 0.76, 0.62),
	"clerk": Color(0.3, 0.45, 0.6),
}

var npc_id := ""
var part := "main"   # "main" or "flip"
var display_name := ""
var greet := ""
var model_name := ""
var model_dir := "res://models/"
var model: Node3D = null
var body: Node3D = null
var head: Node3D = null
var body_y := 0.0
var head_y := 0.0
var model_y := 0.0
var t := 0.0
var talking := false
var turn_target := NAN

func _ready() -> void:
	var tag := get_node_or_null("Name") as Label3D
	if tag != null:
		tag.text = display_name
		tag.visible = false
	body = get_node_or_null("Body") as Node3D
	head = get_node_or_null("Head") as Node3D
	if body != null:
		body_y = body.position.y
	if head != null:
		head_y = head.position.y
	_try_model()

func _try_model() -> void:
	if model_name == "":
		_tint_fallback()
		return
	var m := Models.load_model(model_name, model_dir)
	if m == null:
		_tint_fallback()
		return
	model = m
	add_child(m)
	model_y = model.position.y
	if body != null:
		body.visible = false
	if head != null:
		head.visible = false
	var tag := get_node_or_null("Name") as Label3D
	if tag != null:
		var top := Models.top_of(m)
		if top > 0.0:
			tag.position.y = maxf(tag.position.y, top + 0.45)

func _tint_fallback() -> void:
	var col: Color = FALLBACK_COLORS.get(model_name, Color(0.62, 0.52, 0.42))
	for node in [body, head]:
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col if node == body else col.lightened(0.18)
			mat.roughness = 1.0
			mi.material_override = mat

func turn_to(pos: Vector3) -> void:
	var dx := pos.x - global_position.x
	var dz := pos.z - global_position.z
	if absf(dx) + absf(dz) > 0.01:
		turn_target = atan2(dx, dz)

func set_talking(on: bool) -> void:
	talking = on

func set_near(on: bool) -> void:
	var tag := get_node_or_null("Name") as Label3D
	if tag != null:
		tag.visible = on

func _process(delta: float) -> void:
	t += delta
	if not is_nan(turn_target):
		rotation.y = lerp_angle(rotation.y, turn_target, minf(1.0, delta * 10.0))
		if absf(angle_difference(rotation.y, turn_target)) < 0.02:
			turn_target = NAN
	var breath := sin(t * 2.0) * 0.012
	var lean := 0.0
	if talking:
		lean = 0.09 + sin(t * 6.0) * 0.03
	if model != null:
		model.position.y = model_y + sin(t * 2.0) * 0.008
		model.scale = Vector3(1.0, 1.0 + breath, 1.0)
		model.rotation.x = lerpf(model.rotation.x, lean, minf(1.0, delta * 8.0))
	elif body != null and head != null:
		body.position.y = body_y + sin(t * 2.0) * 0.008
		head.position.y = head_y + sin(t * 2.0) * 0.012
		body.rotation.x = lerpf(body.rotation.x, lean, minf(1.0, delta * 8.0))
		head.rotation.x = lerpf(head.rotation.x, lean, minf(1.0, delta * 8.0))

func can_use() -> bool:
	return true

func prompt() -> String:
	return "Talk to " + display_name

func interact() -> void:
	used.emit(self)
