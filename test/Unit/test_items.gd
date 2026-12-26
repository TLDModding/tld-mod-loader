extends GutTest

const ModLoaderItems = preload("res://addons/mod_loader/api/items.gd")
const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")
const ItemWorld = preload("res://addons/mod_loader/item_world.gd")
const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")

const MOD_ID := "test-mod1"
const MODEL := "user://test_item.glb"
const SCENE := "user://test_item.tscn"


# Stands in for the game's Saves.
class FakeSaves:
	extends Node
	signal upgrading(header: Dictionary, data: Dictionary)
	signal collecting(extra: Dictionary)
	var world: Node

	func get_game_root() -> Node:
		return world


func before_all() -> void:
	var root := Node3D.new()
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = BoxMesh.new()
	mesh_instance.position = Vector3(0, 2, 0)
	root.add_child(mesh_instance)

	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_scene(root, state)
	document.write_to_filesystem(state, MODEL)

	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = SphereShape3D.new()
	root.add_child(body)
	body.add_child(collider)
	for node: Node in [mesh_instance, body, collider]:
		node.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, SCENE)
	root.free()


func after_all() -> void:
	DirAccess.remove_absolute(MODEL)
	DirAccess.remove_absolute(SCENE)


func before_each() -> void:
	ModLoaderStore.is_initializing = true


func after_each() -> void:
	ModLoaderStore.is_initializing = false
	_forget_items()


func _forget_items() -> void:
	_ModLoaderItems._items.clear()
	_ModLoaderItems._by_scene_path.clear()


func _shapes(item: ModItem) -> Array:
	var node: Node = autofree(item.scene.instantiate())
	return node.find_children("*", "CollisionShape3D", true, false)


func test_registered_item_can_be_loaded_by_its_path() -> void:
	var item := ModLoaderItems.create(MOD_ID, "thing", MODEL)
	assert_true(item.register())
	_ModLoaderItems.build_scenes()

	assert_true(ResourceLoader.exists(item.get_scene_path()))
	var node: Node = autofree((load(item.get_scene_path()) as PackedScene).instantiate())
	assert_eq(node.scene_file_path, item.get_scene_path(), "The game tells items apart by this")
	assert_eq(node.find_children("*", "MeshInstance3D", true, false).size(), 1)


func test_paths_never_change() -> void:
	# Players' saves have these in them.
	var item := ModLoaderItems.create("TLDModding-Husky", "husky", MODEL)
	assert_eq(item.get_scene_path(), "res://mods-unpacked/TLDModding-Husky/items/item_husky/mod_item_a83e9c70ec.tscn")


func test_shape_is_made_around_the_model() -> void:
	var item := ModLoaderItems.create(MOD_ID, "thing", MODEL)
	item.register()
	_ModLoaderItems.build_scenes()

	var shapes := _shapes(item)
	assert_eq(shapes.size(), 1)
	var box: AABB = shapes[0].shape.get_debug_mesh().get_aabb()
	assert_almost_eq(box.get_center(), Vector3(0, 2, 0), Vector3.ONE * 0.01, "It follows where the mesh is in the model")
	assert_almost_eq(box.size, Vector3.ONE, Vector3.ONE * 0.02)


func test_own_shapes_of_a_scene_are_kept() -> void:
	var item := ModLoaderItems.create(MOD_ID, "thing", SCENE)
	item.register()
	_ModLoaderItems.build_scenes()

	var shapes := _shapes(item)
	assert_eq(shapes.size(), 1)
	assert_true(shapes[0].shape is SphereShape3D)


func test_with_collider_replaces_the_made_shape() -> void:
	var item := ModLoaderItems.create(MOD_ID, "thing", MODEL).with_collider(BoxShape3D.new(), Transform3D(Basis(), Vector3(0, 5, 0)))
	item.register()
	_ModLoaderItems.build_scenes()

	var shapes := _shapes(item)
	assert_eq(shapes.size(), 1)
	assert_true(shapes[0].shape is BoxShape3D)
	assert_eq(shapes[0].position, Vector3(0, 5, 0))


