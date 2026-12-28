extends Node3D
# Level 3: canal gate, clay bank, pot and the record keeper's seat.
# Real .glb models are used when present; neat coloured boxes stay as fallback.

const Models = preload("res://scripts/models.gd")
const Decor = preload("res://scripts/decor.gd")

const EARTH := Color(0.56, 0.44, 0.3)
const EARTH_DARK := Color(0.48, 0.37, 0.25)
const EARTH_LIGHT := Color(0.62, 0.5, 0.35)
const EARTH_RED := Color(0.52, 0.4, 0.27)
const PATH := Color(0.72, 0.62, 0.46)
const MUD := Color(0.3, 0.23, 0.16)
const CANAL_C := -6.5
const CANAL_AMP := 0.5
const CANAL_FREQ := 0.22
const CANAL_HW := 1.4
const CANAL_BANK := 1.2
const WOOD := Color(0.45, 0.3, 0.18)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const STONE := Color(0.6, 0.57, 0.5)
const CREAM := Color(0.94, 0.88, 0.74)
const DARK := Color(0.2, 0.14, 0.1)
const CLAY := Color(0.66, 0.42, 0.26)

var model_dir := "res://models/"
var decor: Node3D
var workers: Array = []
var work_stopped := false
var t := 0.0

func _ready() -> void:
	rotation_degrees.y = 45.0
	decor = Decor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.setup(Rect2(-21.5, -19.5, 43, 41), _blocked_rects(), _clear_points(), model_dir)
	decor.foreground = [Rect2(-22, 3.5, 44, 18)]
	decor.make_green_mask(_green_zones(), _bare_zones(), 7)
	_build_ground()
	_build_canal()
	_build_gate()
	_build_yard()
	_build_workers()
	_build_bounds()
	_build_decor()

# --- Endings ---

func on_main_won() -> void:
	pass

func on_flip_won() -> void:
	stop_work()

