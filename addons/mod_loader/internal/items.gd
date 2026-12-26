extends Object

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")
const _ModLoaderItemLoot = preload("res://addons/mod_loader/internal/item_loot.gd")
const _ModLoaderScriptExtension = preload("res://addons/mod_loader/internal/script_extension.gd")

# This Class keeps the custom items that mods register, and turns each into a scene the game can use like one of its own.
# Currently all of the included functions are internal and should only be used by the mod loader itself.
# Functions with external use are exposed through api/items.gd.

const LOG_NAME := "ModLoader:Items"

const ATTACHABLE := "res://addons/tld_items/tld_attachable.gd"
const SPAWNS := "res://addons/tld_items/tld_building_spawns.json"

# Our extensions of the game's scripts, and the functions each needs to find there.
const EXTENSIONS := {
	"res://addons/mod_loader/extensions/tld_start_items.gd": ["res://addons/tld_items/tld_start_items.gd", ["make_prop"]],
	"res://addons/mod_loader/extensions/tld_buildings.gd": ["res://addons/tld_items/tld_buildings.gd", ["_loot_plan", "_kind", "_rand", "_put", "_box_of"]],
}

# By full ID, in the order they were registered.
static var _items := {}
static var _by_scene_path := {}


static func register(item: ModItem) -> bool:
	var problem := _find_problem(item)
	if problem != "":
		ModLoaderLog.error("The item \"%s\" was not added: %s" % [item.get_full_id(), problem], LOG_NAME)
		return false

	_items[item.get_full_id()] = item
	ModLoaderLog.debug("Registered the item \"%s\"" % item.get_full_id(), LOG_NAME)
	return true


static func _find_problem(item: ModItem) -> String:
	if not ModLoaderStore.is_initializing:
		return "items have to be registered in _init() of mod_main.gd."
	if not ModLoaderStore.mod_data.has(item.mod_id):
		return "there is no mod with the ID \"%s\"." % item.mod_id
	if RegEx.create_from_string("^[a-z0-9_]+$").search(item.item_id) == null:
		return "its ID can only have lower case letters, numbers and underscores."
	if _items.has(item.get_full_id()):
		return "this mod already has an item with that ID."
	if not (ResourceLoader.exists(item.model_path) or FileAccess.file_exists(item.model_path)):
		return "its model \"%s\" does not exist." % item.model_path
	return ""


# The items that can be used. Empty until build_scenes() has run.
static func get_all() -> Array:
	return _by_scene_path.values()


static func find_by_scene_path(path: String) -> ModItem:
	return _by_scene_path.get(path)


# Has to run before anything else loads the game's scripts, or they keep using the originals.
static func apply_extensions() -> void:
	if _items.is_empty():
		return
	for extension_path: String in EXTENSIONS:
		var target: String = EXTENSIONS[extension_path][0]
		if _has_methods(target, EXTENSIONS[extension_path][1]) and _compiles(extension_path):
			_ModLoaderScriptExtension.apply_extension(extension_path)
		else:
			ModLoaderLog.error("This version of the game has a different \"%s\", so custom items will not fully work." % target, LOG_NAME)


# Extending a script without the functions we call would break the script for the game too.
static func _has_methods(script_path: String, methods: Array) -> bool:
	if not ResourceLoader.exists(script_path):
		return false
	var script := load(script_path) as Script
	if script == null:
		return false
	var found := script.get_script_method_list().map(func(method: Dictionary) -> String: return method.name)
	return methods.all(func(method: String) -> bool: return found.has(method))


# It doesn't if the game has changed what one of the functions takes.
static func _compiles(script_path: String) -> bool:
	var script := load(script_path) as GDScript
	return script != null and script.can_instantiate()


