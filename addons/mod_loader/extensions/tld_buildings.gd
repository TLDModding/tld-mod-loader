extends "res://addons/tld_items/tld_buildings.gd"

const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")
const _ModLoaderItemLoot = preload("res://addons/mod_loader/internal/item_loot.gd")


# What to put in building j, and where. The game asks more than once, so the answer always has to be the same.
func _loot_plan(j: int) -> Array:
	var plan: Array = super(j)
	_ModLoaderItemLoot.add_to_plan(
		plan, _spawns, _kind(j),
		func(salt: int) -> float: return _rand(j, salt),
		_ModLoaderItemLoot.get_saved_names(self, "Building%d" % j)
	)
	return plan


# Puts one item in a building.
func _put(b: Node3D, holder: Node3D, maker: GDScript, spot_path: String, item_path: String, tag: String, rule: Dictionary = {}) -> void:
	super(b, holder, maker, spot_path, item_path, tag, rule)
	var item := _ModLoaderItems.find_by_scene_path(item_path)
	if item == null:
		return
	var body := holder.get_node_or_null(NodePath("%s_%s" % [item.get_node_name(), tag])) as RigidBody3D
	if body:
		_lift_clear(body, holder)


# Two items inside each other would be thrown apart. The game lets it down onto whatever is below it afterwards.
func _lift_clear(body: RigidBody3D, holder: Node3D) -> void:
	var others := holder.get_children().filter(func(other: Node) -> bool: return other is RigidBody3D and other != body)
	var boxes := others.map(func(other: Node) -> AABB: return _box_of(other))
	# From the bottom up, so that it also clears a stack.
	boxes.sort_custom(func(a: AABB, c: AABB) -> bool: return a.end.y < c.end.y)
	for box: AABB in boxes:
		var own_box := _box_of(body)
		if own_box.intersects(box):
			body.global_position.y += box.end.y - own_box.position.y + 0.02
	body.reset_physics_interpolation()
