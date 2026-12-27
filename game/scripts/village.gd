extends Node3D
# Grey-box Level 2 village. Markers live in village.tscn; the boxes are built here.
# Layout (map view, north is up):
#
#           [banyan]        [Avva's porch]
#   [house]        [stepwell]        [house]
#         [GRAIN STORE]  Dhanraj, ledger
#   spawn --->   path   --->   river
#                             [broken bridge]
#                             [3 carts]

const GROUND := Color(0.4, 0.4, 0.42)
const DARK := Color(0.27, 0.27, 0.3)
const LIGHT := Color(0.56, 0.56, 0.59)
const PATH := Color(0.52, 0.5, 0.45)
const WATER := Color(0.3, 0.42, 0.52)
const WOOD := Color(0.45, 0.37, 0.3)
const LEAF := Color(0.34, 0.44, 0.34)
const SACK := Color(0.62, 0.57, 0.48)

var door: MeshInstance3D
var bridge_near: MeshInstance3D
var bridge_far: MeshInstance3D
var bridge_fixed: Node3D
var bridge_fixed_shape: CollisionShape3D
var bridge_block_shape: CollisionShape3D
var cart_cross: Node3D

func _ready() -> void:
	# Turn the map so north points up-screen for the angled camera.
	rotation_degrees.y = 45.0
	_build_ground()
	_build_river()
	_build_store()
	_build_village()
	_build_carts()
	_build_bounds()

# --- Things the level can change ---