func test_wrong_items_are_refused() -> void:
	assert_false(ModLoaderItems.create("no-mod", "thing", MODEL).register(), "Unknown mod")
	assert_false(ModLoaderItems.create(MOD_ID, "Big Thing", MODEL).register(), "ID with a space")
	assert_false(ModLoaderItems.create(MOD_ID, "thing", "res://nothing.glb").register(), "No model")
	assert_true(ModLoaderItems.create(MOD_ID, "thing", MODEL).register())
	assert_false(ModLoaderItems.create(MOD_ID, "thing", MODEL).register(), "Same ID twice")

	ModLoaderStore.is_initializing = false
	assert_false(ModLoaderItems.create(MOD_ID, "late", MODEL).register(), "Too late")
	assert_push_error_count(5, "Each says why")


func test_body_gets_the_settings() -> void:
	var bouncy := PhysicsMaterial.new()
	var item := ModLoaderItems.create(MOD_ID, "thing", MODEL).with_name("My thing").with_mass(2.5).with_physics_material(bouncy)
	item.register()
	_ModLoaderItems.build_scenes()

	var body: RigidBody3D = autofree(RigidBody3D.new())
	_ModLoaderItems.set_up_body(body, item.get_scene_path())
	assert_eq(body.mass, 2.5)
	assert_eq(body.physics_material_override, bouncy)
	assert_eq(body.get_meta(&"display_name"), "My thing")


func test_other_items_are_left_alone() -> void:
	var body: RigidBody3D = autofree(RigidBody3D.new())
	body.mass = 7.0
	_ModLoaderItems.set_up_body(body, "res://assets/items/pickupable/elephant/elephant.tscn")
	assert_eq(body.mass, 7.0)
	assert_false(body.has_meta(&"display_name"))


func test_same_names_get_different_menu_labels() -> void:
	for id: String in ["one", "two"]:
		ModLoaderItems.create(MOD_ID, id, MODEL).with_name("Same").register()
	ModLoaderItems.create(MOD_ID, "three", MODEL).with_name("Other").register()
	_ModLoaderItems.build_scenes()

	var world: ItemWorld = autofree(ItemWorld.new())
	assert_eq(world._get_menu_labels().values(), ["Same (test-mod1/one)", "Same (test-mod1/two)", "Other"])


func test_missing_items_come_back_with_their_mod() -> void:
	var item := ModLoaderItems.create(MOD_ID, "thing", MODEL)
	var saves := FakeSaves.new()
	saves.name = "Saves"
	saves.world = autofree(Node.new())
	get_tree().root.add_child(saves)
	autofree(saves)
	var world: ItemWorld = add_child_autofree(ItemWorld.new())
	await wait_process_frames(3)

	# The mod is gone when this is loaded, and the game leaves its item out when it saves again.
	var entry := [item.get_scene_path(), item.get_node_name(), "thing_1", "."]
	var vanilla := ["res://assets/gone.tscn", "gone", "gone_1", "."]
	saves.upgrading.emit({}, {nodes = {"ItemKeeper": {data = {made = [entry, vanilla]}}}, extra = {}})
	var extra := {}
	saves.collecting.emit(extra)
	assert_eq(extra.get("mod_loader"), {missing_items = [entry]}, "Only items from mods are kept")

	# It is back for the next load.
	item.register()
	_ModLoaderItems.build_scenes()
	var made := []
	saves.upgrading.emit({}, {nodes = {"ItemKeeper": {data = {made = made}}}, extra = extra})
	assert_eq(made, [entry], "The game makes it again")
	var next_extra := {}
	saves.collecting.emit(next_extra)
	assert_eq(next_extra, {}, "Nothing is missing any more")


func test_missing_items_stay_out_of_other_worlds() -> void:
	var saves := FakeSaves.new()
	saves.name = "Saves"
	saves.world = autofree(Node.new())
	get_tree().root.add_child(saves)
	autofree(saves)
	add_child_autofree(ItemWorld.new())
	await wait_process_frames(3)

	var entry := [ModLoaderItems.create(MOD_ID, "thing", MODEL).get_scene_path(), "thing", "thing_1", "."]
	saves.upgrading.emit({}, {nodes = {"ItemKeeper": {data = {made = [entry]}}}, extra = {}})
	saves.world = autofree(Node.new())
	var extra := {}
	saves.collecting.emit(extra)
	assert_eq(extra, {})
