extends Node3D
# Level 1: records office yard with a desk, map table, scroll shelves and a trench.
# Real .glb models are used when present; neat coloured boxes stay as fallback.

const Models = preload("res://scripts/models.gd")
const Decor = preload("res://scripts/decor.gd")

const EARTH := Color(0.56, 0.44, 0.3)
const EARTH_DARK := Color(0.48, 0.37, 0.25)
const EARTH_LIGHT := Color(0.62, 0.5, 0.35)
const EARTH_RED := Color(0.52, 0.4, 0.27)
const PATH := Color(0.72, 0.62, 0.46)
const WOOD := Color(0.45, 0.3, 0.18)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const WALL := Color(0.82, 0.62, 0.42)
const ROOF := Color(0.7, 0.34, 0.2)
const CREAM := Color(0.94, 0.88, 0.74)
const STONE := Color(0.6, 0.57, 0.5)
const DARK := Color(0.2, 0.14, 0.1)
const TRENCH := Color(0.32, 0.22, 0.14)

var model_dir := "res://models/"
var decor: Node3D
var workers: Array = []
var men_out := false
var t := 0.0

func _ready() -> void:
	rotation_degrees.y = 45.0
	decor = Decor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.setup(Rect2(-21.5, -19.5, 43, 41), _blocked_rects(), _clear_points(), model_dir)
	decor.foreground = [Rect2(-22, 3.5, 44, 18)]
	decor.make_green_mask(_green_zones(), _bare_zones(), 5)
	_build_ground()
	_build_office()
	_build_yard()
	_build_trench()
	_build_bounds()
	_build_decor()

# --- Endings ---

func on_main_won() -> void:
	pass

func on_flip_won() -> void:
	clear_trench()

