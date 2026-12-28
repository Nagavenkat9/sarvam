extends Node3D
# Level 2 village: warm sandy earth, a shining river, houses, grain store, carts and people.
# Real .glb models are used when present; neat coloured boxes stay as fallback.
# Collisions are simple boxes. Decoration lives in the shared Decor node.

const Models = preload("res://scripts/models.gd")
const Decor = preload("res://scripts/decor.gd")

const EARTH := Color(0.7, 0.57, 0.4)
const EARTH_DARK := Color(0.6, 0.47, 0.32)
const EARTH_LIGHT := Color(0.78, 0.66, 0.47)
const EARTH_RED := Color(0.64, 0.45, 0.32)
const PATH := Color(0.8, 0.7, 0.5)
const MUD := Color(0.44, 0.33, 0.22)
const WATER := Color(0.2, 0.42, 0.55)
const WOOD := Color(0.45, 0.3, 0.18)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const LEAF := Color(0.34, 0.5, 0.28)
const SACK := Color(0.72, 0.62, 0.45)
const DARK := Color(0.27, 0.22, 0.18)
const LIGHT := Color(0.86, 0.8, 0.7)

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
	# Turn the map so north points up-screen for the angled camera.
	rotation_degrees.y = 45.0
	decor = Decor.new()
	decor.name = "Decor"
	add_child(decor)
	decor.setup(Rect2(-21.5, -19.5, 43, 41), _blocked_rects(), _clear_points(), model_dir)
	_build_ground()
	_build_river()
	_build_store()
	_build_village()
	_build_carts()
	_build_bounds()
	_build_decor()

# --- Things the level can change ---

func on_main_won() -> void:
	open_store()

func on_flip_won() -> void:
	fix_bridge()
	cross_cart()

