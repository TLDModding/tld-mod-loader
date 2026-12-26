extends Node

const LOG_NAME := "TLDModding-HelloWorld"


func _ready() -> void:
	# Its own layer, so it is drawn over the menu and stays when the scene changes.
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)

	var panel := PanelContainer.new()
	# Top centre, clear of the menu's buttons on the left and the game's title on the right.
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 24)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# The panel only shows text, so clicks go through to the game.
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.9)
	style.border_color = Color("f2a33a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lines)
	lines.add_child(_label("Hello World", 32, Color("f2a33a")))
	lines.add_child(_label("The TLD mod loader works", 18, Color.WHITE))
	lines.add_child(_label("Game version %s" % _game_version(), 14, Color(1, 1, 1, 0.6)))

	print("%s: panel added" % LOG_NAME)


# The build the corner of the menu shows. Core.version() can stay the same from one build to the next.
func _game_version() -> String:
	var build := FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges()
	return build if build != "" else Core.version()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
