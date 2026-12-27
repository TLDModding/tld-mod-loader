extends CanvasLayer

# Messages over the menu that go away by themselves. They take no input, so they can't get in the way.

const SECONDS_SHOWN := 30.0

var _messages := VBoxContainer.new()


func _ready() -> void:
	layer = 128

	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.alignment = BoxContainer.ALIGNMENT_END
	_messages.add_theme_constant_override("separation", 12)
	add_child(_messages)

	# Narrow enough to stay clear of the menu's buttons on the left and the version on the right.
	_messages.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_messages.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_messages.grow_vertical = Control.GROW_DIRECTION_BEGIN


func add_message(text: String) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.95)
	style.border_color = Color("f2a33a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", style)
	_messages.add_child(panel)

	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	panel.add_child(label)

	get_tree().create_timer(SECONDS_SHOWN).timeout.connect(panel.queue_free)
