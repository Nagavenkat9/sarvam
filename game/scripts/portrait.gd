extends Control
# Live pixelated close-up of a character model inside a white photo frame for the talk screen.

const Models = preload("res://scripts/models.gd")

const VIEW_SIZE := Vector2i(180, 210)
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
	"calm": Color(0.3, 0.22, 0.14),
	"happy": Color(0.38, 0.33, 0.15),
	"angry": Color(0.42, 0.16, 0.1),
	"sad": Color(0.18, 0.22, 0.32),
	"thinking": Color(0.33, 0.26, 0.13),
}
const MOOD_LIGHT := {
	"calm": Color(1.0, 0.86, 0.68),
	"happy": Color(1.0, 0.93, 0.62),
	"angry": Color(1.0, 0.6, 0.45),
	"sad": Color(0.7, 0.8, 1.0),
	"thinking": Color(1.0, 0.84, 0.55),
}

var view: SubViewport
var screen: TextureRect
var cam: Camera3D
var env: Environment
var light: DirectionalLight3D
var holder: Node3D
var model: Node3D = null
var model_name := ""
var mood := "calm"
var t := 0.0
var base_y := 0.0
var top := 1.7

func _ready() -> void:
	custom_minimum_size = Vector2(132, 150)
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	view = SubViewport.new()
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.use_debanding = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)

	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MOOD_BG["calm"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.86, 0.72)
	env.ambient_light_energy = 0.75
	we.environment = env
	view.add_child(we)

	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 28, 0)
	light.light_color = MOOD_LIGHT["calm"]
	light.light_energy = 1.25
	view.add_child(light)

	cam = Camera3D.new()
	cam.fov = 32.0
	view.add_child(cam)
	holder = Node3D.new()
	view.add_child(holder)

	screen = TextureRect.new()
	screen.texture = view.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.offset_left = 6
	screen.offset_top = 6
	screen.offset_right = -6
	screen.offset_bottom = -6
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)

func _draw() -> void:
	# White photo frame with a thin blue-grey border and an inner shadow line.
	draw_rect(Rect2(0, 0, size.x, size.y), Color("#FFFFFF"))
	draw_rect(Rect2(0.5, 0.5, size.x - 1.0, size.y - 1.0), Color("#7F9DB9"), false, 1.0)
	draw_rect(Rect2(4.5, 4.5, size.x - 9.0, size.y - 9.0), Color("#B8C4D4"), false, 1.0)
	draw_rect(Rect2(6, 6, size.x - 12.0, 2), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(6, 6, 2, size.y - 12.0), Color(0, 0, 0, 0.16))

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
		cam.fov = 30.0
		cam.position = Vector3(0, top * 0.84, top * 1.05 + 0.45)
		cam.look_at(Vector3(0, top * 0.66, 0), Vector3.UP)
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
