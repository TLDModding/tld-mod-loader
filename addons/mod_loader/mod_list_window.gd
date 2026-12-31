extends CanvasLayer

const ModListView = preload("res://addons/mod_loader/mod_list_view.gd")

# Above the game's menu, which is on 110, and below its loading screens.
const LAYER := 112

var close_action: StringName
# By mod id, what each mod was set to when the game started.
var active_at_start := {}

var _focus_before: Control
var _view: ModListView
var _close_button: Button


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_focus_before = get_viewport().gui_get_focus_owner()

	# Covers the screen, so that clicks don't reach the menu behind it.
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 60)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 700
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.11, 0.97), ModListView.ORANGE, 2, 20))
	margin.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := _label("Mods (%d)" % ModLoaderStore.mod_data.size(), 26, ModListView.ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_label("Mod loader v%s" % ModLoaderStore.MODLOADER_VERSION, 14, ModListView.GREY))

	_view = ModListView.new(active_at_start)
	column.add_child(_view)

	_close_button = Button.new()
	_close_button.text = "Close"
	_close_button.custom_minimum_size = Vector2(140, 36)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close)
	column.add_child(_close_button)

	_view.refreshed.connect(_link_focus)
	_link_focus()
	_close_button.grab_focus()

	var core := get_node_or_null(^"/root/Core")
	if core and core.has_method("request_free_mouse"):
		core.call("request_free_mouse", self)


func _exit_tree() -> void:
	var core := get_node_or_null(^"/root/Core")
	if core and core.has_method("release_free_mouse"):
		core.call("release_free_mouse", self)


func _input(event: InputEvent) -> void:
	for action: StringName in [&"ui_cancel", &"menu", close_action]:
		if InputMap.has_action(action) and event.is_action_pressed(action, false, true):
			get_viewport().set_input_as_handled()
			close()
			return


func close() -> void:
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	queue_free()


# The arrow keys and Tab go around these, and would otherwise move on to the menu behind this.
func _link_focus() -> void:
	var controls := _view.get_buttons()
	controls.append(_close_button)
	for i in controls.size():
		var before := controls[i - 1].get_path()
		var after := controls[(i + 1) % controls.size()].get_path()
		for side: Side in [SIDE_LEFT, SIDE_TOP]:
			controls[i].set_focus_neighbor(side, before)
		for side: Side in [SIDE_RIGHT, SIDE_BOTTOM]:
			controls[i].set_focus_neighbor(side, after)
		controls[i].focus_previous = before
		controls[i].focus_next = after


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _box(background: Color, border: Color, border_width: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(padding)
	return style
