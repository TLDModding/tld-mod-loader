extends CanvasLayer

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModLoaderUserProfile = preload("res://addons/mod_loader/api/profile.gd")
const ModData = preload("res://addons/mod_loader/resources/mod_data.gd")

const ORANGE := Color("f2a33a")
const GREEN := Color("7ac74f")
const RED := Color("f0605a")
const GREY := Color(1, 1, 1, 0.6)

# Above the game's menu, which is on 110, and below its loading screens.
const LAYER := 112

var close_action: StringName
# By mod id, what each mod was set to when the game started.
var active_at_start := {}

var _focus_before: Control
# One dictionary for each mod, with its mod, note and button. The button is null for a mod that can't be switched.
var _rows: Array[Dictionary] = []
var _restart_note: Label
var _restart_button: Button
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
	panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.11, 0.97), ORANGE, 2, 20))
	margin.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var mods := _sorted_mods()
	var title := _label("Mods (%d)" % mods.size(), 26, ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_label("Mod loader v%s" % ModLoaderStore.MODLOADER_VERSION, 14, GREY))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for mod in mods:
		list.add_child(_row(mod))
	if mods.is_empty():
		list.add_child(_label("No mods installed.", 16, GREY))

	_restart_note = _wrapped("", 14, ORANGE)
	_restart_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_restart_note)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_restart_button = _button("Restart now", _restart)
	buttons.add_child(_restart_button)
	_close_button = _button("Close", close)
	buttons.add_child(_close_button)

	_refresh()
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


# What to show for a mod: [status, colour, reason].
static func describe_status(mod: ModData) -> Array:
	if not mod.is_loadable:
		var reasons := mod.manifest.validation_messages_error + mod.load_errors
		if reasons.is_empty() and ModLoaderStore.mod_missing_dependencies.has(mod.dir_name):
			reasons.append("It needs these mods, which are missing or not loaded: %s" % ", ".join(ModLoaderStore.mod_missing_dependencies[mod.dir_name]))
		return ["Not loaded", RED, "\n".join(reasons)]
	if not mod.is_active:
		return ["Disabled", GREY, ""]
	return ["Loaded", GREEN, ""]


static func display_name(mod: ModData) -> String:
	if mod.manifest.name != "":
		return mod.manifest.name
	return mod.zip_name if mod.zip_name != "" else mod.dir_name


func _sorted_mods() -> Array:
	var mods := ModLoaderStore.mod_data.values()
	mods.sort_custom(func(a: ModData, b: ModData) -> bool: return display_name(a).naturalnocasecmp_to(display_name(b)) < 0)
	return mods


func _row(mod: ModData) -> Control:
	var status := describe_status(mod)

	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.06), status[1], 0, 12))
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(lines)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_theme_constant_override("separation", 12)
	lines.add_child(top)
	var title := _label(display_name(mod), 18, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(title)
	top.add_child(_label(status[0], 16, status[1]))
	var button: Button = null
	if _can_switch(mod):
		button = _button("", _switch.bind(mod))
		button.custom_minimum_size = Vector2(90, 30)
		top.add_child(button)

	if not mod.manifest.has_parsing_failed:
		var details := "v%s" % mod.manifest.version_number
		if not mod.manifest.authors.is_empty():
			details += " by %s" % ", ".join(mod.manifest.authors)
		lines.add_child(_wrapped(details, 14, GREY))
		if mod.manifest.description != "":
			lines.add_child(_wrapped(mod.manifest.description, 14, Color(1, 1, 1, 0.85)))
	if status[2] != "":
		lines.add_child(_wrapped(status[2], 14, RED))
	var note := _wrapped("", 14, ORANGE)
	lines.add_child(note)
	_rows.append({mod = mod, note = note, button = button})
	return row


# A mod with something wrong with it can't run either way. One that only misses another mod can.
func _can_switch(mod: ModData) -> bool:
	return not mod.is_locked and mod.load_errors.is_empty() and mod.manifest.validation_messages_error.is_empty()


func _switch(mod: ModData) -> void:
	var activate := not ModLoaderUserProfile.is_active_on_next_start(mod.dir_name)
	if ModLoaderUserProfile.set_active_on_next_start(mod.dir_name, activate):
		ModLoaderLog.info("%s will be %s from the next start" % [mod.dir_name, "enabled" if activate else "disabled"], "ModLoader:ModList")
		_refresh()
	else:
		_refresh()
		_restart_note.text = "Your change could not be saved."
		_restart_note.show()


func _restart() -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


func _refresh() -> void:
	var is_restart_needed := false
	var focusable: Array[Button] = []

	for row in _rows:
		var mod: ModData = row.mod
		var is_on := ModLoaderUserProfile.is_active_on_next_start(mod.dir_name)
		var is_changed: bool = is_on != active_at_start.get(mod.dir_name, is_on)
		is_restart_needed = is_restart_needed or is_changed

		var notes: Array[String] = []
		if is_changed:
			notes.append("Will be %s after a restart." % ("enabled" if is_on else "disabled"))
		if is_on:
			var switched_off := _needs_switched_off(mod)
			if not switched_off.is_empty():
				notes.append("Won't load after a restart, because it needs %s." % ", ".join(switched_off))
		row.note.text = " ".join(notes)
		row.note.visible = not notes.is_empty()

		if row.button:
			row.button.text = "Undo" if is_changed else "Disable" if is_on else "Enable"
			focusable.append(row.button)

	# While playing, a button here could throw away progress that isn't saved yet.
	var menu := get_node_or_null(^"/root/Menu")
	var is_on_main_menu: bool = menu != null and menu.has_method("is_main_menu") and menu.call("is_main_menu")
	_restart_note.text = "Restart the game to apply your changes." + ("" if is_on_main_menu else " Save first.")
	_restart_note.visible = is_restart_needed
	_restart_button.visible = is_restart_needed and is_on_main_menu
	if _restart_button.visible:
		focusable.append(_restart_button)
	focusable.append(_close_button)
	_link_focus(focusable)


# The mods it needs that are being switched off now. Ones that were off already are in its status.
func _needs_switched_off(mod: ModData) -> Array[String]:
	var found: Array[String] = []
	if not mod.is_loadable:
		return found
	for id in mod.manifest.dependencies:
		if ModLoaderStore.mod_data.has(id) and active_at_start.get(id, true) and not ModLoaderUserProfile.is_active_on_next_start(id):
			found.append(display_name(ModLoaderStore.mod_data[id]))
	return found


# The arrow keys and Tab go around these, and would otherwise move on to the menu behind this.
func _link_focus(controls: Array[Button]) -> void:
	for i in controls.size():
		var before := controls[i - 1].get_path()
		var after := controls[(i + 1) % controls.size()].get_path()
		for side: Side in [SIDE_LEFT, SIDE_TOP]:
			controls[i].set_focus_neighbor(side, before)
		for side: Side in [SIDE_RIGHT, SIDE_BOTTOM]:
			controls[i].set_focus_neighbor(side, after)
		controls[i].focus_previous = before
		controls[i].focus_next = after


func _button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(140, 36)
	button.pressed.connect(on_pressed)
	return button


func _wrapped(text: String, size: int, color: Color) -> Label:
	var label := _label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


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