func clear_trench() -> void:
	if men_out:
		return
	men_out = true
	for i in workers.size():
		var w: Node3D = workers[i].node
		w.rotation.x = 0.0
		var tw := create_tween()
		tw.tween_property(w, "position:y", 0.35, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(w, "position", Vector3(9.4 + i * 1.1, 0.0, 6.8 - i * 0.5), 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _process(delta: float) -> void:
	if men_out:
		return
	t += delta
	for w in workers:
		var n: Node3D = w.node
		n.position.y = w.base_y + absf(sin(t * 2.6 + w.phase)) * 0.06
		n.rotation.x = sin(t * 2.6 + w.phase) * 0.12

# --- Helpers ---

func _add_model(model_name: String, pos: Vector3) -> Node3D:
	var m := Models.load_model(model_name, model_dir)
	if m == null:
		return null
	m.name = "Model_" + model_name
	add_child(m)
	m.position = pos
	return m

func _hide(nodes: Array) -> void:
	for n in nodes:
		if n != null:
			n.visible = false

func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat

func _box(parent: Node3D, box_name: String, pos: Vector3, size: Vector3, color: Color, solid := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	var mi := MeshInstance3D.new()
	mi.name = box_name
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	if solid:
		_add_body(mi, size)
	return mi

func _add_body(parent: Node3D, size: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return shape

func _solid(block_name: String, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = block_name
	body.position = pos
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)

func _blocker(block_name: String, pos: Vector3, size: Vector3) -> void:
	_solid(block_name, pos, size)

func _blocked_rects() -> Array:
	return [
		Rect2(-11.2, -11.2, 10.4, 6.4),    # office
		Rect2(-3.8, -4.2, 2.6, 1.6),       # desk
		Rect2(1.2, -4.4, 2.6, 1.8),        # map table
		Rect2(-11.3, -4.8, 4.4, 1.2),      # scroll shelves
		Rect2(4.0, 3.2, 5.0, 2.6),         # trench
		Rect2(-11.2, 1.8, 16.4, 2.4),      # path A
		Rect2(-11.2, 3.0, 2.4, 4.2),       # path B
		Rect2(1.3, -2.2, 2.4, 5.4),        # path C
		Rect2(3.4, 1.9, 6.2, 2.2),         # path D
	]

func _clear_points() -> Array:
	var pts: Array = []
	for marker_name in ["spawn_hero", "npc_somayya", "npc_foreman", "clue_slope", "clue_old_map", "clue_seal", "cam_1", "cam_2", "cam_3", "cam_4"]:
		var m := get_node_or_null(marker_name) as Node3D
		if m != null:
			pts.append(m.position)
	return pts

func _green_zones() -> Array:
	return [
		[Vector2(-14, 0), 5.0, 1.0], [Vector2(14, 0), 5.0, 1.0], [Vector2(-14, -10), 5.0, 0.9],
		[Vector2(14, -10), 5.0, 0.9], [Vector2(0, -14), 5.0, 0.9], [Vector2(-8, 8), 5.0, 0.8],
		[Vector2(8, 8), 5.0, 0.8], [Vector2(0, 10), 5.0, 0.7], [Vector2(-18, 6), 4.0, 0.8],
		[Vector2(18, 6), 4.0, 0.8], [Vector2(-16, -4), 4.0, 0.7], [Vector2(16, -4), 4.0, 0.7],
	]

func _bare_zones() -> Array:
	return [
		[Rect2(-11.2, 1.8, 16.4, 2.4), 1.5], [Rect2(-11.2, 3.0, 2.4, 4.2), 1.2],
		[Rect2(1.3, -2.2, 2.4, 5.4), 1.2], [Rect2(3.4, 1.9, 6.2, 2.2), 1.2],
		[Rect2(-11.0, -5.5, 10.0, 3.5), 1.4], [Rect2(-4.0, -4.5, 8.0, 3.5), 1.3],
		[Rect2(3.5, 2.5, 6.0, 3.5), 1.2],
	]

# --- Ground ---

func _build_ground() -> void:
	var ground := _box(self, "Ground", Vector3(0, -0.25, 0), Vector3(80, 0.5, 64), EARTH)
	var earth: ShaderMaterial = decor.earth_material(EARTH, EARTH_DARK, EARTH_LIGHT, EARTH_RED, Color(0.32, 0.44, 0.22))
	ground.material_override = earth
	decor.add_path([Vector2(-8.5, 1.2), Vector2(-6, 2.6), Vector2(-3, 3.0), Vector2(0, 2.8), Vector2(3, 3.0), Vector2(6.5, 3.4)], 2.2, PATH, 11)
	decor.add_path([Vector2(-2.5, 3.0), Vector2(-2.6, 1.0), Vector2(-2.5, -1.2)], 1.8, PATH, 12)
	decor.add_path([Vector2(2.5, 3.0), Vector2(2.6, 1.0), Vector2(2.5, -1.2)], 1.8, PATH, 13)
	decor.add_path([Vector2(-8.5, 1.2), Vector2(-9.5, -0.5), Vector2(-9.8, -2.2)], 1.6, PATH, 14)
	decor.add_path([Vector2(6.5, 3.4), Vector2(6.5, 2.2)], 1.8, PATH, 15)

# --- Office and yard ---

func _build_office() -> void:
	var m := _add_model("office", Vector3(-6, 0, -8))
	var parts: Array = []
	parts.append(_box(self, "OfficeBody", Vector3(-6, 2.4, -8), Vector3(10, 4.8, 6), WALL))
	parts.append(_box(self, "OfficeRoof", Vector3(-6, 5.0, -8), Vector3(11, 0.5, 7), ROOF, false))
	parts.append(_box(self, "OfficeRoof2", Vector3(-6, 5.5, -8), Vector3(8, 0.5, 5), ROOF.darkened(0.12), false))
	parts.append(_box(self, "OfficeDoor", Vector3(-6, 1.3, -4.95), Vector3(1.8, 2.6, 0.15), WOOD_DARK, false))
	for wx in [-9.0, -3.0]:
		parts.append(_box(self, "OfficeWindow", Vector3(wx, 2.6, -4.95), Vector3(1.6, 1.4, 0.12), CREAM, false))
		parts.append(_box(self, "OfficeWindowBar", Vector3(wx, 2.6, -4.9), Vector3(0.1, 1.4, 0.14), WOOD_DARK, false))
	parts.append(_box(self, "OfficeStep", Vector3(-6, 0.12, -4.4), Vector3(3.2, 0.24, 1.0), STONE, false))
	if m != null:
		_hide(parts)
		decor.add_occluder(m, 5.0)
	else:
		decor.add_occluder(parts[0], 4.5)
	var sign := Label3D.new()
	sign.name = "OfficeSign"
	sign.text = "RECORDS OFFICE"
	sign.position = Vector3(-6, 4.0, -5.7)
	sign.font_size = 64
	sign.pixel_size = 0.008
	sign.outline_size = 14
	sign.modulate = Color(0.98, 0.9, 0.72)
	add_child(sign)

func _build_yard() -> void:
	_build_desk()
	_build_map_table()
	_build_shelves()

func _build_desk() -> void:
	var m := _add_model("desk", Vector3(-2.5, 0, -3.5))
	var parts: Array = []
	parts.append(_box(self, "DeskTop", Vector3(-2.5, 0.86, -3.5), Vector3(2.2, 0.14, 1.0), WOOD, false))
	for lx in [-3.45, -1.55]:
		for lz in [-3.9, -3.1]:
			parts.append(_box(self, "DeskLeg", Vector3(lx, 0.4, lz), Vector3(0.14, 0.8, 0.14), WOOD_DARK, false))
	for i in 3:
		var scroll := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 0.55
		cm.radial_segments = 8
		cm.material = _mat(CREAM)
		scroll.mesh = cm
		scroll.rotation.z = PI / 2.0
		scroll.position = Vector3(-3.1 + i * 0.5, 0.98, -3.65 + (i % 2) * 0.25)
		add_child(scroll)
		parts.append(scroll)
	parts.append(_box(self, "InkPot", Vector3(-1.75, 0.99, -3.3), Vector3(0.16, 0.14, 0.16), DARK, false))
	if m != null:
		_hide(parts)
	_solid("DeskBody", Vector3(-2.5, 0.45, -3.5), Vector3(2.2, 0.9, 1.0))

func _build_map_table() -> void:
	var m := _add_model("map_table", Vector3(2.5, 0, -3.5))
	var parts: Array = []
	parts.append(_box(self, "MapTop", Vector3(2.5, 0.86, -3.5), Vector3(2.4, 0.14, 1.4), WOOD, false))
	for lx in [1.45, 3.55]:
		for lz in [-4.05, -2.95]:
			parts.append(_box(self, "MapLeg", Vector3(lx, 0.4, lz), Vector3(0.14, 0.8, 0.14), WOOD_DARK, false))
	parts.append(_box(self, "MapSheet", Vector3(2.5, 0.95, -3.5), Vector3(2.0, 0.04, 1.0), CREAM, false))
	parts.append(_box(self, "MapCanal", Vector3(2.5, 0.975, -3.5), Vector3(1.7, 0.02, 0.12), Color(0.25, 0.5, 0.7), false))
	parts.append(_box(self, "MapCanal2", Vector3(3.0, 0.975, -3.3), Vector3(0.12, 0.02, 0.5), Color(0.25, 0.5, 0.7), false))
	parts.append(_box(self, "MapMark", Vector3(1.9, 0.985, -3.75), Vector3(0.14, 0.04, 0.14), Color(0.8, 0.3, 0.2), false))
	if m != null:
		_hide(parts)
	_solid("MapTableBody", Vector3(2.5, 0.45, -3.5), Vector3(2.4, 0.9, 1.4))

func _build_shelves() -> void:
	for sx in [-10.2, -8.0]:
		var m := _add_model("scroll_shelf", Vector3(sx, 0, -4.3))
		var parts: Array = []
		parts.append(_box(self, "ShelfBack", Vector3(sx, 1.1, -4.5), Vector3(1.8, 2.2, 0.12), WOOD_DARK, false))
		for sy in [0.25, 0.95, 1.65, 2.15]:
			parts.append(_box(self, "ShelfBoard", Vector3(sx, sy, -4.3), Vector3(1.8, 0.1, 0.5), WOOD, false))
		for i in 4:
			var scroll := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.09
			cm.bottom_radius = 0.09
			cm.height = 0.5
			cm.radial_segments = 8
			cm.material = _mat(CREAM if i % 2 == 0 else Color(0.86, 0.76, 0.55))
			scroll.mesh = cm
			scroll.rotation.x = PI / 2.0
			scroll.position = Vector3(sx - 0.6 + i * 0.4, 0.55 + (i % 2) * 0.7, -4.25)
			add_child(scroll)
			parts.append(scroll)
		if m != null:
			_hide(parts)
		_solid("ShelfBody", Vector3(sx, 1.1, -4.3), Vector3(1.8, 2.2, 0.5))

func _build_trench() -> void:
	var m := _add_model("trench", Vector3(6.5, 0, 4.5))
	var parts: Array = []
	parts.append(_box(self, "TrenchPit", Vector3(6.5, 0.03, 4.5), Vector3(4.6, 0.06, 2.2), TRENCH, false))
	for pz in [3.35, 5.65]:
		parts.append(_box(self, "TrenchEdge", Vector3(6.5, 0.1, pz), Vector3(4.9, 0.16, 0.22), WOOD, false))
	for px in [4.15, 8.85]:
		parts.append(_box(self, "TrenchEdge", Vector3(px, 0.1, 4.5), Vector3(0.22, 0.16, 2.4), WOOD, false))
	for i in 3:
		var plank := _box(self, "Plank", Vector3(9.6, 0.12 + i * 0.13, 4.0 + i * 0.05), Vector3(2.2, 0.12, 0.3), WOOD, false)
		plank.rotation.y = 0.15 * i
		parts.append(plank)
	if m != null:
		_hide(parts)
	_solid("TrenchBlock", Vector3(6.5, 0.6, 4.5), Vector3(4.8, 1.2, 2.4))
	# Two workers inside the trench.
	for i in 2:
		var w := Node3D.new()
		w.name = "Worker%d" % (i + 1)
		add_child(w)
		w.position = Vector3(5.8 + i * 1.4, -0.35, 4.5)
		var wm := Models.load_model("worker", model_dir)
		if wm != null:
			w.add_child(wm)
		else:
			_box(w, "Torso", Vector3(0, 0.45, 0), Vector3(0.5, 0.8, 0.36), Color(0.72, 0.42, 0.24) if i == 0 else Color(0.5, 0.55, 0.62), false)
			_box(w, "Head", Vector3(0, 1.05, 0), Vector3(0.34, 0.34, 0.34), Color(0.78, 0.62, 0.46), false)
			_box(w, "Cloth", Vector3(0, 1.26, 0), Vector3(0.4, 0.12, 0.4), CREAM, false)
		workers.append({"node": w, "base_y": -0.35, "phase": i * 1.7})

func _build_bounds() -> void:
	_blocker("BoundW", Vector3(-22.2, 1.5, 0), Vector3(0.4, 3, 46))
	_blocker("BoundE", Vector3(22.2, 1.5, 0), Vector3(0.4, 3, 46))
	_blocker("BoundN", Vector3(0, 1.5, -20.2), Vector3(45, 3, 0.4))
	_blocker("BoundS", Vector3(0, 1.5, 22.2), Vector3(45, 3, 0.4))

# --- Decoration ---

func _story(item_name: String, pos: Vector3, rot := 0.0, scale := 1.0, block := 0.8) -> void:
	if block > 0.0:
		decor.blocked.append(Rect2(pos.x - block, pos.z - block, block * 2.0, block * 2.0))
	decor.place_item(item_name, pos, rot, scale)

func _build_decor() -> void:
	_story("pots", Vector3(-12.2, 0, -4.6), 0.2, 1.0, 0.6)
	_story("pots", Vector3(-1.6, 0, -4.2), 1.0, 1.0, 0.6)
	_story("signpost", Vector3(-7.6, 0, 6.8), 0.4, 1.0, 0.7)
	_story("string_cot", Vector3(-13.2, 0, -3.0), 0.1, 1.0, 1.2)
	_story("firewood", Vector3(0.4, 0, -6.5), 0.3, 1.0, 0.8)
	_story("basket_grain", Vector3(-6.6, 0, -1.6), 0.4, 1.0, 0.7)
	_story("diya_lamp", Vector3(-4.6, 0, -4.3), 0.0, 1.0, 0.4)
	_story("clothes_line", Vector3(-14.8, 0, -6.0), 0.0, 1.0, 1.4)
	_story("haystack", Vector3(15.5, 0, -4.5), 0.0, 1.0, 1.2)
	_story("market_stall", Vector3(11.5, 0, 0.5), -0.2, 1.0, 1.5)
	_story("hen", Vector3(-13.5, 0, 1.5), 2.0, 1.0, 0.4)
	_story("hen", Vector3(-12.8, 0, 2.0), 0.6, 0.9, 0.4)
	_story("goat", Vector3(13.0, 0, 2.0), -1.0, 1.0, 0.9)
	_story("resting_bullock", Vector3(12.5, 0, 8.5), 0.4, 1.0, 1.4)
	decor.build_grass(260, Color(1, 1, 1))
	decor.scatter_nature({"flower_bush": 22, "rock_a": 12, "rock_b": 12, "palm": 4, "banana": 4})
	var field_rects := [
		Rect2(-39, -30, 14, 18), Rect2(25, -30, 14, 18), Rect2(-39, 14, 14, 16),
		Rect2(25, 14, 14, 16), Rect2(-12, -31, 24, 7), Rect2(-12, 26, 24, 6),
	]
	decor.build_fields(field_rects, [Color(0.42, 0.62, 0.3), Color(0.82, 0.68, 0.32), Color(0.5, 0.68, 0.34)])
	decor.build_edge_trees(field_rects, 24)
	decor.build_hills([Vector3(-34, 0, -26), Vector3(-20, 0, -30), Vector3(0, 0, -32), Vector3(20, 0, -30),
			Vector3(34, 0, -26), Vector3(-36, 0, 0), Vector3(36, 0, 0), Vector3(-34, 0, 26),
			Vector3(34, 0, 26), Vector3(0, 0, 31), Vector3(-18, 0, 30), Vector3(18, 0, 30)])
	decor.add_dust(Vector3(0, 2.6, 0), Vector3(20, 2.5, 16), 70)
	decor.add_dust(Vector3(-3, 0.7, 3.0), Vector3(8, 0.5, 2.0), 26, Color(1.0, 0.9, 0.7, 0.35))
	decor.add_smoke(Vector3(-8.5, 5.9, -8.5), 14)
	decor.add_birds(5, Rect2(-22, -20, 44, 40), 10.5)
