extends Node

# Finds out when worlds come and go, for the functions of mods in api/game.gd and api/saves.gd.

const ModLoaderGame = preload("res://addons/mod_loader/api/game.gd")
const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const _ModLoaderSaves = preload("res://addons/mod_loader/internal/saves.gd")

const LOG_NAME := "ModLoader:GameWatch"
# The main menu has this too, in its menu mode.
const WORLD := "res://addons/tld_items/tld_world.tscn"

# Null on the main menu.
var _world: Node
var _is_ready := false


func _ready() -> void:
	# The pause menu stops everything else.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)

	var saves := get_node_or_null(^"/root/Saves")
	var functions := {
		&"collecting": _ModLoaderSaves.on_collecting,
		&"opening": _ModLoaderSaves.on_opening,
		&"restoring": _ModLoaderSaves.on_restoring,
	}
	for signal_name: StringName in functions:
		if saves == null or not saves.has_signal(signal_name):
			ModLoaderLog.warning("The game's saves were not recognised, so mods can't keep data with them.", LOG_NAME)
			return
	for signal_name: StringName in functions:
		saves.connect(signal_name, functions[signal_name])


# Mods that change how the world is made need to know about it before it is.
func _on_node_added(node: Node) -> void:
	if node.scene_file_path == WORLD and not node.get("menu_mode"):
		_start(node)


func _process(_delta: float) -> void:
	if _is_ready or not ModLoaderGame.is_playing():
		return
	# In case an update gave the world another name. This is late, but better than never.
	if _world != ModLoaderGame.world():
		_start(ModLoaderGame.world())
	_is_ready = true
	_ModLoaderSaves.on_world_ready()
	ModLoaderGame._world_is_ready()


func _start(world: Node) -> void:
	# The next world can be there before the last one is gone.
	if _world:
		_on_world_left(_world)
	_world = world
	world.tree_exiting.connect(_on_world_left.bind(world), CONNECT_ONE_SHOT)
	var saves := get_node_or_null(^"/root/Saves")
	var is_from_save: bool = saves != null and saves.has_method("is_loading") and saves.call("is_loading")
	if not is_from_save and not _ModLoaderSaves._is_restored:
		_ModLoaderSaves.on_new_world()


func _on_world_left(world: Node) -> void:
	if world != _world:
		return
	_world = null
	_is_ready = false
	_ModLoaderSaves.on_world_left()
	ModLoaderGame._world_is_left()
