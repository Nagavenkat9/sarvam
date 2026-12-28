extends Control
# VeerOS boot screen: two seconds of black with our cracked clay pot logo and
# three moving blue blocks. Any key or click skips.

const Kit = preload("res://ui/xp_kit.gd")
const DURATION := 2.0

var t := 0.0
var done := false
var logo: Control
var brand: Label
var sub: Label
var status: Label
var hint: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)

	logo = Kit.pot_logo(112.0)
	logo.position = Vector2(640 - 56, 208)
	logo.size = Vector2(112, 112)
	add_child(logo)

	brand = Kit.label("VeerOS", 40, Color("#4FA8FF"), true)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.position = Vector2(340, 330)
	brand.size = Vector2(600, 50)
	add_child(brand)

	sub = Kit.label("WHO BROKE YOU", 16, Color("#DCE9FF"), true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(340, 382)
	sub.size = Vector2(600, 24)
	add_child(sub)

	status = Kit.label(Kit.T("boot_starting"), 13, Color("#8FA8C8"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.position = Vector2(340, 418)
	status.size = Vector2(600, 20)
	add_child(status)

	hint = Kit.label(Kit.T("boot_skip"), 12, Color("#5A6E8A"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(340, 668)
	hint.size = Vector2(600, 18)
	add_child(hint)

	Sound.play_sfx("startup", -4.0)

func _process(delta: float) -> void:
	if done:
		return
	t += delta
	queue_redraw()
	if t >= DURATION:
		_finish()

func _draw() -> void:
	# Three glossy blue blocks sliding across a dark track.
	var track_w := 360.0
	var track_x := (size.x - track_w) * 0.5
	var track_y := 540.0
	draw_rect(Rect2(track_x, track_y, track_w, 16), Color("#0A1630"))
	draw_rect(Rect2(track_x, track_y, track_w, 16), Color("#1E3A6E"), false, 1.0)
	var speeds := [150.0, 210.0, 120.0]
	var offsets := [0.0, 140.0, 250.0]
	for i in 3:
		var span := track_w - 26.0
		var x := track_x + 4.0 + fposmod(t * speeds[i] + offsets[i], span)
		var r := Rect2(x, track_y + 2.0, 22.0, 12.0)
		draw_rect(r, Color("#1E5FC4"))
		draw_rect(Rect2(x, track_y + 2.0, 22.0, 6.0), Color("#7CC4FF"))
		draw_rect(Rect2(x, track_y + 2.0, 22.0, 2.0), Color("#D8F0FF"))
		draw_rect(r, Color("#0E3A86"), false, 1.0)

func _input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		_finish()
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		_finish()

func _finish() -> void:
	if done:
		return
	done = true
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