func open_store() -> void:
	var tw := create_tween()
	tw.tween_property(door, "position:y", 4.6, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func fix_bridge() -> void:
	bridge_near.visible = false
	bridge_far.visible = false
	bridge_fixed.visible = true
	bridge_fixed_shape.disabled = false
	bridge_block_shape.disabled = true

func cross_cart() -> void:
	if cart_cross == null:
		return
	var tw := create_tween()
	tw.tween_property(cart_cross, "position", Vector3(0, 0, 8.4), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# --- Building helpers ---

func _box(parent: Node3D, box_name: String, pos: Vector3, size: Vector3, color: Color, solid := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mesh.material = mat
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

# --- Parts of the village ---

func _build_ground() -> void:
	_box(self, "NorthBank", Vector3(0, -0.25, -5), Vector3(44, 0.5, 30), GROUND)
	_box(self, "SouthBank", Vector3(0, -0.25, 17.5), Vector3(44, 0.5, 9), GROUND)
	# Paths are flat colour strips, no collision.
	_box(self, "PathA", Vector3(-3, 0.01, 7.5), Vector3(16, 0.02, 2.4), PATH, false)
	_box(self, "PathB", Vector3(0, 0.01, 8.75), Vector3(2.4, 0.02, 2.5), PATH, false)
	_box(self, "PathC", Vector3(4.2, 0.01, 8.6), Vector3(2.0, 0.02, 2.2), PATH, false)
	_box(self, "StorePlaza", Vector3(-3.5, 0.01, 5.0), Vector3(7.0, 0.02, 4.0), PATH, false)
	_box(self, "PathNorth", Vector3(0, 0.01, -1.5), Vector3(20, 0.02, 2.0), PATH, false)
	_box(self, "PathFar", Vector3(0, 0.01, -8.5), Vector3(2.4, 0.02, 5.0), PATH, false)

func _build_river() -> void:
	_box(self, "River", Vector3(0, -0.55, 11.5), Vector3(44, 0.3, 3.0), WATER, false)
	# Broken bridge: two stubs with a gap in the middle.
	bridge_near = _box(self, "BridgeNear", Vector3(0, -0.1, 10.6), Vector3(2.4, 0.2, 1.2), WOOD)
	bridge_far = _box(self, "BridgeFar", Vector3(0, -0.1, 12.6), Vector3(2.4, 0.2, 0.8), WOOD)
	# The mended bridge, hidden until Avva gives the rope.
	bridge_fixed = Node3D.new()
	bridge_fixed.name = "BridgeFixed"
	add_child(bridge_fixed)
	var planks := _box(bridge_fixed, "Planks", Vector3(0, -0.1, 11.5), Vector3(2.4, 0.2, 3.0), WOOD)
	bridge_fixed_shape = planks.get_node("Body/Shape")
	bridge_fixed.visible = false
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
	_box(self, "Store", Vector3(-3.5, 2.0, 0.5), Vector3(7, 4, 4.5), LIGHT)
	_box(self, "StoreRoof", Vector3(-3.5, 4.15, 0.5), Vector3(7.6, 0.3, 5.1), DARK)
	door = _box(self, "Door", Vector3(-1.5, 1.5, 2.85), Vector3(2.0, 3.0, 0.2), WOOD)
	var sign := Label3D.new()
	sign.name = "StoreSign"
	sign.text = "GRAIN STORE"
	sign.position = Vector3(-1.5, 3.3, 3.08)
	sign.font_size = 72
	sign.pixel_size = 0.006
	sign.outline_size = 14
	sign.modulate = Color(0.95, 0.9, 0.8)
	add_child(sign)

func _build_village() -> void:
	# Two tiled houses.
	_house("HouseA", Vector3(-10.5, 0, -5), Vector3(5, 3.2, 4))
	_house("HouseB", Vector3(10.5, 0, -5), Vector3(5, 3.2, 4))
	# Stepwell: a square ring with a dark centre.
	var sw := Vector3(0, 0, -5)
	_box(self, "StepwellN", sw + Vector3(0, 0.45, -1.7), Vector3(4.4, 0.9, 0.6), LIGHT)
	_box(self, "StepwellS", sw + Vector3(0, 0.45, 1.7), Vector3(4.4, 0.9, 0.6), LIGHT)
	_box(self, "StepwellW", sw + Vector3(-1.9, 0.45, 0), Vector3(0.6, 0.9, 3.2), LIGHT)
	_box(self, "StepwellE", sw + Vector3(1.9, 0.45, 0), Vector3(0.6, 0.9, 3.2), LIGHT)
	_box(self, "StepwellDark", sw + Vector3(0, 0.02, 0), Vector3(3.2, 0.04, 3.2), Color(0.12, 0.14, 0.18), false)
	# Banyan: trunk and two canopy slabs.
	_box(self, "BanyanTrunk", Vector3(-4, 1.75, -12), Vector3(1.4, 3.5, 1.4), WOOD)
	_box(self, "BanyanCanopy", Vector3(-4, 4.2, -12), Vector3(7, 1.2, 7), LEAF, false)
	_box(self, "BanyanTop", Vector3(-4, 5.1, -12), Vector3(5, 0.8, 5), LEAF.darkened(0.15), false)
	# Avva's porch: flat floor, roof on four posts, rope coil on a table.
	_box(self, "PorchFloor", Vector3(6, 0.01, -12), Vector3(5, 0.02, 3.5), PATH, false)
	_box(self, "PorchRoof", Vector3(6, 2.8, -12), Vector3(5.2, 0.25, 3.7), DARK, false)
	var n := 0
	for px in [3.7, 8.3]:
		for pz in [-13.6, -10.4]:
			n += 1
			_box(self, "PorchPost%d" % n, Vector3(px, 1.4, pz), Vector3(0.25, 2.8, 0.25), WOOD)
	_box(self, "RopeTable", Vector3(7.4, 0.4, -12.3), Vector3(0.9, 0.8, 0.9), LIGHT)
	_box(self, "Rope", Vector3(7.4, 0.95, -12.3), Vector3(0.6, 0.3, 0.6), SACK, false)

func _house(house_name: String, pos: Vector3, size: Vector3) -> void:
	_box(self, house_name, pos + Vector3(0, size.y / 2.0, 0), size, LIGHT)
	_box(self, house_name + "Roof", pos + Vector3(0, size.y + 0.15, 0), Vector3(size.x + 0.6, 0.3, size.z + 0.6), DARK)
	_box(self, house_name + "Door", pos + Vector3(0, 1.0, size.z / 2.0 + 0.05), Vector3(1.2, 2.0, 0.1), WOOD, false)

func _build_carts() -> void:
	for i in 3:
		var cart := Node3D.new()
		cart.name = "Cart%d" % (i + 1)
		cart.position = Vector3(-2.4 + i * 2.4, 0, 14.3)
		add_child(cart)
		_box(cart, "Body", Vector3(0, 0.75, 0), Vector3(1.5, 0.5, 1.0), WOOD, false)
		_box(cart, "WheelL", Vector3(-0.8, 0.4, 0), Vector3(0.15, 0.8, 0.8), DARK, false)
		_box(cart, "WheelR", Vector3(0.8, 0.4, 0), Vector3(0.15, 0.8, 0.8), DARK, false)
		_box(cart, "Sacks", Vector3(0, 1.2, 0), Vector3(1.2, 0.5, 0.8), SACK, false)
		if i == 1:
			cart_cross = cart

func _build_bounds() -> void:
	_blocker("BoundW", Vector3(-22.2, 1.5, 0), Vector3(0.4, 3, 46))
	_blocker("BoundE", Vector3(22.2, 1.5, 0), Vector3(0.4, 3, 46))
	_blocker("BoundN", Vector3(0, 1.5, -20.2), Vector3(45, 3, 0.4))
	_blocker("BoundS", Vector3(0, 1.5, 22.2), Vector3(45, 3, 0.4))
