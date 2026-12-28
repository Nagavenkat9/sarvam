extends RefCounted
# VeerOS desktop wallpaper: a calm low morning view of our own 3D village with
# sky and hills, the banyan and the merchant's house on the right, and open sky
# and fields on the left behind the desktop icons.

const VIEW_SIZE := Vector2i(960, 540)

static func build(parent: Control) -> Dictionary:
	var view := SubViewport.new()
	view.name = "WallpaperView"
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.use_debanding = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(view)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#8FC4F0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.82, 0.96)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.86, 0.95)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	we.environment = env
	view.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26, -58, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.light_angular_distance = 2.0
	sun.shadow_opacity = 0.7
	sun.directional_shadow_max_distance = 90.0
	view.add_child(sun)

	var village: Node3D = preload("res://scenes/places/village.tscn").instantiate()
	view.add_child(village)
	for lbl in village.find_children("*", "Label3D", true, false):
		(lbl as Label3D).visible = false

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 180.0
	view.add_child(cam)
	update_cam(cam, 0.0)

	var screen := TextureRect.new()
	screen.name = "Wallpaper"
	screen.texture = view.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(screen)
	return {"view": view, "cam": cam, "screen": screen}

static func update_cam(cam: Camera3D, time: float) -> void:
	if cam == null:
		return
	var dx := sin(time * 0.06) * 0.6
	var dy := sin(time * 0.045 + 1.0) * 0.12
	cam.position = Vector3(28.0 + dx, 7.5 + dy, 30.0)
	cam.look_at(Vector3(-18.0 + dx * 0.4, 4.2, -8.0), Vector3.UP)
