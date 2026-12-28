extends Node3D
# A clue. Shows res://models/<model_name>.glb when it exists, else a warm clue box.
# A soft pulsing glow helps new players notice it.

signal used(clue)

const Models = preload("res://scripts/models.gd")

var clue_id := ""
var title := ""
var text := ""
var found := false
var model_name := ""
var model_dir := "res://models/"
var model: Node3D = null
var glow: MeshInstance3D = null
var glow_mat: StandardMaterial3D = null
var light: OmniLight3D = null
var t := 0.0

func _ready() -> void:
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.text = title
	_try_model()
	_add_glow()

func _try_model() -> void:
	if model_name == "":
		_tint_fallback()
		return
	var m := Models.load_model(model_name, model_dir)
	if m == null and model_name == "pot":
		m = _pot_model()
	elif m == null and model_name == "clay":
		m = _clay_model()
	if m == null:
		_tint_fallback()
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

func _pot_model() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.26
	cm.bottom_radius = 0.18
	cm.height = 0.55
	cm.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.38, 0.22)
	mat.roughness = 0.9
	cm.material = mat
	body.mesh = cm
	body.position.y = 0.28
	root.add_child(body)
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.31
	rm.bottom_radius = 0.26
	rm.height = 0.1
	rm.radial_segments = 12
	rm.material = mat
	rim.mesh = rm
	rim.position.y = 0.58
	root.add_child(rim)
	return root

func _clay_model() -> Node3D:
	var root := Node3D.new()
	var lump := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.6
	sm.radial_segments = 10
	sm.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.66, 0.42, 0.26)
	mat.roughness = 1.0
	sm.material = mat
	lump.mesh = sm
	lump.position.y = 0.26
	root.add_child(lump)
	return root

func _tint_fallback() -> void:
	var post := get_node_or_null("Post") as MeshInstance3D
	if post != null:
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.42, 0.27, 0.15)
		wood.roughness = 1.0
		post.material_override = wood
	var box := get_node_or_null("Box") as MeshInstance3D
	if box != null:
		var paper := StandardMaterial3D.new()
		paper.albedo_color = Color(0.96, 0.82, 0.5)
		paper.roughness = 0.9
		paper.emission_enabled = true
		paper.emission = Color(0.35, 0.24, 0.08)
		paper.emission_energy_multiplier = 0.6
		box.material_override = paper

func _add_glow() -> void:
	glow_mat = StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.albedo_color = Color(1.0, 0.82, 0.4, 0.22)
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := SphereMesh.new()
	mesh.radius = 0.55
	mesh.height = 1.1
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = glow_mat
	glow = MeshInstance3D.new()
	glow.name = "Glow"
	glow.mesh = mesh
	glow.position = Vector3(0, 0.95, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	light = OmniLight3D.new()
	light.name = "GlowLight"
	light.position = Vector3(0, 1.1, 0)
	light.light_color = Color(1.0, 0.8, 0.45)
	light.light_energy = 1.1
	light.omni_range = 3.2
	light.shadow_enabled = false
	add_child(light)

func _process(delta: float) -> void:
	if found or glow == null:
		return
	t += delta
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	glow.scale = Vector3.ONE * (0.92 + 0.16 * pulse)
	glow_mat.albedo_color.a = 0.16 + 0.12 * pulse
	light.light_energy = 0.9 + 0.5 * pulse

func can_use() -> bool:
	return not found

func prompt() -> String:
	return "Read clue: " + title

func interact() -> void:
	used.emit(self)

func mark_found() -> void:
	found = true
	if glow != null:
		glow.visible = false
	if light != null:
		light.visible = false
	if model != null:
		for child in model.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).transparency = 0.4
		return
	var box := get_node_or_null("Box") as MeshInstance3D
	if box != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.42, 0.36, 0.28)
		mat.roughness = 1.0
		box.material_override = mat
