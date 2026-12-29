extends Node3D
# Level 3 flat stone: place the clay gate, pour water, the clay model breaks.

signal used(stone)

const Models = preload("res://scripts/models.gd")
const Strings = preload("res://ui/xp_strings.gd")

var stone_id := "clay_gate"
var model_dir := "res://models/"
var clues_ready := false
var stage := 0   # 0 empty, 1 clay placed, 2 broken
var clay: Node3D = null
var broken: Node3D = null
var water: MeshInstance3D = null
var water_mat: StandardMaterial3D = null
var water_t := 0.0
var t := 0.0

func _ready() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.58, 0.55, 0.5)
	stone_mat.roughness = 1.0
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 0.08, 1.7)
	bm.material = stone_mat
	base.mesh = bm
	base.position = Vector3(0, 0.04, 0)
	add_child(base)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.8, 0.16, 1.3)
	sm.material = stone_mat
	slab.mesh = sm
	slab.position = Vector3(0, 0.12, 0)
	add_child(slab)
	# Water pour effect (hidden until used).
	water = MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.12
	wm.bottom_radius = 0.2
	wm.height = 1.2
	water_mat = StandardMaterial3D.new()
	water_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.albedo_color = Color(0.6, 0.85, 1.0, 0.7)
	wm.material = water_mat
	water.mesh = wm
	water.position = Vector3(0.5, 1.2, 0.2)
	water.visible = false
	add_child(water)

func can_use() -> bool:
	return stage < 2

func prompt() -> String:
	if not clues_ready:
		return Strings.T("stone_look")
	if stage == 0:
		return Strings.T("stone_place_clay")
	if stage == 1:
		return Strings.T("stone_pour_water")
	return Strings.T("stone_broken")

func interact() -> void:
	used.emit(self)

func place_clay() -> void:
	if stage != 0:
		return
	stage = 1
	clay = Models.load_model("clay_gate", model_dir)
	if clay == null:
		clay = _fallback_clay(false)
	add_child(clay)
	clay.position = Vector3(0, 0.2, 0)

func pour_water() -> void:
	if stage != 1:
		return
	stage = 2
	Sound.play_sfx("water_pour", -3.0)
	water.visible = true
	water_t = 0.0
	if clay != null:
		clay.queue_free()
		clay = null
	broken = Models.load_model("clay_gate_broken", model_dir)
	if broken == null:
		broken = _fallback_clay(true)
	add_child(broken)
	broken.position = Vector3(0, 0.2, 0)

func _fallback_clay(is_broken: bool) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.4, 0.24)
	mat.roughness = 0.9
	if not is_broken:
		# Small clay gate: two pillars and a beam.
		for px in [-0.32, 0.32]:
			var pillar := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.24, 0.7, 0.24)
			pm.material = mat
			pillar.mesh = pm
			pillar.position = Vector3(px, 0.35, 0)
			root.add_child(pillar)
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.22, 0.3)
		bm.material = mat
		beam.mesh = bm
		beam.position = Vector3(0, 0.8, 0)
		root.add_child(beam)
	else:
		# Broken pieces lying on the stone.
		var pieces := [
			[Vector3(-0.35, 0.12, 0.05), Vector3(0.5, 0.2, 0.26), 0.3],
			[Vector3(0.3, 0.1, -0.1), Vector3(0.45, 0.16, 0.24), -0.4],
			[Vector3(0.05, 0.08, 0.3), Vector3(0.3, 0.14, 0.2), 0.8],
			[Vector3(-0.1, 0.06, -0.3), Vector3(0.26, 0.1, 0.2), -0.7],
		]
		for pc in pieces:
			var piece := MeshInstance3D.new()
			var pm2 := BoxMesh.new()
			pm2.size = pc[1]
			pm2.material = mat
			piece.mesh = pm2
			piece.position = pc[0]
			piece.rotation.y = pc[2]
			root.add_child(piece)
	return root

func _process(delta: float) -> void:
	t += delta
	if water != null and water.visible:
		water_t += delta
		water.position.y = 1.2 - water_t * 1.2
		water.scale = Vector3(1.0 + water_t * 0.6, 1.0, 1.0)
		water_mat.albedo_color.a = maxf(0.0, 0.7 - water_t * 0.7)
		if water_t > 1.0:
			water.visible = false
