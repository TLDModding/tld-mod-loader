extends "res://addons/tld_items/tld_start_items.gd"

const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")


# The game makes all of its loose items with this.
static func make_prop(parent: Node3D, item: Node3D, save_name: String) -> RigidBody3D:
	var scene_path := item.scene_file_path
	var body: RigidBody3D = super(parent, item, save_name)
	if body:
		_ModLoaderItems.set_up_body(body, scene_path)
	return body
