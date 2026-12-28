extends Node3D
# Level 2 village: calm brown-ochre earth with green patches, curved paths, a natural river,
# houses, grain store, carts and people. Models are used when present; fallbacks otherwise.

const Models = preload("res://scripts/models.gd")
const Decor = preload("res://scripts/decor.gd")

const EARTH := Color(0.56, 0.44, 0.3)
const EARTH_DARK := Color(0.48, 0.37, 0.25)
const EARTH_LIGHT := Color(0.62, 0.5, 0.35)
const EARTH_RED := Color(0.52, 0.4, 0.27)
const PATH := Color(0.72, 0.62, 0.46)
const MUD := Color(0.3, 0.23, 0.16)
const WOOD := Color(0.45, 0.3, 0.18)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const LEAF := Color(0.34, 0.5, 0.28)
const SACK := Color(0.72, 0.62, 0.45)
const DARK := Color(0.27, 0.22, 0.18)
const LIGHT := Color(0.86, 0.8, 0.7)

const RIVER_C := 11.5
const RIVER_AMP := 1.1
const RIVER_FREQ := 0.2
const RIVER_HW := 1.5
const RIVER_BANK := 1.3

var model_dir := "res://models/"
var door: Node3D
var door_y0 := 0.0
var bridge_broken_root: Node3D
var bridge_fixed_root: Node3D
var bridge_fixed_shape: CollisionShape3D
var bridge_block_shape: CollisionShape3D
var cart_cross: Node3D
var decor: Node3D

func _ready() -> void:
	rotation_degrees.y = 45.0
	decor = Decor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.setup(Rect2(-21.5, -19.5, 43, 41), _blocked_rects(), _clear_points(), model_dir)
	decor.foreground = [Rect2(-22, 5.5, 44, 18)]
	decor.make_green_mask(_green_zones(), _bare_zones(), 3)
	_build_ground()
	_build_river()
	_build_store()
	_build_village()
	_build_carts()
	_build_bounds()
	_build_decor()

func on_main_won() -> void:
	open_store()

func on_flip_won() -> void:
	fix_bridge()
	cross_cart()

