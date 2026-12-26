extends CanvasLayer

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")

# The loader's version on the main menu and the pause menu, just above the game's own, so a player's screenshot shows both.

var _menu: Node


func _ready() -> void:
	hide()

	var label := Label.new()
	label.text = "Mod loader v%s" % ModLoaderStore.MODLOADER_VERSION
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.offset_left = -420.0
	label.offset_right = -14.0
	label.offset_top = -60.0
	label.offset_bottom = -36.0

	# The loader starts before the game's menu exists.
	await get_tree().process_frame

	_menu = get_node_or_null(^"/root/Menu")
	# These are the game's, so an update could rename them. Losing the label is better than an error.
	if _menu == null or not (_menu.has_method("is_open") and _menu.has_signal("opened") and _menu.has_signal("closed")):
		ModLoaderLog.warning("The game's menu was not recognised, so the loader version is not shown on it.", "ModLoader:MenuVersion")
		queue_free()
		return

	# In front of the menu, because the pause menu darkens everything behind it.
	var menu_layer := _menu.get_node_or_null(^"MenuLayer") as CanvasLayer
	if menu_layer:
		layer = menu_layer.layer + 1

	_menu.connect("opened", _refresh)
	_menu.connect("closed", _refresh)
	_refresh()


func _refresh() -> void:
	visible = _menu.call("is_open")
