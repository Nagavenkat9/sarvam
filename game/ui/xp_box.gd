extends Control
# Shader-drawn rounded gradient box used by the VeerOS kit (game/ui/xp_kit.gd).

const SHADER_PATH := "res://ui/xp_box.gdshader"
static var _shader: Shader = null

var mat: ShaderMaterial
var _props := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = load(SHADER_PATH)
	mat = ShaderMaterial.new()
	mat.shader = _shader
	material = mat
	set_process(false)

func _ready() -> void:
	_apply()
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)

func _on_resized() -> void:
	mat.set_shader_parameter("box_size", size)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

func set_props(p: Dictionary) -> void:
	_props = p.duplicate()
	_apply()

func set_prop(key: String, value) -> void:
	_props[key] = value
	mat.set_shader_parameter(key, value)

func _apply() -> void:
	mat.set_shader_parameter("box_size", size)
	for k in _props:
		mat.set_shader_parameter(k, _props[k])
	queue_redraw()
