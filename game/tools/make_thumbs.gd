extends Node
# Renders the six level thumbnails for the My Kingdom explorer into res://ui/thumbs/.
# Run: godot --path game res://tools/make_thumbs.tscn

const OUT_DIR := "res://ui/thumbs/"
const SIZE := Vector2i(320, 180)

func _ready() -> void:
	await _run()
	get_tree().quit()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var defs := [
		[1, "res://scenes/places/office.tscn", Vector3(0, 0, 0.5), 21.0],
		[2, "res://scenes/places/village.tscn", Vector3(0.2, 0, 0.6), 23.0],
		[3, "res://scenes/places/gate.tscn", Vector3(0, 0, 0.5), 21.0],
	]
	for d in defs:
		var img: Image = await _render(str(d[1]), d[2], float(d[3]))
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + "level_%d.png" % int(d[0])))
		print("thumb level_%d" % int(d[0]))
	# Levels 4-6 are not built yet: make stylised crops of our own scenes.
	var v: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + "level_2.png"))
	var o: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + "level_1.png"))
	var g: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + "level_3.png"))
	_variant(v, Rect2i(40, 68, 200, 112), Color(1.0, 0.86, 0.62), "level_4.png")
	_variant(o, Rect2i(30, 20, 220, 124), Color(1.0, 0.82, 0.55), "level_5.png")
	_variant(v, Rect2i(150, 14, 170, 96), Color(0.72, 0.66, 0.86), "level_6.png")
	_variant(g, Rect2i(40, 30, 220, 124), Color(0.9, 0.9, 0.9), "level_3b.png")

func _variant(src: Image, crop: Rect2i, tint: Color, out_name: String) -> void:
	var c := src.get_region(crop)
	c.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	for y in SIZE.y:
		for x in SIZE.x:
			var col := c.get_pixel(x, y)
			col = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, 1.0)
			c.set_pixel(x, y, col)
	c.save_png(ProjectSettings.globalize_path(OUT_DIR + out_name))
	print("thumb " + out_name)

func _render(scene_path: String, target: Vector3, cam_size: float) -> Image:
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.use_debanding = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.6, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.95)
	env.ambient_light_energy = 0.26
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.7, 0.85)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.0
	we.environment = env
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -48, 0)
	sun.light_color = Color(1, 0.9, 0.76)
	sun.light_energy = 1.1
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
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	cam.far = 120.0
	cam.rotation_degrees = Vector3(-35, 45, 0)
	view.add_child(cam)
	cam.position = target + cam.transform.basis.z * 30.0
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	view.queue_free()
	await get_tree().process_frame
	return img
