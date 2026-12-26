extends Node

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModLoaderUserProfile = preload("res://addons/mod_loader/api/profile.gd")
const ModListWindow = preload("res://addons/mod_loader/mod_list_window.gd")

# Opens the list of mods. The game lists every action on its Controls page, so players can change the key there.

const ACTION := &"mod_list"

var _window: ModListWindow
# What each mod was set to when the game started, to tell which changes are still waiting for a restart.
var _active_at_start := {}


func _ready() -> void:
	# The pause menu stops everything else.
	process_mode = Node.PROCESS_MODE_ALWAYS

	for mod_id: String in ModLoaderStore.mod_data:
		_active_at_start[mod_id] = ModLoaderUserProfile.is_active_on_next_start(mod_id)

	# The loader starts before the game reads the player's saved keys, so a changed key is applied to this as well.
	if not InputMap.has_action(ACTION):
		var key := InputEventKey.new()
		key.physical_keycode = KEY_M
		InputMap.add_action(ACTION)
		InputMap.action_add_event(ACTION, key)


# Unhandled, so that typing in a text box doesn't open it. The exact match leaves Ctrl+M to the game, which mutes the sound with it.
func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_window) or not event.is_action_pressed(ACTION, false, true):
		return

	# Set while the game waits for the player to press a new key for something.
	var menu := get_node_or_null(^"/root/Menu")
	if menu and menu.get("capturing_input") == true:
		return

	get_viewport().set_input_as_handled()
	open()


func open() -> void:
	if is_instance_valid(_window):
		return
	_window = ModListWindow.new()
	_window.close_action = ACTION
	_window.active_at_start = _active_at_start
	# Last under the root, so that it gets Escape before the game's menu does.
	get_tree().root.add_child(_window)
	ModLoaderLog.debug("Opened the mod list", "ModLoader:ModList")
