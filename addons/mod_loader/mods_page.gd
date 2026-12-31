extends VBoxContainer

const ModListView = preload("res://addons/mod_loader/mod_list_view.gd")

# The page behind the game's Mods button: the loader's mods on one tab, and the game's own page on the other.

# Loaded only once it is needed, because the game could move it in an update and the loader has to work without it.
const GAME_PAGE := "res://addons/tld_items/tld_mods_page.gd"

var _loader_page: ModListView
# Null when the game has none that can be used.
var _game_page: Control
var _loader_tab: Button
var _game_tab: Button
var _last_note := ""


func _init(active_at_start := {}, game_page_path := GAME_PAGE) -> void:
	name = "ModLoaderModsPage"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	# After the game's page has written its note, so that _process never lets the unwanted lines be seen.
	process_priority = 100

	_loader_page = ModListView.new(active_at_start)
	_game_page = _make_game_page(game_page_path)

	if _game_page:
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 12)
		add_child(tabs)
		var group := ButtonGroup.new()
		_loader_tab = _tab("Loader mods", group)
		_game_tab = _tab("Game mods", group)
		_loader_tab.tooltip_text = "Mods for the mod loader, which come as zips."
		_game_tab.tooltip_text = "Mods for the game itself, which come as folders."
		tabs.add_child(_loader_tab)
		tabs.add_child(_game_tab)
		_loader_tab.button_pressed = true
		_game_tab.toggled.connect(_show_game_page)

	add_child(_loader_page)
	if _game_page:
		_game_page.hide()
		add_child(_game_page)


# The game's menu calls this each time the page is opened.
func on_shown() -> void:
	if _loader_page.is_node_ready():
		_loader_page.refresh()
	if _game_page and _game_page.visible:
		_refresh_game_page()


func _process(_delta: float) -> void:
	if _game_page and _game_page.is_visible_in_tree():
		_clean_note()


static func _make_game_page(path: String) -> Control:
	if not ResourceLoader.exists(path):
		return null
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		return null
	var page: Variant = script.new()
	if page is Control:
		return page
	if page is Node:
		page.free()
	return null


func _tab(text: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = group
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _show_game_page(is_shown: bool) -> void:
	_game_page.visible = is_shown
	_loader_page.visible = not is_shown
	if is_shown:
		_refresh_game_page()


func _refresh_game_page() -> void:
	if _game_page.has_method("on_shown"):
		_game_page.call("on_shown")
	_clean_note()


# The game tells players to unpack every zip in the mods folder. The loader can't find its mods once they are unpacked.
func _clean_note() -> void:
	var note := _game_page.get("note") as Label
	if note == null or note.text == _last_note:
		return

	var kept: Array[String] = []
	for line in note.text.split("\n"):
		if not _is_about_loader_mod(line):
			kept.append(line)
	_last_note = "\n".join(kept)
	if note.text != _last_note:
		note.text = _last_note
		note.visible = _last_note != ""


static func _is_about_loader_mod(line: String) -> bool:
	for mod in ModLoaderStore.mod_data.values():
		# A zip without a loader mod in it has no folder name, and is one that does have to be unpacked.
		if mod.dir_name != "" and mod.zip_path != "" and line.begins_with(mod.zip_path.get_file() + " is packed"):
			return true
	return false
