extends Node
# Renders the six level thumbnails (420x260, close shots with people) and the tall
# sunset welcome picture (400x600) into res://ui/thumbs/.
# Run: godot --path game res://tools/make_thumbs.tscn

const Models = preload("res://scripts/models.gd")
const OUT_DIR := "res://ui/thumbs/"
const THUMB := Vector2i(420, 260)

func _ready() -> void:
	await _run()
	get_tree().quit()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Level 1: the minister in the court office.
	var img1: Image = await _render("res://scenes/places/office.tscn", THUMB,
		Vector3(2.8, 2.6, 5.0), Vector3(-3.6, 2.1, -1.0), 40.0, _day_env(),
		[["minister", Vector3(-1.5, 0, -1.8), 0.1], ["clerk", Vector3(-4.4, 0, -0.6), 0.4]], Color(1, 1, 1))
	img1.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_1.png"))
	# Level 2: Dhanraj at the grain store.
	var img2: Image = await _render("res://scenes/places/village.tscn", THUMB,
		Vector3(6.8, 2.5, 9.2), Vector3(0.2, 2.0, 3.0), 40.0, _day_env(),
		[["merchant", Vector3(-1.5, 0, 4.3), 0.0], ["hero", Vector3(-4.6, 0, 5.8), 0.35]], Color(1, 1, 1))
	img2.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_2.png"))
	# Level 3: the two builders at the canal gate.
	var img3: Image = await _render("res://scenes/places/gate.tscn", THUMB,
		Vector3(3.1, 2.6, 3.5), Vector3(-2.4, 2.0, -2.0), 40.0, _day_env(),
		[["builder", Vector3(-1.5, 0, -2.8), 0.1], ["old_man", Vector3(1.2, 0, -2.4), -0.3]], Color(1, 1, 1))
	img3.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_3.png"))
	# Level 4: river ghat at golden hour (not built yet).
	var img4: Image = await _render("res://scenes/places/village.tscn", THUMB,
		Vector3(17.0, 2.4, 10.5), Vector3(6.5, 1.2, 6.5), 40.0, _day_env(), [], Color(1.0, 0.86, 0.62))
	img4.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_4.png"))
	# Level 5: the king's hall (office at golden hour).
	var img5: Image = await _render("res://scenes/places/office.tscn", THUMB,
		Vector3(-1.4, 2.6, 5.6), Vector3(-6.5, 2.2, 0.5), 40.0, _day_env(),
		[["minister", Vector3(-4.6, 0, -3.0), 0.1], ["clerk", Vector3(-7.4, 0, -3.0), -0.1]], Color(1.0, 0.84, 0.58))
	img5.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_5.png"))
	# Level 6: the healer's hut at dusk.
	var img6: Image = await _render("res://scenes/places/village.tscn", THUMB,
		Vector3(3.1, 2.4, -5.4), Vector3(-3.0, 1.9, -11.5), 40.0, _day_env(),
		[["old_woman", Vector3(6.0, 0, -8.6), 0.1]], Color(0.74, 0.68, 0.9))
	img6.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_6.png"))
	# Welcome picture: tall sunset view of the village.
	var wel: Image = await _render("res://scenes/places/village.tscn", Vector2i(400, 600),
		Vector3(-9.0, 3.6, 21.0), Vector3(0.5, 3.2, -4.0), 44.0, _sunset_env(), [], Color(1, 1, 1))
	wel.save_png(ProjectSettings.globalize_path(OUT_DIR + "welcome.png"))
	print("thumbs done")

func _day_env() -> Dictionary:
	return {
		"bg": Color(0.45, 0.6, 0.8), "ambient": Color(0.62, 0.72, 0.95), "ambient_e": 0.3,
		"sun_rot": Vector3(-32, -48, 0), "sun_col": Color(1, 0.9, 0.76), "sun_e": 1.1,
		"fog": Color(0.6, 0.7, 0.85), "fog_d": 0.0012, "sky": false,
	}

func _sunset_env() -> Dictionary:
	return {
		"bg": Color("#F2A46A"), "ambient": Color(0.82, 0.58, 0.62), "ambient_e": 0.5,
		"sun_rot": Vector3(-12, -68, 0), "sun_col": Color(1.0, 0.62, 0.36), "sun_e": 0.95,
		"fog": Color(0.96, 0.66, 0.5), "fog_d": 0.004, "sky": true,
	}

func _render(scene_path: String, size: Vector2i, cam_pos: Vector3, look: Vector3, fov: float, e: Dictionary, people: Array, tint: Color) -> Image:
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.use_debanding = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = e.bg
	if bool(e.get("sky", false)):
		var sky := Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color("#4E5FA8")
		sm.sky_horizon_color = Color("#F6B26B")
		sm.sky_curve = 0.12
		sm.ground_bottom_color = Color("#5A3A2A")
		sm.ground_horizon_color = Color("#F2A46A")
		sm.sun_angle_max = 8.0
		sky.sky_material = sm
		env.sky = sky
		env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = e.ambient
	env.ambient_light_energy = float(e.ambient_e)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = e.fog
	env.fog_density = float(e.fog_d)
	env.fog_sky_affect = 0.0
	we.environment = env
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = e.sun_rot
	sun.light_color = e.sun_col
	sun.light_energy = float(e.sun_e)
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.light_angular_distance = 2.0
	sun.shadow_opacity = 0.75
	sun.directional_shadow_max_distance = 80.0
	view.add_child(sun)
	var world: Node3D = load(scene_path).instantiate()
	view.add_child(world)
	for lbl in world.find_children("*", "Label3D", true, false):
		(lbl as Label3D).visible = false
	for p in people:
		var m: Node3D = Models.load_model(str(p[0]))
		if m != null:
			view.add_child(m)
			m.position = world.transform * (p[1] as Vector3)
			m.rotation.y = float(p[2])
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.near = 0.1
	cam.far = 160.0
	view.add_child(cam)
	cam.position = cam_pos
	cam.look_at(look, Vector3.UP)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	if tint != Color(1, 1, 1):
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, 1.0))
	view.queue_free()
	await get_tree().process_frame
	return img