# Runs after all script extensions, because a mod's scene can use the game's scripts.
static func build_scenes() -> void:
	for item: ModItem in _items.values():
		item.scene = _build_scene(item)
		if item.scene == null:
			ModLoaderLog.error("The item \"%s\" was not added: its model \"%s\" could not be loaded." % [item.get_full_id(), item.model_path], LOG_NAME)
			continue
		# From here on the game can load the scene by its path, although there is no such file.
		item.scene.take_over_path(item.get_scene_path())
		_by_scene_path[item.get_scene_path()] = item
		ModLoaderLog.info("Added the item \"%s\"" % item.get_full_id(), LOG_NAME)

	if not _items.is_empty():
		_check_spawn_names()


static func _build_scene(item: ModItem) -> PackedScene:
	var model := _load_model(item.model_path)
	if model == null:
		return null

	var root := Node3D.new()
	root.name = item.get_node_name()
	root.add_child(model)
	_set_owner(model, root)

	var shapes := item.colliders
	if shapes.is_empty() and model.find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := _make_shape(root)
		if shape:
			shapes = [[shape, Transform3D.IDENTITY]]
		else:
			ModLoaderLog.warning("No collision shape could be made for the item \"%s\", so the game will use a box." % item.get_full_id(), LOG_NAME)

	if not shapes.is_empty():
		# The game moves these over to the item's real body, and throws this one away.
		var body := StaticBody3D.new()
		body.name = "ItemColliders"
		root.add_child(body)
		body.owner = root
		for shape: Array in shapes:
			var collider := CollisionShape3D.new()
			collider.shape = shape[0]
			collider.transform = shape[1]
			body.add_child(collider)
			collider.owner = root

	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	return scene if error == OK else null


static func _load_model(path: String) -> Node3D:
	var node: Node
	# Models that went through Godot's importer are scenes already. Others are read as they are.
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		node = scene.instantiate() if scene else null
	elif path.get_extension().to_lower() == "glb":
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) == OK:
			node = document.generate_scene(state)

	if node == null or node is Node3D:
		return node
	node.free()
	return null


# Only nodes with an owner are kept when a scene is packed.
static func _set_owner(node: Node, owner: Node) -> void:
	node.owner = owner
	# The insides of a scene file are kept by that file.
	if node.scene_file_path != "":
		return
	for child in node.get_children():
		_set_owner(child, owner)


# One shape that wraps around the whole model.
static func _make_shape(root: Node3D) -> Shape3D:
	var faces := PackedVector3Array()
	for mesh_instance: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh_instance.mesh:
			faces.append_array(_transform_to(root, mesh_instance) * mesh_instance.mesh.get_faces())
	if faces.is_empty():
		return null

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh.create_convex_shape(true, true)


static func _transform_to(root: Node, node: Node) -> Transform3D:
	var transform := Transform3D.IDENTITY
	while node != root:
		if node is Node3D:
			transform = (node as Node3D).transform * transform
		node = node.get_parent()
	return transform


# A misspelt name would otherwise just never spawn anything.
static func _check_spawn_names() -> void:
	if not FileAccess.file_exists(SPAWNS):
		return
	var spawns: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPAWNS))
	if not spawns is Dictionary:
		return
	for item: ModItem in _items.values():
		for unknown: String in _ModLoaderItemLoot.find_unknown_names(item, spawns):
			ModLoaderLog.warning("The item \"%s\" should spawn with \"%s\", which is not in any of the game's buildings." % [item.get_full_id(), unknown], LOG_NAME)


# Called for everything the game turns into a loose item.
static func set_up_body(body: RigidBody3D, scene_path: String) -> void:
	var item := find_by_scene_path(scene_path)
	if item == null:
		return

	body.set_meta(&"display_name", item.display_name)
	if item.mass > 0.0:
		body.mass = item.mass
	if item.physics_material:
		body.physics_material_override = item.physics_material
	if item.is_attachable and ResourceLoader.exists(ATTACHABLE):
		var attachable: Node = (load(ATTACHABLE) as GDScript).new()
		attachable.set("rigid", not item.swings)
		body.add_child(attachable)
