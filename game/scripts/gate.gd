extends Node3D
# Level 3: canal gate, clay bank, pot and the record keeper's seat.
# Real .glb models are used when present; neat coloured boxes stay as fallback.

const Models = preload("res://scripts/models.gd")
const Decor = preload("res://scripts/decor.gd")

const EARTH := Color(0.7, 0.57, 0.38)
const EARTH_DARK := Color(0.6, 0.47, 0.3)
const EARTH_LIGHT := Color(0.78, 0.66, 0.44)
const EARTH_RED := Color(0.64, 0.46, 0.3)
const PATH := Color(0.82, 0.72, 0.5)
const MUD := Color(0.42, 0.32, 0.2)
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
		Rect2(-30.0, -8.4, 60.0, 3.8),     # canal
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

# --- Ground and canal ---

func _build_ground() -> void:
	var earth := Decor.earth_material(EARTH, EARTH_DARK, EARTH_LIGHT, EARTH_RED)
	var north := _box(self, "NorthBank", Vector3(0, -0.25, -20), Vector3(80, 0.5, 24), EARTH)
	north.material_override = earth
	var south := _box(self, "SouthBank", Vector3(0, -0.25, 13.5), Vector3(80, 0.5, 37), EARTH)
	south.material_override = earth
	_box(self, "PathA", Vector3(0, 0.02, 3.0), Vector3(2.4, 0.02, 11.0), PATH, false)
	_box(self, "PathB", Vector3(0, 0.02, 1.5), Vector3(16, 0.02, 2.0), PATH, false)
	_box(self, "PathC", Vector3(-4.0, 0.02, -0.6), Vector3(4.0, 0.02, 1.6), PATH, false)
	_box(self, "PathD", Vector3(4.2, 0.02, -0.6), Vector3(3.6, 0.02, 1.6), PATH, false)
	var track := EARTH_DARK.darkened(0.22)
	for x in [-0.45, 0.45]:
		_box(self, "TrackA", Vector3(x, 0.036, 3.0), Vector3(0.12, 0.012, 11.0), track, false)
	# Muddy canal edges.
	_box(self, "MudN", Vector3(0, 0.014, -4.85), Vector3(80, 0.02, 0.55), MUD, false)
	_box(self, "MudS", Vector3(0, 0.014, -8.15), Vector3(80, 0.02, 0.55), MUD, false)
	for p in [Vector3(-16, 0, -4.95), Vector3(-7, 0, -4.9), Vector3(7, 0, -4.95), Vector3(15, 0, -4.9),
			Vector3(-12, 0, -8.05), Vector3(-4, 0, -8.1), Vector3(8, 0, -8.05), Vector3(17, 0, -8.1)]:
		_patch(p, 0.9, MUD.lightened(0.08))

func _build_canal() -> void:
	var water := _box(self, "Canal", Vector3(0, -0.55, -6.5), Vector3(80, 0.3, 3.0), Color(0.2, 0.42, 0.5), false)
	water.material_override = Decor.water_material(Color(0.16, 0.36, 0.44), Color(0.34, 0.56, 0.58), Color(1.0, 0.95, 0.75))
	_blocker("CanalEdgeN", Vector3(0, 1, -4.9), Vector3(44, 2, 0.3))
	_blocker("CanalEdgeS", Vector3(0, 1, -8.1), Vector3(44, 2, 0.3))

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
	_story("small_boat", Vector3(-9.0, -0.32, -6.5), 0.2, 1.0, 0.0)
	_story("small_boat", Vector3(10.0, -0.32, -6.2), -0.3, 1.0, 0.0)
	for rp in [Vector3(-18, 0, -4.8), Vector3(-14, 0, -8.2), Vector3(-10, 0, -4.8), Vector3(-6, 0, -8.2),
			Vector3(-3.5, 0, -4.8), Vector3(3.5, 0, -8.2), Vector3(6, 0, -4.8), Vector3(10, 0, -8.2),
			Vector3(14, 0, -4.8), Vector3(18, 0, -8.2)]:
		decor.place_item("reeds", rp, rp.x * 0.7, 1.0)
	decor.build_grass(720, Color(0.52, 0.62, 0.32))
	decor.scatter_nature({"flower_bush": 20, "rock_a": 14, "rock_b": 14, "palm": 6, "banana": 6})
	var field_rects := [
		Rect2(-39, -30, 14, 18), Rect2(25, -30, 14, 18), Rect2(-39, 14, 14, 16),
		Rect2(25, 14, 14, 16), Rect2(-12, -31, 24, 7), Rect2(-12, 26, 24, 6),
	]
	decor.build_fields(field_rects, [Color(0.82, 0.68, 0.32), Color(0.42, 0.62, 0.3), Color(0.5, 0.68, 0.34)])
	decor.build_edge_trees(field_rects, 26)
	decor.add_fence(Vector3(-22, 0, -20), Vector3(22, 0, -20), WOOD)
	decor.add_fence(Vector3(-22, 0, 22), Vector3(22, 0, 22), WOOD)
	decor.add_fence(Vector3(-22, 0, -20), Vector3(-22, 0, -8.4), WOOD)
	decor.add_fence(Vector3(-22, 0, -4.6), Vector3(-22, 0, 22), WOOD)
	decor.add_fence(Vector3(22, 0, -20), Vector3(22, 0, -8.4), WOOD)
	decor.add_fence(Vector3(22, 0, -4.6), Vector3(22, 0, 22), WOOD)
	decor.add_dust(Vector3(0, 2.6, 0), Vector3(20, 2.5, 16), 70)
	decor.add_dust(Vector3(0, 0.7, 3.0), Vector3(8, 0.5, 2.0), 26, Color(1.0, 0.9, 0.7, 0.35))
	decor.add_smoke(Vector3(-9.0, 0.9, 3.0), 14)
	decor.add_birds(5, Rect2(-22, -20, 44, 40), 10.5)
	decor.add_ripples([Vector3(-12, -0.38, -6.5), Vector3(-6, -0.38, -6.2), Vector3(6, -0.38, -6.7),
			Vector3(12, -0.38, -6.4), Vector3(-16, -0.38, -6.6), Vector3(16, -0.38, -6.3)])
