extends Control
# Tall photo frame for the talk screen: live smooth 3D close-up of the character
# from the waist up, standing in front of a simple lit backdrop from the place.

const Models = preload("res://scripts/models.gd")

const VIEW_SIZE := Vector2i(324, 600)
const FALLBACK_COLORS := {
	"merchant": Color(0.55, 0.2, 0.18),
	"old_woman": Color(0.9, 0.88, 0.82),
	"minister": Color(0.3, 0.25, 0.55),
	"foreman": Color(0.7, 0.4, 0.22),
	"builder": Color(0.45, 0.5, 0.58),
	"old_man": Color(0.82, 0.76, 0.62),
	"clerk": Color(0.3, 0.45, 0.6),
}
const MOOD_BG := {
	"calm": Color("#B9D8F2"),
	"happy": Color("#F6E2B0"),
	"angry": Color("#E8B29E"),
	"sad": Color("#9FB4D4"),
	"thinking": Color("#D8D2C0"),
}
const MOOD_LIGHT := {
	"calm": Color(1.0, 0.94, 0.84),
	"happy": Color(1.0, 0.96, 0.78),
	"angry": Color(1.0, 0.78, 0.66),
	"sad": Color(0.78, 0.86, 1.0),
	"thinking": Color(1.0, 0.92, 0.78),
}
const MOOD_WALL := {
	"calm": Color("#BFA57C"),
	"happy": Color("#C8AE7C"),
	"angry": Color("#BC9A80"),
	"sad": Color("#9FA9BC"),
	"thinking": Color("#B8AE98"),
}

var view: SubViewport
var screen: TextureRect
var cam: Camera3D
var env: Environment
var light: DirectionalLight3D
var wall_mat: StandardMaterial3D
var holder: Node3D
var model: Node3D = null
var model_name := ""
var mood := "calm"
var t := 0.0
var base_y := 0.0
var top := 1.7

func _ready() -> void:
	custom_minimum_size = Vector2(300, 480)
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	view = SubViewport.new()
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.use_debanding = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)

	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MOOD_BG["calm"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.8)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	we.environment = env
	view.add_child(we)

	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32, 26, 0)
	light.light_color = MOOD_LIGHT["calm"]
	light.light_energy = 0.75
	light.shadow_enabled = true
	light.shadow_blur = 2.0
	view.add_child(light)
	var fill := OmniLight3D.new()
	fill.position = Vector3(1.6, 2.2, 2.2)
	fill.light_color = Color(1.0, 0.92, 0.82)
	fill.light_energy = 0.22
	fill.omni_range = 7.0
	fill.shadow_enabled = false
	view.add_child(fill)

	_build_backdrop()

	cam = Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.05
	cam.far = 40.0
	view.add_child(cam)
	holder = Node3D.new()
	view.add_child(holder)

	screen = TextureRect.new()
	screen.texture = view.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.offset_left = 8
	screen.offset_top = 8
	screen.offset_right = -8
	screen.offset_bottom = -8
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)

func _mesh_box(size: Vector3, color: Color, pos: Vector3, rough := 0.95) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mi.material_override = mat
	mi.position = pos
	view.add_child(mi)
	return mi

func _build_backdrop() -> void:
	# Ground, lime-wash wall, wooden beam, shuttered window, pot and a hanging cloth.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#A67F4C")
	gm.roughness = 1.0
	ground.material_override = gm
	view.add_child(ground)

	var wall := _mesh_box(Vector3(8.0, 6.0, 0.2), MOOD_WALL["calm"], Vector3(0, 2.4, -1.8))
	wall_mat = wall.material_override as StandardMaterial3D
	_mesh_box(Vector3(8.0, 0.26, 0.3), Color("#6B3F1E"), Vector3(0, 3.05, -1.62))
	_mesh_box(Vector3(1.15, 1.3, 0.1), Color("#2A2A78"), Vector3(-1.12, 2.05, -1.66))
	_mesh_box(Vector3(1.28, 0.09, 0.14), Color("#E0B040"), Vector3(-1.12, 2.05, -1.62))
	_mesh_box(Vector3(0.09, 1.4, 0.14), Color("#E0B040"), Vector3(-1.12, 2.05, -1.62))
	_mesh_box(Vector3(0.55, 1.25, 0.06), Color("#E0A21E"), Vector3(1.12, 2.35, -1.64))
	_mesh_box(Vector3(0.55, 0.12, 0.08), Color("#B85A2E"), Vector3(1.12, 3.0, -1.64))
	var pot := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.24
	cyl.bottom_radius = 0.17
	cyl.height = 0.55
	cyl.radial_segments = 14
	pot.mesh = cyl
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("#B85A2E")
	pmat.roughness = 0.9
	pot.material_override = pmat
	pot.position = Vector3(1.12, 0.28, -1.2)
	view.add_child(pot)
	var rim := MeshInstance3D.new()
	var cyl2 := CylinderMesh.new()
	cyl2.top_radius = 0.28
	cyl2.bottom_radius = 0.25
	cyl2.height = 0.1
	cyl2.radial_segments = 14
	rim.mesh = cyl2
	rim.material_override = pmat
	rim.position = Vector3(1.12, 0.56, -1.2)
	view.add_child(rim)

