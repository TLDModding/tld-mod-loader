extends Node

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")
const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")

# Adds the custom items to the game's dev spawn menu, and keeps the ones in saves whose mod is missing.

const LOG_NAME := "ModLoader:ItemWorld"

const MENU_CATEGORY := "Mods"
const ICONS := "res://addons/tld_items/icons/tld_icons.gd"
# The game numbers its icons from 0, and has a few hundred.
const FIRST_ICON := 1_000_000
const MODS_DIR := "res://mods-unpacked/"
const ITEM_KEEPER := "ItemKeeper"
# Where our part of a save is.
const SAVE_KEY := "mod_loader"

# Items in the current save that can't be made without their mod: [scene path, item name, node name, parent path], like the game saves them.
var _missing := []
# The world they belong to, so they don't end up in the save of another one.
var _missing_world_id := 0


func _ready() -> void:
	# The menu can be opened, and the game saved, while it is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

	# The loader starts before the game's own nodes exist.
	await get_tree().process_frame

	var saves := get_node_or_null(^"/root/Saves")
	# These are the game's, so an update could rename them.
	if saves and saves.has_signal("upgrading") and saves.has_signal("collecting") and saves.has_method("get_game_root"):
		saves.connect("upgrading", _on_save_loading)
		saves.connect("collecting", _on_saving)
	else:
		ModLoaderLog.warning("The game's saves were not recognised, so items from removed mods will be lost.", LOG_NAME)

	if _ModLoaderItems.get_all().is_empty():
		return
	var menu := get_node_or_null(^"/root/Menu")
	if menu == null or not menu.has_method("add_spawnable"):
		ModLoaderLog.warning("The game's menu was not recognised, so custom items are not in the spawn menu.", LOG_NAME)
		return
	var labels := _get_menu_labels()
	for item: ModItem in labels:
		menu.call("add_spawnable", labels[item], _make_item.bind(item), MENU_CATEGORY)
	_make_icons(menu, labels)


# The menu replaces a thing when another is added with the same label, so items with the same name also get their mod's.
func _get_menu_labels() -> Dictionary:
	var items := _ModLoaderItems.get_all()
	var labels := {}
	for item: ModItem in items:
		var is_shared := items.any(func(other: ModItem) -> bool: return other != item and other.display_name == item.display_name)
		labels[item] = "%s (%s)" % [item.display_name, item.get_full_id()] if is_shared else item.display_name
	return labels


# Goes through the world's own way of making items, which also saves them and shows them to other players.
func _make_item(item: ModItem) -> Node3D:
	var world := get_tree().current_scene
	if world == null or not world.has_method("_item_maker"):
		ModLoaderLog.warning("Custom items can only be spawned in the game's world.", LOG_NAME)
		return null
	return (world.call("_item_maker", item.get_scene_path(), item.get_node_name()) as Callable).call()


# The game only has ready-made icons. Its own icon maker is still there though, so this has it draw ours and adds them to the others.
func _make_icons(menu: Node, labels: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(ICONS):
		return
	var tools: Variant = menu.get("dev_tools")
	var maker: Variant = tools.get("icons") if tools is Node else null
	var icons := load(ICONS) as GDScript
	if not maker is Node or not maker.has_method("_make") or not maker.get("_icons") is Dictionary or not icons.has_method("_load"):
		ModLoaderLog.warning("The game's icons were not recognised, so custom items have none.", LOG_NAME)
		return

	icons.call("_load")
	var pictures: Variant = icons.get("_pics")
	var textures: Variant = icons.get("_made")
	if not pictures is Dictionary or not textures is Dictionary:
		return
	if not pictures.has("keys"):
		pictures["keys"] = {}

	var number := FIRST_ICON
	for item: ModItem in labels:
		# The maker also saves the icon to a file with this name.
		await maker.call("_make", item.get_node_name(), item.scene)
		var texture: Texture2D = maker.get("_icons").get(item.get_node_name())
		if texture == null:
			continue
		var menu_key := "%s|%s" % [labels[item], MENU_CATEGORY]
		textures[number] = texture
		pictures["keys"]["S:" + menu_key] = number
		# This one is for the item in the player's hands.
		pictures["keys"]["P:" + item.get_scene_path()] = number
		number += 1
		# Updates the spawn menu if it is already open.
		if maker.has_signal("icon_ready"):
			maker.emit_signal("icon_ready", menu_key, texture)


# Runs before the game makes the items in a save. The game skips the ones it can't make, and would leave them out of the next save.
func _on_save_loading(_header: Dictionary, data: Dictionary) -> void:
	_missing = []
	var world: Node = get_node(^"/root/Saves").call("get_game_root")
	_missing_world_id = world.get_instance_id() if world else 0

	var extra: Variant = data.get("extra")
	var ours: Variant = extra.get(SAVE_KEY) if extra is Dictionary else null
	var waiting: Array = ours.get("missing_items", []) if ours is Dictionary else []

	# Back with the others, so the game makes them if their mod has returned.
	var made := _get_made_items(data)
	for entry: Variant in waiting:
		if not made.has(entry):
			made.append(entry)

	for entry: Variant in made:
		if entry is Array and entry.size() >= 4 and str(entry[0]).begins_with(MODS_DIR) and not ResourceLoader.exists(str(entry[0])):
			_missing.append(entry)
	if not _missing.is_empty():
		ModLoaderLog.warning("This save has %s items from mods that are not running. They will come back when the mods do." % _missing.size(), LOG_NAME)


# The game's own list of made items in a save. Changes to it affect what gets made.
func _get_made_items(data: Dictionary) -> Array:
	var nodes: Variant = data.get("nodes")
	if nodes is Dictionary:
		for id: String in nodes:
			if id.get_file() != ITEM_KEEPER or not nodes[id] is Dictionary:
				continue
			var keeper: Variant = nodes[id].get("data")
			if keeper is Dictionary and keeper.get("made") is Array:
				return keeper["made"]
	return []


func _on_saving(extra: Dictionary) -> void:
	var world: Node = get_node(^"/root/Saves").call("get_game_root")
	if not _missing.is_empty() and world and world.get_instance_id() == _missing_world_id:
		extra[SAVE_KEY] = {missing_items = _missing}
