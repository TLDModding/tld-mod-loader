extends Node

# On items that spawned in a building. Those can share a place with one of the game's items, and two bodies inside each other
# get thrown apart. This moves the item on top of the others, right when the game lets go of it.

const NEAR := 3.0
const GAP := 0.02


func _physics_process(_delta: float) -> void:
	var body := get_parent() as RigidBody3D
	if body and body.freeze:
		return
	set_physics_process(false)
	queue_free()
	# The game puts this on items that came from a save, which are where they should be.
	if body and not body.has_meta(&"save_placed"):
		_lift_clear(body)


static func _lift_clear(body: RigidBody3D) -> void:
	var boxes := []
	for other in body.get_parent().get_children():
		if other is RigidBody3D and other != body and other.global_position.distance_to(body.global_position) < NEAR:
			boxes.append(get_box(other))
	# From the bottom up, so that it also clears a stack.
	boxes.sort_custom(func(a: AABB, b: AABB) -> bool: return a.end.y < b.end.y)

	var own_box := get_box(body)
	for box: AABB in boxes:
		if own_box.intersects(box):
			var lift := Vector3.UP * (box.end.y - own_box.position.y + GAP)
			own_box.position += lift
			body.global_position += lift
	body.reset_physics_interpolation()


# The space a body takes up.
static func get_box(body: Node3D) -> AABB:
	var box := AABB()
	for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
		if shape.shape == null or shape.disabled:
			continue
		var shape_box := shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		box = box.merge(shape_box) if box.has_volume() else shape_box
	return box
