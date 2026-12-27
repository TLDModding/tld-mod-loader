extends Node3D

# On the top node of every custom item. The game builds a body around an item's scene in its own way, which changes between
# updates. Whatever it does, the scene ends up inside a body, so the item waits for that and then sets the body up itself.

const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED and get_parent() is RigidBody3D:
		_ModLoaderItems.set_up_body(get_parent() as RigidBody3D, scene_file_path)
