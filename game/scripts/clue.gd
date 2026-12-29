extends Node3D
# A clue: the real object (cart, broken plank, ledger, scroll, seal, clay, pot) with a
# small golden sparkle. The floating name label only shows when the hero is near.

signal used(clue)

const Models = preload("res://scripts/models.gd")
const Strings = preload("res://ui/xp_strings.gd")

var clue_id := ""
var title := ""
var text := ""
var found := false
var model_name := ""
var model_dir := "res://models/"
var model: Node3D = null
var sparkle: CPUParticles3D = null
var light: OmniLight3D = null
var t := 0.0

func _ready() -> void:
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.text = title
		tag.visible = false
	_try_model()
	_add_sparkle()

func _try_model() -> void:
	var m: Node3D = null
	if model_name != "":
		m = Models.load_model(model_name, model_dir)
	if m == null:
		m = _fallback_object(model_name)
	model = m
	add_child(m)
	for part_name in ["Box", "Post"]:
		var part_node := get_node_or_null(part_name) as Node3D
		if part_node != null:
			part_node.visible = false
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		var top := Models.top_of(m)
		tag.position.y = maxf(tag.position.y, top + 0.45)

func _mi(mesh: Mesh, color: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	return mi

func _box(size: Vector3, color: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(bm, color, pos, rot)

func _cyl(rt: float, rb: float, h: float, color: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = 10
	return _mi(cm, color, pos, rot)

func _sph(r: float, h: float, color: Color, pos: Vector3) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 10
	sm.rings = 5
	return _mi(sm, color, pos)

func _fallback_object(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ClueObject"
	var wood := Color(0.45, 0.3, 0.18)
	var dark := Color(0.28, 0.19, 0.11)
	var cream := Color(0.93, 0.86, 0.7)
	var clay := Color(0.72, 0.4, 0.24)
	match name:
		"carts":
			root.add_child(_box(Vector3(0.95, 0.34, 0.58), wood, Vector3(0, 0.5, 0)))
			root.add_child(_box(Vector3(0.8, 0.1, 0.5), dark, Vector3(0, 0.36, 0)))
			root.add_child(_cyl(0.24, 0.24, 0.1, dark, Vector3(-0.5, 0.26, 0), Vector3(0, 0, PI / 2.0)))
			root.add_child(_cyl(0.24, 0.24, 0.1, dark, Vector3(0.5, 0.26, 0), Vector3(0, 0, PI / 2.0)))
			root.add_child(_sph(0.22, 0.4, Color(0.82, 0.72, 0.5), Vector3(-0.2, 0.82, 0)))
			root.add_child(_sph(0.22, 0.4, Color(0.78, 0.68, 0.46), Vector3(0.2, 0.82, 0.05)))
			root.add_child(_box(Vector3(0.08, 0.08, 0.7), wood, Vector3(-0.25, 0.42, 0.6), Vector3(0.25, 0, 0)))
			root.add_child(_box(Vector3(0.08, 0.08, 0.7), wood, Vector3(0.25, 0.42, 0.6), Vector3(0.25, 0, 0)))
		"bridge":
			root.add_child(_box(Vector3(1.1, 0.08, 0.24), wood, Vector3(-0.15, 0.08, 0.1), Vector3(0, 0.2, 0.12)))
			root.add_child(_box(Vector3(0.9, 0.08, 0.22), Color(0.5, 0.34, 0.2), Vector3(0.25, 0.2, -0.2), Vector3(0.1, -0.3, -0.45)))
			root.add_child(_box(Vector3(0.42, 0.08, 0.2), dark, Vector3(-0.55, 0.06, -0.25), Vector3(0, 0.6, 0.05)))
			root.add_child(_box(Vector3(0.12, 0.1, 0.26), dark, Vector3(0.75, 0.06, 0.2), Vector3(0, 0.3, 0)))
		"ledger":
			root.add_child(_box(Vector3(0.6, 0.1, 0.44), Color(0.45, 0.16, 0.12), Vector3(0, 0.07, 0)))
			root.add_child(_box(Vector3(0.54, 0.08, 0.38), cream, Vector3(0.02, 0.13, 0)))
			root.add_child(_box(Vector3(0.06, 0.02, 0.5), Color(0.85, 0.7, 0.3), Vector3(0.1, 0.18, 0.02)))
			root.add_child(_box(Vector3(0.5, 0.02, 0.06), Color(0.3, 0.2, 0.12), Vector3(0, 0.18, -0.1)))
		"slope":
			root.add_child(_box(Vector3(0.85, 0.03, 0.6), cream, Vector3(0, 0.06, 0), Vector3(0, 0.15, 0)))
			root.add_child(_box(Vector3(0.7, 0.02, 0.07), Color(0.25, 0.5, 0.72), Vector3(0, 0.085, 0.08), Vector3(0, 0.15, 0.18)))
			root.add_child(_box(Vector3(0.1, 0.03, 0.1), Color(0.8, 0.3, 0.2), Vector3(0.28, 0.1, -0.1), Vector3(0, 0.15, 0)))
			root.add_child(_cyl(0.09, 0.09, 0.8, Color(0.86, 0.78, 0.6), Vector3(0, 0.12, -0.38), Vector3(0, 0.15, PI / 2.0)))
		"seal":
			root.add_child(_box(Vector3(0.55, 0.03, 0.42), cream, Vector3(0, 0.04, 0), Vector3(0, 0.2, 0)))
			root.add_child(_cyl(0.13, 0.14, 0.06, Color(0.72, 0.14, 0.12), Vector3(0.05, 0.09, 0.02)))
			root.add_child(_cyl(0.05, 0.06, 0.12, Color(0.6, 0.1, 0.1), Vector3(0.05, 0.17, 0.02)))
			root.add_child(_box(Vector3(0.3, 0.02, 0.05), Color(0.72, 0.14, 0.12), Vector3(-0.2, 0.06, -0.12), Vector3(0, 0.5, 0)))
		"crack":
			root.add_child(_box(Vector3(0.85, 0.28, 0.55), Color(0.56, 0.54, 0.5), Vector3(0, 0.14, 0)))
			root.add_child(_box(Vector3(0.07, 0.3, 0.56), Color(0.16, 0.22, 0.26), Vector3(0.05, 0.15, 0), Vector3(0, 0, 0.12)))
			root.add_child(_cyl(0.22, 0.22, 0.02, Color(0.3, 0.5, 0.58), Vector3(0.1, 0.02, 0.42)))
		"clay":
			root.add_child(_sph(0.36, 0.55, clay, Vector3(0, 0.24, 0)))
			root.add_child(_sph(0.24, 0.38, clay.lightened(0.08), Vector3(0.32, 0.16, 0.12)))
			root.add_child(_sph(0.2, 0.32, clay.darkened(0.08), Vector3(-0.28, 0.14, -0.1)))
		"pot":
			root.add_child(_cyl(0.26, 0.18, 0.55, clay, Vector3(0, 0.28, 0)))
			root.add_child(_cyl(0.31, 0.26, 0.1, clay.darkened(0.15), Vector3(0, 0.58, 0)))
		_:
			root.add_child(_box(Vector3(0.5, 0.4, 0.5), wood, Vector3(0, 0.2, 0)))
			root.add_child(_box(Vector3(0.56, 0.06, 0.56), dark, Vector3(0, 0.42, 0)))
	return root

func _add_sparkle() -> void:
	sparkle = CPUParticles3D.new()
	sparkle.name = "Sparkle"
	sparkle.amount = 10
	sparkle.lifetime = 1.8
	sparkle.preprocess = 1.0
	sparkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkle.emission_sphere_radius = 0.32
	sparkle.position = Vector3(0, 0.75, 0)
	sparkle.direction = Vector3(0, 1, 0)
	sparkle.spread = 35.0
	sparkle.gravity = Vector3(0, 0.12, 0)
	sparkle.initial_velocity_min = 0.04
	sparkle.initial_velocity_max = 0.14
	sparkle.scale_amount_min = 0.5
	sparkle.scale_amount_max = 1.0
	sparkle.color = Color(1.0, 0.86, 0.42, 0.95)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.075, 0.075)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 0.86, 0.42, 0.95)
	quad.material = mat
	sparkle.mesh = quad
	add_child(sparkle)
	light = OmniLight3D.new()
	light.name = "SparkLight"
	light.position = Vector3(0, 0.9, 0)
	light.light_color = Color(1.0, 0.82, 0.45)
	light.light_energy = 0.4
	light.omni_range = 1.8
	light.shadow_enabled = false
	add_child(light)

func _process(delta: float) -> void:
	if found or light == null:
		return
	t += delta
	light.light_energy = 0.32 + 0.12 * sin(t * 2.6)

func set_near(on: bool) -> void:
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.visible = on and not found

func can_use() -> bool:
	return not found

func prompt() -> String:
	return Strings.Tf("read_clue", [title])

func interact() -> void:
	used.emit(self)

func mark_found() -> void:
	found = true
	if sparkle != null:
		sparkle.emitting = false
	if light != null:
		light.visible = false
	var tag := get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.visible = false
	if model != null:
		for child in model.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).transparency = 0.35
