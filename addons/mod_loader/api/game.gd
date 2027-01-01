extends Object
##
## This Class gives mods the parts of the game that most of them need.
##
## Use it instead of the game's own nodes, so that a game update can be handled in the loader, and not in every mod.[br]
## See docs/game-and-saves.md in the mod loader's repository for the full guide.

# Callables to call for each world. Used by internal/game_watch.gd as well, which finds out when that is.
static var _ready_functions: Array[Callable] = []
static var _left_functions: Array[Callable] = []
static var _is_world_ready := false


## Calls the function each time the player gets into a world, when the loading screen is gone and the save is back.
## If that is already the case, it is called right away too.[br]
## [br]
## [b]Examples:[/b][br]
## [codeblock]
## const ModLoaderGame := preload("res://addons/mod_loader/api/game.gd")
##
## func _ready() -> void:
##     ModLoaderGame.on_world_ready(_start)
## [/codeblock]
static func on_world_ready(function: Callable) -> void:
	_ready_functions.append(function)
	if _is_world_ready:
		function.call()


## Calls the function each time a world that was ready goes away: back to the main menu, to another save, or out of the game.[br]
## The things in the world are already being removed then, so this is for forgetting about them.
static func on_world_left(function: Callable) -> void:
	_left_functions.append(function)


## If the player is in a world. Not on the main menu or while loading, but also true while the game is paused.[br]
## [method player], [method camera] and [method world] are never null while this is true.
static func is_playing() -> bool:
	var menu := _node(^"Menu")
	if menu == null or not menu.has_method("is_main_menu") or menu.call("is_main_menu"):
		return false
	# The player is there before the loading screen is gone.
	for loading: Node in [_node(^"Core/CoreSettings"), _node(^"Saves")]:
		if loading and loading.has_method("is_loading") and loading.call("is_loading"):
			return false
	return world() != null and player() != null and camera() != null


## The player at this computer, or null. Never one of the others in multiplayer.
static func player() -> Node3D:
	var tree := _tree()
	return tree.get_first_node_in_group(&"player") as Node3D if tree else null


## What the player sees through, or null.
static func camera() -> Camera3D:
	var tree := _tree()
	return tree.root.get_camera_3d() if tree else null


## The scene that everything is in, or null. On the main menu it is the one behind the menu.
static func world() -> Node3D:
	var tree := _tree()
	return tree.current_scene as Node3D if tree else null


## The game keeps moving everything so that the player stays close to the middle of the world. This is how far it has moved.[br]
## Add it to a position before keeping that for later, and take it off again when using it.
static func world_offset() -> Vector3:
	var tree := _tree()
	var origin := tree.get_first_node_in_group(&"floating_origin") if tree else null
	return Vector3(origin.get("origin")) if origin and origin.get("origin") != null else Vector3.ZERO


## If this is multiplayer, as the host or as a guest.
static func is_online() -> bool:
	var net := _node(^"Net")
	return net != null and net.has_method("is_online") and net.call("is_online")


## If this is multiplayer and the others play in this player's world.
static func is_host() -> bool:
	var net := _node(^"Net")
	return net != null and net.has_method("is_hosting") and net.call("is_hosting")


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _node(path: NodePath) -> Node:
	var tree := _tree()
	return tree.root.get_node_or_null(path) if tree else null


static func _world_is_ready() -> void:
	_is_world_ready = true
	_call_all(_ready_functions)


static func _world_is_left() -> void:
	if not _is_world_ready:
		return
	_is_world_ready = false
	_call_all(_left_functions)


static func _call_all(functions: Array[Callable]) -> void:
	# A copy, because one of them could add another.
	for function: Callable in functions.duplicate():
		# What it belongs to can be gone by now.
		if function.is_valid():
			function.call()
		else:
			functions.erase(function)
