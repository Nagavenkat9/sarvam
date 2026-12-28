extends CharacterBody3D
# The hero: walks with WASD and presses E near a clue or a person.

signal near_changed(target)

@export var speed := 2.8
@export var reach := 2.4
@export var cam: Camera3D

var near: Node = null
var frozen := false   # true while a cutscene plays

func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3.ZERO
	if cam != null:
		# Walk relative to the camera, on the ground plane.
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := cam.global_transform.basis.x
		right.y = 0.0
		right = right.normalized()
		dir = right * input.x + fwd * (-input.y)

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()

	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 12.0)

	_find_near()

func _find_near() -> void:
	var best: Node = null
	var best_dist := reach
	for node in get_tree().get_nodes_in_group("interactable"):
		if not node.can_use():
			continue
		var d := global_position.distance_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	if best != near:
		near = best
		near_changed.emit(near)

func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event.is_action_pressed("interact") and near != null:
		near.interact()
		get_viewport().set_input_as_handled()