func _draw() -> void:
	# White photo frame with a thin blue-grey border and an inner shadow line.
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#FFFFFF"))
	draw_rect(Rect2(0.5, 0.5, size.x - 1.0, size.y - 1.0), Color("#7F9DB9"), false, 1.0)
	draw_rect(Rect2(6.5, 6.5, size.x - 13.0, size.y - 13.0), Color("#B8C4D4"), false, 1.0)
	draw_rect(Rect2(8, 8, size.x - 16.0, 2), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(8, 8, 2, size.y - 16.0), Color(0, 0, 0, 0.16))

func set_character(name: String, mood_name: String) -> void:
	if name != model_name:
		model_name = name
		if model != null:
			model.queue_free()
			model = null
		model = Models.load_model(name)
		if model == null:
			model = _fallback(name)
		holder.add_child(model)
		top = Models.top_of(model)
		if top <= 0.1:
			top = 1.7
		base_y = model.position.y
		cam.fov = 32.0
		cam.position = Vector3(0, top * 0.88, top * 1.55 + 0.6)
		cam.look_at(Vector3(0, top * 0.70, 0), Vector3.UP)
	set_mood(mood_name)

func _fallback(name: String) -> Node3D:
	var col: Color = FALLBACK_COLORS.get(name, Color(0.62, 0.52, 0.42))
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 1.3, 0.5)
	body.mesh = box
	body.position = Vector3(0, 0.65, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 1.0
	body.material_override = mat
	root.add_child(body)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.5, 0.5, 0.5)
	head.mesh = hb
	head.position = Vector3(0, 1.55, 0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = col.lightened(0.2)
	hmat.roughness = 1.0
	head.material_override = hmat
	root.add_child(head)
	return root

func set_mood(mood_name: String) -> void:
	mood = mood_name if MOOD_BG.has(mood_name) else "calm"
	if env != null:
		env.background_color = MOOD_BG[mood]
	if light != null:
		light.light_color = MOOD_LIGHT[mood]
	if wall_mat != null:
		wall_mat.albedo_color = MOOD_WALL[mood]

func _process(delta: float) -> void:
	if model == null or not is_visible_in_tree():
		return
	t += delta
	var want_rot := Vector3.ZERO
	var want_y := base_y + sin(t * 2.0) * 0.01
	var want_scale := Vector3(1.0, 1.0 + sin(t * 2.0) * 0.012, 1.0)
	match mood:
		"happy":
			want_y = base_y + absf(sin(t * 5.0)) * 0.06
			want_rot.z = sin(t * 5.0) * 0.04
		"angry":
			want_rot.x = 0.1
			want_rot.z = sin(t * 22.0) * 0.055
		"sad":
			want_rot.x = 0.2
			want_y = base_y - 0.03
		"thinking":
			want_rot.x = 0.05
			want_rot.z = 0.07 + sin(t * 2.0) * 0.02
		_:
			want_rot.z = sin(t * 1.2) * 0.025
			want_rot.x = 0.02 + sin(t * 1.2) * 0.015
	model.position.y = lerpf(model.position.y, want_y, minf(1.0, delta * 10.0))
	model.rotation = model.rotation.lerp(want_rot, minf(1.0, delta * 8.0))
	model.scale = model.scale.lerp(want_scale, minf(1.0, delta * 8.0))