func open_store() -> void:
	if door == null:
		return
	Sound.play_sfx("door_slide", -4.0)
	var tw := create_tween()
	tw.tween_property(door, "position:y", door_y0 + 3.1, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func fix_bridge() -> void:
	bridge_broken_root.visible = false
	bridge_fixed_root.visible = true
	bridge_fixed_shape.disabled = false
	bridge_block_shape.disabled = true

func cross_cart() -> void:
	if cart_cross == null:
		return
	Sound.play_sfx("cart_roll", -6.0)
	var tw := create_tween()
	tw.tween_property(cart_cross, "position", Vector3(0, 0, 8.0), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# --- Helpers ---

func _add_model(model_name: String, pos: Vector3, parent: Node3D = null) -> Node3D:
	var m := Models.load_model(model_name, model_dir)
	if m == null:
		return null
	if parent == null:
		parent = self
	m.name = "Model_" + model_name
	parent.add_child(m)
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

func _blocker(block_name: String, pos: Vector3, size: Vector3) -> CollisionShape3D:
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
	return shape

func _blocked_rects() -> Array:
	return [
		Rect2(-9.0, -3.0, 11.0, 7.0), Rect2(-14.0, -8.0, 6.8, 6.0), Rect2(7.2, -8.0, 6.8, 6.0),
		Rect2(-2.8, -7.6, 5.6, 5.2), Rect2(-8.0, -15.6, 8.0, 7.2), Rect2(2.8, -14.6, 6.4, 5.2),
		Rect2(-11.5, 6.0, 17.0, 3.0), Rect2(-1.6, 7.2, 3.2, 3.0), Rect2(3.0, 7.2, 2.6, 2.8),
		Rect2(-7.4, 2.8, 7.8, 4.6), Rect2(-10.4, -2.9, 20.8, 2.8), Rect2(-1.6, -11.4, 3.2, 5.8),
		Rect2(0.8, -9.8, 7.6, 2.4), Rect2(3.4, -8.4, 2.2, 7.8), Rect2(-30.0, 7.4, 60.0, 8.2),
		Rect2(-4.2, 14.0, 8.4, 3.2),
	]

func _clear_points() -> Array:
	var pts: Array = []
	for marker_name in ["spawn_hero", "npc_dhanraj", "npc_avva", "clue_carts", "clue_bridge", "clue_ledger", "cam_1", "cam_2", "cam_3", "cam_4"]:
		var m := get_node_or_null(marker_name) as Node3D
		if m != null:
			pts.append(m.position)
	return pts

func _green_zones() -> Array:
	return [
		[Vector2(-12, 8.4), 5.0, 1.0], [Vector2(0, 8.4), 5.0, 1.0], [Vector2(12, 8.4), 5.0, 1.0],
		[Vector2(-12, 14.6), 5.0, 0.8], [Vector2(0, 14.6), 5.0, 0.8], [Vector2(12, 14.6), 5.0, 0.8],
		[Vector2(0, -5), 5.5, 1.2], [Vector2(-4, -12), 6.5, 1.3], [Vector2(6, -12), 4.5, 1.0],
		[Vector2(-10.5, -5), 4.0, 0.7], [Vector2(10.5, -5), 4.0, 0.7],
		[Vector2(-14, 2), 6.0, 0.9], [Vector2(14, 2), 6.0, 0.9], [Vector2(0, -16), 5.0, 0.9],
		[Vector2(-15, -14), 5.0, 0.8], [Vector2(15, -14), 5.0, 0.8],
		[Vector2(-14, 17), 5.0, 0.7], [Vector2(14, 17), 5.0, 0.7], [Vector2(0, 18), 5.0, 0.7],
	]

func _bare_zones() -> Array:
	return [
		[Rect2(-11.5, 6.0, 17.0, 3.0), 1.6], [Rect2(-7.4, 2.8, 7.8, 4.6), 1.6],
		[Rect2(-9.0, 2.5, 11.0, 3.2), 1.4], [Rect2(-14.0, -3.2, 7.0, 2.6), 1.2],
		[Rect2(7.0, -3.2, 7.0, 2.6), 1.2], [Rect2(3.0, -10.6, 6.0, 2.6), 1.2],
		[Rect2(-10.4, -2.9, 20.8, 2.8), 1.3], [Rect2(-1.6, -11.4, 3.2, 5.8), 1.2],
		[Rect2(3.4, -8.4, 2.2, 7.8), 1.1], [Rect2(-1.6, 7.2, 3.2, 3.0), 1.0],
	]

# --- Ground, paths, river ---

func _build_ground() -> void:
	var earth: ShaderMaterial = decor.earth_material(EARTH, EARTH_DARK, EARTH_LIGHT, EARTH_RED, Color(0.32, 0.44, 0.22))
	var north := _box(self, "NorthBank", Vector3(0, -0.25, -11.8), Vector3(80, 0.5, 40.4), EARTH)
	north.material_override = earth
	var south := _box(self, "SouthBank", Vector3(0, -0.25, 23.3), Vector3(80, 0.5, 17.4), EARTH)
	south.material_override = earth
	decor.add_path([Vector2(-11, 7.5), Vector2(-7, 7.4), Vector2(-3.5, 7.6), Vector2(-0.5, 8.2), Vector2(0, 9.0)], 2.3, PATH, 1)
	decor.add_path([Vector2(-3.5, 7.6), Vector2(-3.2, 6.2), Vector2(-3.5, 4.6), Vector2(-3.5, 3.6)], 2.0, PATH, 2)
	decor.add_path([Vector2(0, 8.2), Vector2(2.5, 8.6), Vector2(4.4, 9.2)], 1.6, PATH, 3)
	decor.add_path([Vector2(-10, -1.5), Vector2(-5, -1.4), Vector2(0, -1.6), Vector2(5, -1.4), Vector2(10, -1.5)], 2.0, PATH, 4)
	decor.add_path([Vector2(0, -1.6), Vector2(0.2, -4), Vector2(0, -6.5), Vector2(0, -11)], 2.0, PATH, 5)
	decor.add_path([Vector2(4.5, -1.5), Vector2(4.4, -4.5), Vector2(4.6, -7.2), Vector2(6, -8.6)], 1.6, PATH, 6)

func _build_river() -> void:
	decor.add_river(RIVER_C, RIVER_AMP, RIVER_FREQ, RIVER_HW, Color(0.05, 0.26, 0.3), Color(0.25, 0.5, 0.48), Color(0.9, 0.98, 0.9), RIVER_BANK)
	bridge_broken_root = Node3D.new()
	bridge_broken_root.name = "BridgeBroken"
	add_child(bridge_broken_root)
	var near := _box(bridge_broken_root, "BridgeNear", Vector3(0, -0.1, 10.6), Vector3(2.4, 0.2, 1.2), WOOD)
	var far := _box(bridge_broken_root, "BridgeFar", Vector3(0, -0.1, 12.6), Vector3(2.4, 0.2, 0.8), WOOD)
	var broken_model := _add_model("bridge_broken", Vector3(0, 0, 11.5), bridge_broken_root)
	if broken_model != null:
		_hide([near, far])
	bridge_fixed_root = Node3D.new()
	bridge_fixed_root.name = "BridgeFixed"
	add_child(bridge_fixed_root)
	var planks := _box(bridge_fixed_root, "Planks", Vector3(0, -0.1, 11.5), Vector3(2.4, 0.2, 3.0), WOOD)
	bridge_fixed_shape = planks.get_node("Body/Shape")
	var fixed_model := _add_model("bridge_fixed", Vector3(0, 0, 11.5), bridge_fixed_root)
	if fixed_model != null:
		planks.visible = false
	bridge_fixed_root.visible = false
	bridge_fixed_shape.disabled = true
	# Wooden decks join the banks to the bridge.
	_box(self, "BridgeDeckN", Vector3(0, -0.1, 9.2), Vector3(2.4, 0.2, 1.8), WOOD)
	_box(self, "BridgeDeckS", Vector3(0, -0.1, 13.8), Vector3(2.4, 0.2, 1.6), WOOD)
	_blocker("BlockN1", Vector3(-11.65, 1, 8.4), Vector3(20.7, 2, 0.3))
	_blocker("BlockN2", Vector3(11.65, 1, 8.4), Vector3(20.7, 2, 0.3))
	_blocker("BlockS1", Vector3(-11.65, 1, 14.6), Vector3(20.7, 2, 0.3))
	_blocker("BlockS2", Vector3(11.65, 1, 14.6), Vector3(20.7, 2, 0.3))
	_blocker("BlockBridgeL", Vector3(-1.3, 1, 11.5), Vector3(0.2, 2, 6.0))
	_blocker("BlockBridgeR", Vector3(1.3, 1, 11.5), Vector3(0.2, 2, 6.0))
	bridge_block_shape = _blocker("BlockBridgeEnd", Vector3(0, 1, 10.2), Vector3(2.6, 2, 0.2))

# --- Buildings ---

func _build_store() -> void:
	var m := _add_model("grain_store", Vector3(-3.5, 0, 0.5))
	var body_size := Vector3(9.2, 4.5, 5.2) if m != null else Vector3(7, 4, 4.5)
	var body := _box(self, "Store", Vector3(-3.5, body_size.y * 0.5, 0.5), body_size, LIGHT)
	var roof := _box(self, "StoreRoof", Vector3(-3.5, 4.15, 0.5), Vector3(7.6, 0.3, 5.1), DARK)
	var grey_door := _box(self, "Door", Vector3(-1.5, 1.5, 2.85), Vector3(2.0, 3.0, 0.2), WOOD)
	door = grey_door
	door_y0 = grey_door.position.y
	if m != null:
		_hide([body, roof, grey_door])
		var grey_shape := grey_door.get_node_or_null("Body/Shape") as CollisionShape3D
		if grey_shape != null:
			grey_shape.disabled = true
		var md := m.find_child("door", true, false) as Node3D
		if md != null:
			door = md
			door_y0 = md.position.y
		else:
			print("grain_store model has no door node")
		decor.add_occluder(m, 5.5)
	else:
		decor.add_occluder(body, 4.0)
	var sign := Label3D.new()
	sign.name = "StoreSign"
	sign.text = "GRAIN STORE"
	sign.position = Vector3(-1.5, 4.5, 3.45) if m != null else Vector3(-1.5, 3.3, 3.08)
	sign.font_size = 64
	sign.pixel_size = 0.008
	sign.outline_size = 14
	sign.modulate = Color(0.98, 0.9, 0.72)
	add_child(sign)

func _build_village() -> void:
	_house("HouseA", Vector3(-10.5, 0, -5), Vector3(5, 3.2, 4), "house_tile_a")
	_house("HouseB", Vector3(10.5, 0, -5), Vector3(5, 3.2, 4), "house_tile_b")
	var sw := Vector3(0, 0, -5)
	var sw_parts := [
		_box(self, "StepwellN", sw + Vector3(0, 0.45, -1.7), Vector3(4.4, 0.9, 0.6), LIGHT),
		_box(self, "StepwellS", sw + Vector3(0, 0.45, 1.7), Vector3(4.4, 0.9, 0.6), LIGHT),
		_box(self, "StepwellW", sw + Vector3(-1.9, 0.45, 0), Vector3(0.6, 0.9, 3.2), LIGHT),
		_box(self, "StepwellE", sw + Vector3(1.9, 0.45, 0), Vector3(0.6, 0.9, 3.2), LIGHT),
		_box(self, "StepwellDark", sw + Vector3(0, 0.02, 0), Vector3(3.2, 0.04, 3.2), Color(0.12, 0.14, 0.18), false),
	]
	if _add_model("stepwell", sw) != null:
		_hide(sw_parts)
	var banyan_parts := [
		_box(self, "BanyanTrunk", Vector3(-4, 1.75, -12), Vector3(1.4, 3.5, 1.4), WOOD),
		_box(self, "BanyanCanopy", Vector3(-4, 4.2, -12), Vector3(7, 1.2, 7), LEAF, false),
		_box(self, "BanyanTop", Vector3(-4, 5.1, -12), Vector3(5, 0.8, 5), LEAF.darkened(0.15), false),
	]
	var bm := _add_model("banyan", Vector3(-4, 0, -12))
	if bm != null:
		_hide(banyan_parts)
		decor.add_occluder(bm, 4.0)
	var porch_parts: Array = []
	porch_parts.append(_box(self, "PorchFloor", Vector3(6, 0.01, -12), Vector3(5, 0.02, 3.5), PATH, false))
	porch_parts.append(_box(self, "PorchRoof", Vector3(6, 2.8, -12), Vector3(5.2, 0.25, 3.7), DARK, false))
	var n := 0
	for px in [3.7, 8.3]:
		for pz in [-13.6, -10.4]:
			n += 1
			porch_parts.append(_box(self, "PorchPost%d" % n, Vector3(px, 1.4, pz), Vector3(0.25, 2.8, 0.25), WOOD))
	porch_parts.append(_box(self, "RopeTable", Vector3(7.4, 0.4, -12.3), Vector3(0.9, 0.8, 0.9), LIGHT))
	porch_parts.append(_box(self, "Rope", Vector3(7.4, 0.95, -12.3), Vector3(0.6, 0.3, 0.6), SACK, false))
	var pm := _add_model("porch_avva", Vector3(6, 0, -12))
	if pm != null:
		_hide(porch_parts)
		decor.add_occluder(pm, 3.5)

func _house(house_name: String, pos: Vector3, size: Vector3, model_name: String) -> void:
	var m := _add_model(model_name, pos)
	var col_size := Vector3(5.2, 3.2, 4.4) if m != null else size
	var body := _box(self, house_name, pos + Vector3(0, col_size.y / 2.0, 0), col_size, LIGHT)
	var roof := _box(self, house_name + "Roof", pos + Vector3(0, size.y + 0.15, 0), Vector3(size.x + 0.6, 0.3, size.z + 0.6), DARK)
	var door_box := _box(self, house_name + "Door", pos + Vector3(0, 1.0, size.z / 2.0 + 0.05), Vector3(1.2, 2.0, 0.1), WOOD, false)
	if m != null:
		_hide([body, roof, door_box])
		decor.add_occluder(m, 3.6)
	else:
		decor.add_occluder(body, 3.0)

func _build_carts() -> void:
	for i in 3:
		var cart := Node3D.new()
		cart.name = "Cart%d" % (i + 1)
		cart.position = Vector3(-2.4 + i * 2.4, 0, 15.3)
		add_child(cart)
		var parts := [
			_box(cart, "Body", Vector3(0, 0.75, 0), Vector3(1.5, 0.5, 1.0), WOOD, false),
			_box(cart, "WheelL", Vector3(-0.8, 0.4, 0), Vector3(0.15, 0.8, 0.8), DARK, false),
			_box(cart, "WheelR", Vector3(0.8, 0.4, 0), Vector3(0.15, 0.8, 0.8), DARK, false),
			_box(cart, "Sacks", Vector3(0, 1.2, 0), Vector3(1.2, 0.5, 0.8), SACK, false),
		]
		if _add_model("cart_bullock", Vector3.ZERO, cart) != null:
			_hide(parts)
		if i == 1:
			cart_cross = cart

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

func _river_z(x: float) -> float:
	return Decor.river_z(x, RIVER_C, RIVER_AMP, RIVER_FREQ)

func _build_decor() -> void:
	_story("string_cot", Vector3(-12.6, 0, -0.6), 0.15, 1.0, 1.2)
	_story("firewood", Vector3(14.3, 0, -2.2), 0.4, 1.0, 0.8)
	_story("hen", Vector3(-12.2, 0, 1.2), 2.2, 1.0, 0.4)
	_story("hen", Vector3(-11.4, 0, 1.8), 0.8, 0.9, 0.4)
	_story("hen", Vector3(11.8, 0, 1.4), 1.5, 1.0, 0.4)
	_story("goat", Vector3(12.6, 0, 0.6), -1.2, 1.0, 0.9)
	_story("resting_bullock", Vector3(5.8, 0, 15.6), 0.3, 1.0, 1.4)
	_story("clothes_line", Vector3(-14.8, 0, -5.0), 0.0, 1.0, 1.4)
	_story("basket_grain", Vector3(-6.8, 0, 4.2), 0.3, 1.0, 0.7)
	_story("diya_lamp", Vector3(9.0, 0, -9.2), 0.0, 1.0, 0.4)
	_story("diya_lamp", Vector3(3.4, 0, -9.3), 0.0, 1.0, 0.4)
	_story("well_pulley", Vector3(2.9, 0, -5.0), 0.0, 1.0, 0.9)
	_story("signpost", Vector3(-8.8, 0, 5.8), 0.5, 1.0, 0.7)
	_story("pots", Vector3(-7.8, 0, 3.6), 0.2, 1.0, 0.6)
	_story("pots", Vector3(0.9, 0, 3.6), 1.1, 1.0, 0.6)
	_story("pots", Vector3(8.0, 0, -9.6), 0.5, 1.0, 0.6)
	_story("pots", Vector3(-8.2, 0, -1.9), 0.0, 1.0, 0.6)
	_story("pots", Vector3(8.2, 0, -1.9), 0.7, 1.0, 0.6)
	_story("pots", Vector3(-11.6, 0, 8.0), 0.3, 1.0, 0.6)
	_story("haystack", Vector3(17.0, 0, -4.0), 0.0, 1.0, 1.2)
	_story("market_stall", Vector3(4.6, 0, 4.4), -0.2, 1.0, 1.5)
	_story("small_boat", Vector3(7.5, -0.2, _river_z(7.5)), 0.2, 1.0, 0.0)
	_story("small_boat", Vector3(-9.0, -0.2, _river_z(-9.0)), -0.3, 1.0, 0.0)
	# Palms and bananas north of the path so the lower third stays clear.
	for pp in [Vector3(-15.5, 0, 2.0), Vector3(15.5, 0, 1.5), Vector3(-16.5, 0, -8.0), Vector3(16.5, 0, -8.5), Vector3(0, 0, -16.5), Vector3(-9.0, 0, -16.0)]:
		decor.place_item("palm", pp, pp.x * 0.3, 1.0)
	for bp in [Vector3(-15.0, 0, -9.5), Vector3(15.0, 0, -9.5), Vector3(10.8, 0, -10.8), Vector3(-11.5, 0, 3.5), Vector3(12.5, 0, 3.5)]:
		decor.place_item("banana", bp, bp.x * 0.4, 1.0)
	# Reeds, stones and lotus leaves along the curved river.
	for rx in [-18.0, -14.0, -10.0, -6.0, -3.5, 3.5, 6.0, 10.0, 14.0, 18.0]:
		var zc := _river_z(rx)
		var hw := RIVER_HW + 0.25 * sin(rx * 0.27 + 0.5)
		decor.place_item("reeds", Vector3(rx, -0.12, zc - hw - 0.25), rx * 0.7, 1.0)
		decor.place_item("reeds", Vector3(rx + 1.5, -0.12, zc + hw + 0.25), rx * 0.5, 0.95)
	for sx in [-16.0, -11.0, -5.0, 5.0, 11.0, 16.0]:
		var zc2 := _river_z(sx)
		var hw2 := RIVER_HW + 0.25 * sin(sx * 0.27 + 0.5)
		decor.place_item("rock_a" if int(absf(sx)) % 2 == 0 else "rock_b", Vector3(sx, -0.04, zc2 - hw2 - 0.45), sx, 0.7)
		decor.place_item("rock_b" if int(absf(sx)) % 2 == 0 else "rock_a", Vector3(sx + 1.2, -0.04, zc2 + hw2 + 0.45), sx, 0.65)
	for lx in [-13.0, -8.0, -4.0, 4.5, 9.0, 13.5]:
		decor.add_lotus(Vector3(lx, 0, _river_z(lx) + 0.5 * sin(lx * 1.3)), 0.26 + 0.1 * absf(sin(lx)))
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
	decor.add_dust(Vector3(0, 0.7, 7.5), Vector3(8, 0.5, 2.0), 26, Color(1.0, 0.9, 0.7, 0.35))
	decor.add_smoke(Vector3(-11.2, 5.7, -5.6), 14)
	decor.add_birds(5, Rect2(-22, -20, 44, 40), 10.5)
	decor.add_ripples([Vector3(-8, -0.16, _river_z(-8)), Vector3(-4, -0.16, _river_z(-4) + 0.4),
			Vector3(4, -0.16, _river_z(4) - 0.3), Vector3(8, -0.16, _river_z(8) + 0.3),
			Vector3(12, -0.16, _river_z(12)), Vector3(-13, -0.16, _river_z(-13))])