func stop_work() -> void:
	if work_stopped:
		return
	work_stopped = true
	for i in workers.size():
		var w: Node3D = workers[i].node
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(w, "rotation:x", 0.0, 0.5)
		tw.tween_property(w, "rotation:z", 0.0, 0.5)
		tw.tween_property(w, "position", Vector3(-4.6 if i == 0 else 4.4, 0.0, -2.4 - i * 0.2), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _process(delta: float) -> void:
	if work_stopped:
		return
	t += delta
	for w in workers:
		var n: Node3D = w.node
		var base: Vector3 = w.base
		n.position.y = base.y + absf(sin(t * 3.0 + w.phase)) * 0.05
		n.rotation.x = 0.15 + sin(t * 3.0 + w.phase) * 0.15
		n.rotation.z = sin(t * 1.5 + w.phase) * 0.05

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

func _patch(pos: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.material = _mat(color)
	var mi := MeshInstance3D.new()
	mi.name = "Patch"
	mi.mesh = mesh
	mi.position = Vector3(pos.x, 0.016, pos.z)
	add_child(mi)

func _blocked_rects() -> Array:
	return [
		Rect2(-30.0, -10.0, 60.0, 8.0),    # canal
		Rect2(-3.2, -7.6, 6.4, 2.2),       # gate
		Rect2(-7.9, -3.1, 2.2, 1.8),       # clay bank
		Rect2(7.2, 0.0, 2.8, 2.2),         # record keeper seat
		Rect2(-1.4, -2.7, 2.8, 11.4),      # path A
		Rect2(-8.2, 0.3, 16.4, 2.4),       # path B
		Rect2(-6.2, -1.6, 4.4, 2.0),       # path C
		Rect2(2.2, -1.6, 4.0, 2.0),        # path D
		Rect2(-4.4, -4.6, 1.6, 1.4),       # worker 1
		Rect2(2.6, -4.7, 1.6, 1.4),        # worker 2
	]

func _clear_points() -> Array:
	var pts: Array = []
	for marker_name in ["spawn_hero", "npc_karim", "npc_tatayya", "clue_crack", "clue_clay", "clue_pot", "puzzle_stone", "cam_1", "cam_2", "cam_3", "cam_4"]:
		var m := get_node_or_null(marker_name) as Node3D
		if m != null:
			pts.append(m.position)
	return pts

func _green_zones() -> Array:
	return [
		[Vector2(-12, -3.2), 5.0, 1.0], [Vector2(0, -3.2), 5.0, 1.0], [Vector2(12, -3.2), 5.0, 1.0],
		[Vector2(-12, -9.8), 5.0, 0.8], [Vector2(0, -9.8), 5.0, 0.8], [Vector2(12, -9.8), 5.0, 0.8],
		[Vector2(-14, 2), 5.0, 0.9], [Vector2(14, 2), 5.0, 0.9], [Vector2(-14, 12), 5.0, 0.8],
		[Vector2(14, 12), 5.0, 0.8], [Vector2(0, 12), 5.0, 0.8], [Vector2(-16, -14), 5.0, 0.8],
		[Vector2(16, -14), 5.0, 0.8], [Vector2(0, -16), 5.0, 0.8], [Vector2(-8, 6), 4.0, 0.7],
		[Vector2(8, 6), 4.0, 0.7],
	]

func _bare_zones() -> Array:
	return [
		[Rect2(-1.4, -2.7, 2.8, 11.4), 1.5], [Rect2(-8.2, 0.3, 16.4, 2.4), 1.4],
		[Rect2(-6.2, -1.6, 4.4, 2.0), 1.2], [Rect2(2.2, -1.6, 4.0, 2.0), 1.2],
		[Rect2(-4.0, -4.2, 8.0, 2.4), 1.3], [Rect2(-8.0, -3.2, 3.0, 2.2), 1.2],
		[Rect2(7.0, 0.0, 3.0, 2.5), 1.2],
	]

# --- Ground and canal ---

func _build_ground() -> void:
	var earth: ShaderMaterial = decor.earth_material(EARTH, EARTH_DARK, EARTH_LIGHT, EARTH_RED, Color(0.32, 0.44, 0.22))
	var north := _box(self, "NorthBank", Vector3(0, -0.25, -20.7), Vector3(80, 0.5, 22.6), EARTH)
	north.material_override = earth
	var south := _box(self, "SouthBank", Vector3(0, -0.25, 14.2), Vector3(80, 0.5, 35.6), EARTH)
	south.material_override = earth
	decor.add_path([Vector2(0, 1.0), Vector2(0.2, -0.5), Vector2(0, -2.2)], 2.2, PATH, 21)
	decor.add_path([Vector2(-8, 1.5), Vector2(-4, 1.4), Vector2(0, 1.6), Vector2(4, 1.4), Vector2(8, 1.5)], 2.0, PATH, 22)
	decor.add_path([Vector2(-4, 1.4), Vector2(-4.6, 0.2), Vector2(-4.9, -1.0)], 1.6, PATH, 23)
	decor.add_path([Vector2(4, 1.4), Vector2(4.8, 0.2), Vector2(5.4, -1.2)], 1.6, PATH, 24)
	decor.add_path([Vector2(8, 1.5), Vector2(8.4, 2.2), Vector2(8.5, 2.6)], 1.4, PATH, 25)

func _build_canal() -> void:
	decor.add_river(CANAL_C, CANAL_AMP, CANAL_FREQ, CANAL_HW, Color(0.05, 0.26, 0.3), Color(0.25, 0.5, 0.48), Color(0.9, 0.98, 0.9), CANAL_BANK)
	_blocker("CanalEdgeN", Vector3(0, 1, -3.5), Vector3(44, 2, 0.3))
	_blocker("CanalEdgeS", Vector3(0, 1, -9.5), Vector3(44, 2, 0.3))

func _build_gate() -> void:
	var m := _add_model("canal_gate", Vector3(0, 0, -6.5))
	var parts: Array = []
	parts.append(_box(self, "GatePillarL", Vector3(-2.3, 2.3, -6.5), Vector3(1.2, 4.6, 1.2), STONE))
	parts.append(_box(self, "GatePillarR", Vector3(2.3, 2.3, -6.5), Vector3(1.2, 4.6, 1.2), STONE))
	parts.append(_box(self, "GatePlanks", Vector3(0, 1.6, -6.5), Vector3(3.4, 3.0, 0.3), WOOD, false))
	parts.append(_box(self, "GateBeam", Vector3(0, 4.7, -6.5), Vector3(5.8, 0.45, 0.9), WOOD_DARK, false))
	parts.append(_box(self, "GateBase", Vector3(0, 0.15, -6.5), Vector3(5.8, 0.3, 1.6), STONE, false))
	for by in [0.9, 2.3]:
		parts.append(_box(self, "GateBand", Vector3(0, by, -6.32), Vector3(3.4, 0.12, 0.06), DARK, false))
	for px in [-1.2, -0.4, 0.4, 1.2]:
		parts.append(_box(self, "GatePlankLine", Vector3(px, 1.6, -6.34), Vector3(0.06, 3.0, 0.04), WOOD_DARK, false))
	parts.append(_box(self, "GateCapL", Vector3(-2.3, 4.75, -6.5), Vector3(1.4, 0.3, 1.4), STONE.lightened(0.12), false))
	parts.append(_box(self, "GateCapR", Vector3(2.3, 4.75, -6.5), Vector3(1.4, 0.3, 1.4), STONE.lightened(0.12), false))
	parts.append(_box(self, "GateRoof", Vector3(0, 5.1, -6.5), Vector3(6.4, 0.3, 1.5), Color(0.7, 0.34, 0.2), false))
	if m != null:
		_hide(parts)
		decor.add_occluder(m, 3.5)
	else:
		decor.add_occluder(parts[0], 3.0)
	_solid("GateBlock", Vector3(0, 1.5, -6.5), Vector3(3.4, 3.0, 0.4))
	var sign := Label3D.new()
	sign.name = "GateSign"
	sign.text = "CANAL GATE"
	sign.position = Vector3(0, 4.3, -5.8)
	sign.font_size = 64
	sign.pixel_size = 0.008
	sign.outline_size = 14
	sign.modulate = Color(0.98, 0.9, 0.72)
	add_child(sign)

func _build_yard() -> void:
	# Clay bank.
	var m := _add_model("clay_bank", Vector3(-6.8, 0, -2.2))
	var parts: Array = []
	var c1 := _sph(Vector3(-6.8, 0.3, -2.2), 1.0, 0.9, CLAY)
	var c2 := _sph(Vector3(-6.1, 0.22, -2.0), 0.7, 0.65, CLAY.lightened(0.1))
	var c3 := _sph(Vector3(-7.4, 0.2, -2.4), 0.6, 0.55, CLAY.darkened(0.12))
	parts = [c1, c2, c3]
	if m != null:
		_hide(parts)
	_solid("ClayBankBlock", Vector3(-6.8, 0.4, -2.2), Vector3(2.0, 0.8, 1.6))
	# Record keeper seat.
	var sm := _add_model("record_seat", Vector3(8.5, 0, 1.2))
	var sparts: Array = []
	sparts.append(_box(self, "SeatTop", Vector3(8.5, 0.85, 1.2), Vector3(1.8, 0.12, 0.8), WOOD, false))
	for lx in [7.75, 9.25]:
		for lz in [0.9, 1.5]:
			sparts.append(_box(self, "SeatLeg", Vector3(lx, 0.4, lz), Vector3(0.12, 0.8, 0.12), WOOD_DARK, false))
	sparts.append(_box(self, "Ledger", Vector3(8.5, 0.94, 1.2), Vector3(0.6, 0.06, 0.45), CREAM, false))
	sparts.append(_box(self, "SeatStool", Vector3(8.5, 0.22, 0.35), Vector3(0.5, 0.45, 0.5), WOOD_DARK, false))
	sparts.append(_box(self, "CanopyPole", Vector3(9.7, 1.4, 0.8), Vector3(0.1, 2.8, 0.1), WOOD_DARK, false))
	sparts.append(_box(self, "CanopyA", Vector3(8.0, 2.85, 1.0), Vector3(1.4, 0.12, 2.2), Color(0.8, 0.4, 0.24), false))
	sparts.append(_box(self, "CanopyB", Vector3(9.4, 2.85, 1.0), Vector3(1.4, 0.12, 2.2), Color(0.95, 0.78, 0.35), false))
	if sm != null:
		_hide(sparts)
	_solid("SeatBody", Vector3(8.5, 0.45, 1.2), Vector3(1.8, 0.9, 0.8))

func _sph(pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = _mat(color)
	var mi := MeshInstance3D.new()
	mi.name = "ClayMound"
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)
	return mi

func _build_workers() -> void:
	for i in 2:
		var w := Node3D.new()
		w.name = "Worker%d" % (i + 1)
		add_child(w)
		var pos := Vector3(-3.6, 0, -3.9) if i == 0 else Vector3(3.4, 0, -4.0)
		w.position = pos
		var wm := Models.load_model("worker", model_dir)
		if wm != null:
			w.add_child(wm)
		else:
			_box(w, "Torso", Vector3(0, 0.45, 0), Vector3(0.5, 0.85, 0.36), Color(0.72, 0.42, 0.24) if i == 0 else Color(0.5, 0.55, 0.62), false)
			_box(w, "Head", Vector3(0, 1.05, 0), Vector3(0.34, 0.34, 0.34), Color(0.78, 0.62, 0.46), false)
			_box(w, "Cloth", Vector3(0, 1.26, 0), Vector3(0.4, 0.12, 0.4), CREAM, false)
		workers.append({"node": w, "base": pos, "phase": i * 1.9})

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
	_story("pots", Vector3(-8.6, 0, -0.4), 0.2, 1.0, 0.6)
	_story("pots", Vector3(9.9, 0, 3.4), 0.9, 1.0, 0.6)
	_story("basket_grain", Vector3(6.6, 0, 3.6), 0.3, 1.0, 0.7)
	_story("diya_lamp", Vector3(6.6, 0, 2.2), 0.0, 1.0, 0.4)
	_story("signpost", Vector3(-2.8, 0, 6.2), 0.4, 1.0, 0.7)
	_story("string_cot", Vector3(-11.5, 0, 2.5), 0.1, 1.0, 1.2)
	_story("firewood", Vector3(-12.0, 0, -1.5), 0.3, 1.0, 0.8)
	_story("clothes_line", Vector3(-13.5, 0, 5.5), 0.0, 1.0, 1.4)
	_story("haystack", Vector3(14.5, 0, -2.0), 0.0, 1.0, 1.2)
	_story("market_stall", Vector3(11.5, 0, 6.0), -0.2, 1.0, 1.5)
	_story("hen", Vector3(-10.5, 0, 4.5), 2.0, 1.0, 0.4)
	_story("hen", Vector3(-9.8, 0, 5.0), 0.6, 0.9, 0.4)
	_story("goat", Vector3(12.5, 0, 3.5), -1.0, 1.0, 0.9)
	_story("resting_bullock", Vector3(-10.0, 0, -3.0), 0.4, 1.0, 1.4)
	_story("small_boat", Vector3(-9.0, -0.2, _canal_z(-9.0)), 0.2, 1.0, 0.0)
	_story("small_boat", Vector3(10.0, -0.2, _canal_z(10.0)), -0.3, 1.0, 0.0)
	for rx in [-18.0, -14.0, -10.0, -6.0, -3.5, 3.5, 6.0, 10.0, 14.0, 18.0]:
		var zc := _canal_z(rx)
		var hw := CANAL_HW + 0.25 * sin(rx * 0.27 + 0.5)
		decor.place_item("reeds", Vector3(rx, -0.12, zc - hw - 0.25), rx * 0.7, 1.0)
		decor.place_item("reeds", Vector3(rx + 1.5, -0.12, zc + hw + 0.25), rx * 0.5, 0.95)
	for sx in [-16.0, -11.0, -5.0, 5.0, 11.0, 16.0]:
		var zc2 := _canal_z(sx)
		var hw2 := CANAL_HW + 0.25 * sin(sx * 0.27 + 0.5)
		decor.place_item("rock_a" if int(absf(sx)) % 2 == 0 else "rock_b", Vector3(sx, -0.04, zc2 - hw2 - 0.45), sx, 0.7)
		decor.place_item("rock_b" if int(absf(sx)) % 2 == 0 else "rock_a", Vector3(sx + 1.2, -0.04, zc2 + hw2 + 0.45), sx, 0.65)
	for lx in [-13.0, -8.0, -4.0, 4.5, 9.0, 13.5]:
		decor.add_lotus(Vector3(lx, 0, _canal_z(lx) + 0.4 * sin(lx * 1.3)), 0.26 + 0.1 * absf(sin(lx)))
	decor.build_grass(260, Color(1, 1, 1))
	decor.scatter_nature({"flower_bush": 22, "rock_a": 12, "rock_b": 12, "palm": 4, "banana": 4})
	var field_rects := [
		Rect2(-39, -30, 14, 18), Rect2(25, -30, 14, 18), Rect2(-39, 14, 14, 16),
		Rect2(25, 14, 14, 16), Rect2(-12, -31, 24, 7), Rect2(-12, 26, 24, 6),
	]
	decor.build_fields(field_rects, [Color(0.82, 0.68, 0.32), Color(0.42, 0.62, 0.3), Color(0.5, 0.68, 0.34)])
	decor.build_edge_trees(field_rects, 24)
	decor.build_hills([Vector3(-34, 0, -26), Vector3(-20, 0, -30), Vector3(0, 0, -32), Vector3(20, 0, -30),
			Vector3(34, 0, -26), Vector3(-36, 0, 0), Vector3(36, 0, 0), Vector3(-34, 0, 26),
			Vector3(34, 0, 26), Vector3(0, 0, 31), Vector3(-18, 0, 30), Vector3(18, 0, 30)])
	decor.add_dust(Vector3(0, 2.6, 0), Vector3(20, 2.5, 16), 70)
	decor.add_dust(Vector3(0, 0.7, 3.0), Vector3(8, 0.5, 2.0), 26, Color(1.0, 0.9, 0.7, 0.35))
	decor.add_smoke(Vector3(-9.0, 0.9, 3.0), 14)
	decor.add_birds(5, Rect2(-22, -20, 44, 40), 10.5)
	decor.add_ripples([Vector3(-12, -0.16, _canal_z(-12)), Vector3(-6, -0.16, _canal_z(-6) + 0.3),
			Vector3(6, -0.16, _canal_z(6) - 0.3), Vector3(12, -0.16, _canal_z(12)),
			Vector3(-16, -0.16, _canal_z(-16)), Vector3(16, -0.16, _canal_z(16))])

func _canal_z(x: float) -> float:
	return Decor.river_z(x, CANAL_C, CANAL_AMP, CANAL_FREQ)