func open_store() -> void:
	if door == null:
		return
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
	var tw := create_tween()
	tw.tween_property(cart_cross, "position", Vector3(0, 0, 8.4), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# --- Building helpers ---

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

# --- Free-space data for the scatter ---

func _blocked_rects() -> Array:
	return [
		Rect2(-9.0, -3.0, 11.0, 7.0),      # grain store
		Rect2(-14.0, -8.0, 6.8, 6.0),      # house A
		Rect2(7.2, -8.0, 6.8, 6.0),        # house B
		Rect2(-2.8, -7.6, 5.6, 5.2),       # stepwell
		Rect2(-8.0, -15.6, 8.0, 7.2),      # banyan
		Rect2(2.8, -14.6, 6.4, 5.2),       # porch
		Rect2(-11.5, 6.0, 17.0, 3.0),      # path A
		Rect2(-1.6, 7.2, 3.2, 3.0),        # path B
		Rect2(3.0, 7.2, 2.6, 2.8),         # path C
		Rect2(-7.4, 2.8, 7.8, 4.6),        # store plaza
		Rect2(-10.4, -2.9, 20.8, 2.8),     # path north
		Rect2(-1.6, -11.4, 3.2, 5.8),      # path far
		Rect2(0.8, -9.8, 7.6, 2.4),        # path porch
		Rect2(3.4, -8.4, 2.2, 7.8),        # path porch north
		Rect2(-30.0, 9.4, 60.0, 4.2),      # river
		Rect2(-4.0, 13.0, 8.0, 3.0),       # carts
	]

func _clear_points() -> Array:
	var pts: Array = []
	for marker_name in ["spawn_hero", "npc_dhanraj", "npc_avva", "clue_carts", "clue_bridge", "clue_ledger", "cam_1", "cam_2", "cam_3", "cam_4"]:
		var m := get_node_or_null(marker_name) as Node3D
		if m != null:
			pts.append(m.position)
	return pts

# --- Parts of the village ---

func _build_ground() -> void:
	var earth := Decor.earth_material(EARTH, EARTH_DARK, EARTH_LIGHT, EARTH_RED)
	var north := _box(self, "NorthBank", Vector3(0, -0.25, -11), Vector3(80, 0.5, 42), EARTH)
	north.material_override = earth
	var south := _box(self, "SouthBank", Vector3(0, -0.25, 22.5), Vector3(80, 0.5, 19), EARTH)
	south.material_override = earth
	# Lighter paths.
	_box(self, "PathA", Vector3(-3, 0.02, 7.5), Vector3(16, 0.02, 2.4), PATH, false)
	_box(self, "PathB", Vector3(0, 0.02, 8.75), Vector3(2.4, 0.02, 2.5), PATH, false)
	_box(self, "PathC", Vector3(4.2, 0.02, 8.6), Vector3(2.0, 0.02, 2.2), PATH, false)
	_box(self, "StorePlaza", Vector3(-3.5, 0.02, 5.0), Vector3(7.0, 0.02, 4.0), PATH, false)
	_box(self, "PathNorth", Vector3(0, 0.02, -1.5), Vector3(20, 0.02, 2.0), PATH, false)
	_box(self, "PathFar", Vector3(0, 0.02, -8.5), Vector3(2.4, 0.02, 5.0), PATH, false)
	_box(self, "PathPorchN", Vector3(4.5, 0.02, -4.5), Vector3(1.6, 0.02, 7.0), PATH, false)
	_box(self, "PathPorch", Vector3(4.5, 0.02, -8.6), Vector3(7.0, 0.02, 1.6), PATH, false)
	# Cart tracks on the path.
	var track := EARTH_DARK.darkened(0.22)
	for z in [7.05, 7.95]:
		_box(self, "TrackA", Vector3(-3, 0.036, z), Vector3(16, 0.012, 0.12), track, false)
	for x in [-0.45, 0.45]:
		_box(self, "TrackB", Vector3(x, 0.036, 8.75), Vector3(0.12, 0.012, 2.5), track, false)
	for x in [3.8, 4.6]:
		_box(self, "TrackC", Vector3(x, 0.036, 8.6), Vector3(0.12, 0.012, 2.2), track, false)
	# Muddy river edges.
	_box(self, "MudN", Vector3(0, 0.014, 9.78), Vector3(80, 0.02, 0.55), MUD, false)
	_box(self, "MudS", Vector3(0, 0.014, 13.22), Vector3(80, 0.02, 0.55), MUD, false)
	for p in [Vector3(-16, 0, 9.9), Vector3(-7, 0, 10.0), Vector3(6, 0, 9.9), Vector3(15, 0, 10.0),
			Vector3(-12, 0, 13.1), Vector3(-4, 0, 13.0), Vector3(8, 0, 13.1), Vector3(17, 0, 13.0)]:
		_patch(p, 0.9, MUD.lightened(0.08))

func _build_river() -> void:
	var river := _box(self, "River", Vector3(0, -0.55, 11.5), Vector3(80, 0.3, 3.0), WATER, false)
	river.material_override = Decor.water_material(Color(0.16, 0.38, 0.5), Color(0.3, 0.58, 0.68), Color(0.95, 0.98, 0.85))
	# Broken bridge: two stubs with a gap in the middle.
	bridge_broken_root = Node3D.new()
	bridge_broken_root.name = "BridgeBroken"
	add_child(bridge_broken_root)
	var near := _box(bridge_broken_root, "BridgeNear", Vector3(0, -0.1, 10.6), Vector3(2.4, 0.2, 1.2), WOOD)
	var far := _box(bridge_broken_root, "BridgeFar", Vector3(0, -0.1, 12.6), Vector3(2.4, 0.2, 0.8), WOOD)
	var broken_model := _add_model("bridge_broken", Vector3(0, 0, 11.5), bridge_broken_root)
	if broken_model != null:
		_hide([near, far])
	# The mended bridge, hidden until Avva gives the rope.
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
	# Invisible walls keep the hero out of the river and off the broken edge.
	_blocker("BlockN1", Vector3(-11.65, 1, 10), Vector3(20.7, 2, 0.3))
	_blocker("BlockN2", Vector3(11.65, 1, 10), Vector3(20.7, 2, 0.3))
	_blocker("BlockS1", Vector3(-11.65, 1, 13), Vector3(20.7, 2, 0.3))
	_blocker("BlockS2", Vector3(11.65, 1, 13), Vector3(20.7, 2, 0.3))
	_blocker("BlockBridgeL", Vector3(-1.3, 1, 11.5), Vector3(0.2, 2, 3.0))
	_blocker("BlockBridgeR", Vector3(1.3, 1, 11.5), Vector3(0.2, 2, 3.0))
	bridge_block_shape = _blocker("BlockBridgeEnd", Vector3(0, 1, 11.2), Vector3(2.6, 2, 0.2))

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
		# The grain_store model has a child node called door that slides up.
		var md := m.find_child("door", true, false) as Node3D
		if md != null:
			door = md
			door_y0 = md.position.y
		else:
			var msg := "grain_store model has no door node"
			print(msg)
			push_warning(msg)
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
	# Two tiled houses.
	_house("HouseA", Vector3(-10.5, 0, -5), Vector3(5, 3.2, 4), "house_tile_a")
	_house("HouseB", Vector3(10.5, 0, -5), Vector3(5, 3.2, 4), "house_tile_b")
	# Stepwell: a square ring with a dark centre.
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
	# Banyan: trunk and two canopy slabs.
	var banyan_parts := [
		_box(self, "BanyanTrunk", Vector3(-4, 1.75, -12), Vector3(1.4, 3.5, 1.4), WOOD),
		_box(self, "BanyanCanopy", Vector3(-4, 4.2, -12), Vector3(7, 1.2, 7), LEAF, false),
		_box(self, "BanyanTop", Vector3(-4, 5.1, -12), Vector3(5, 0.8, 5), LEAF.darkened(0.15), false),
	]
	if _add_model("banyan", Vector3(-4, 0, -12)) != null:
		_hide(banyan_parts)
	# Avva's porch: flat floor, roof on four posts, rope coil on a table.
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
	if _add_model("porch_avva", Vector3(6, 0, -12)) != null:
		_hide(porch_parts)

func _house(house_name: String, pos: Vector3, size: Vector3, model_name: String) -> void:
	var m := _add_model(model_name, pos)
	var col_size := Vector3(5.2, 3.2, 4.4) if m != null else size
	var body := _box(self, house_name, pos + Vector3(0, col_size.y / 2.0, 0), col_size, LIGHT)
	var roof := _box(self, house_name + "Roof", pos + Vector3(0, size.y + 0.15, 0), Vector3(size.x + 0.6, 0.3, size.z + 0.6), DARK)
	var door_box := _box(self, house_name + "Door", pos + Vector3(0, 1.0, size.z / 2.0 + 0.05), Vector3(1.2, 2.0, 0.1), WOOD, false)
	if m != null:
		_hide([body, roof, door_box])

func _build_carts() -> void:
	for i in 3:
		var cart := Node3D.new()
		cart.name = "Cart%d" % (i + 1)
		cart.position = Vector3(-2.4 + i * 2.4, 0, 14.3)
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

# --- Decoration: story groups, grass, scatter, fields, movement ---

func _story(item_name: String, pos: Vector3, rot := 0.0, scale := 1.0, block := 0.8) -> void:
	if block > 0.0:
		decor.blocked.append(Rect2(pos.x - block, pos.z - block, block * 2.0, block * 2.0))
	decor.place_item(item_name, pos, rot, scale)

func _build_decor() -> void:
	# Hand-placed story groups near the houses and along the paths.
	_story("string_cot", Vector3(-12.6, 0, -0.6), 0.15, 1.0, 1.2)
	_story("firewood", Vector3(14.3, 0, -2.2), 0.4, 1.0, 0.8)
	_story("hen", Vector3(-12.2, 0, 1.2), 2.2, 1.0, 0.4)
	_story("hen", Vector3(-11.4, 0, 1.8), 0.8, 0.9, 0.4)
	_story("hen", Vector3(11.8, 0, 1.4), 1.5, 1.0, 0.4)
	_story("goat", Vector3(12.6, 0, 0.6), -1.2, 1.0, 0.9)
	_story("resting_bullock", Vector3(5.8, 0, 14.6), 0.3, 1.0, 1.4)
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
	_story("small_boat", Vector3(7.5, -0.32, 11.5), 0.2, 1.0, 0.0)
	_story("small_boat", Vector3(-9.0, -0.32, 11.8), -0.3, 1.0, 0.0)
	# Reeds along both river banks.
	for rp in [Vector3(-18, 0, 9.8), Vector3(-15, 0, 13.2), Vector3(-12, 0, 9.8), Vector3(-9, 0, 13.2),
			Vector3(-7, 0, 9.8), Vector3(-5.5, 0, 13.2), Vector3(5.5, 0, 13.2), Vector3(7.5, 0, 9.8),
			Vector3(9, 0, 13.2), Vector3(12, 0, 9.8), Vector3(15, 0, 13.2), Vector3(18, 0, 9.8),
			Vector3(-19, 0, 13.2), Vector3(19, 0, 13.2)]:
		decor.place_item("reeds", rp, rp.x * 0.7, 1.0)
	# Dense grass everywhere that is not path, building, river or marker.
	decor.build_grass(720, Color(0.5, 0.64, 0.34))
	# Flowers, rocks, palms and bananas fill the rest.
	decor.scatter_nature({"flower_bush": 20, "rock_a": 14, "rock_b": 14, "palm": 6, "banana": 6})
	# Fields and trees beyond the fence so the camera never sees emptiness.
	var field_rects := [
		Rect2(-39, -30, 14, 18), Rect2(25, -30, 14, 18), Rect2(-39, 14, 14, 16),
		Rect2(25, 14, 14, 16), Rect2(-12, -31, 24, 7), Rect2(-12, 26, 24, 6),
	]
	decor.build_fields(field_rects, [Color(0.42, 0.62, 0.3), Color(0.82, 0.68, 0.32), Color(0.5, 0.68, 0.34)])
	decor.build_edge_trees(field_rects, 26)
	# Fences around the edges.
	decor.add_fence(Vector3(-22, 0, -20), Vector3(22, 0, -20), WOOD)
	decor.add_fence(Vector3(-22, 0, 22), Vector3(22, 0, 22), WOOD)
	decor.add_fence(Vector3(-22, 0, -20), Vector3(-22, 0, 9.6), WOOD)
	decor.add_fence(Vector3(-22, 0, 13.4), Vector3(-22, 0, 22), WOOD)
	decor.add_fence(Vector3(22, 0, -20), Vector3(22, 0, 9.6), WOOD)
	decor.add_fence(Vector3(22, 0, 13.4), Vector3(22, 0, 22), WOOD)
	# Dust, cooking smoke, birds and river ripples.
	decor.add_dust(Vector3(0, 2.6, 0), Vector3(20, 2.5, 16), 70)
	decor.add_dust(Vector3(0, 0.7, 7.5), Vector3(8, 0.5, 2.0), 26, Color(1.0, 0.9, 0.7, 0.35))
	decor.add_smoke(Vector3(-11.2, 5.7, -5.6), 14)
	decor.add_birds(5, Rect2(-22, -20, 44, 40), 10.5)
	decor.add_ripples([Vector3(-8, -0.38, 11.2), Vector3(-4, -0.38, 11.9), Vector3(4, -0.38, 11.0),
			Vector3(8, -0.38, 12.0), Vector3(12, -0.38, 11.4), Vector3(-13, -0.38, 11.6)])
