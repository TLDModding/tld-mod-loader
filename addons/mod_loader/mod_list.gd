extends Node

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModLoaderUserProfile = preload("res://addons/mod_loader/api/profile.gd")
const ModListWindow = preload("res://addons/mod_loader/mod_list_window.gd")
const ModsPage = preload("res://addons/mod_loader/mods_page.gd")

# Opens the list of mods. The game lists every action on its Controls page, so players can change the key there.

const ACTION := &"mod_list"
# The game leaves out its own Mods page if there is one with this id already.
const PAGE := "mods"
const PAGE_ORDER := 60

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

	_add_page()


# This has to be done before the main menu loads, which is when the game adds its own page.
func _add_page() -> void:
	var menu := get_node_or_null(^"/root/Menu")
	# These are the game's, so an update could change them. The game's own page is then shown as usual.
	if menu == null or not menu.has_method("add_page") or not menu.get("IN_MAIN") is int:
		ModLoaderLog.warning("The game's menu was not recognised, so the loader's mods are not on its Mods page.", "ModLoader:ModList")
		return
	menu.call("add_page", PAGE, "Mods", _make_page, PAGE_ORDER, menu.get("IN_MAIN"))


func _make_page() -> Control:
	return ModsPage.new(_active_at_start)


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
