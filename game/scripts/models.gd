extends RefCounted
# Loads a .glb model by name from res://models/ if it exists.
# Models are 1 unit = 1 metre, origin at the base centre, facing +Z.

const DIR := "res://models/"

static func load_model(model_name: String, dir := DIR) -> Node3D:
	if model_name == "":
		return null
	var path: String = dir + model_name + ".glb"
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is PackedScene:
			var node = res.instantiate()
			if node is Node3D:
				return node
			if node != null:
				node.queue_free()
	if FileAccess.file_exists(path):
		return _from_file(path)
	return null

static func _from_file(path: String) -> Node3D:
	# Works even if the .glb has not been imported by the editor yet.
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
	if err != OK:
		return null
	var scene = doc.generate_scene(state)
	if scene is Node3D:
		return scene
	if scene != null:
		scene.queue_free()
	return null

static func top_of(node: Node3D) -> float:
	# Highest point of the model's meshes, in the node's local space.
	if node == null:
		return 0.0
	return _top_in(node, Transform3D.IDENTITY)

static func _top_in(node: Node, xf: Transform3D) -> float:
	var top := 0.0
	if node is Node3D:
		xf = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var box := (node as MeshInstance3D).get_aabb()
		for i in 8:
			var y := (xf * box.get_endpoint(i)).y
			if y > top:
				top = y
	for child in node.get_children():
		var t := _top_in(child, xf)
		if t > top:
			top = t
	return top
