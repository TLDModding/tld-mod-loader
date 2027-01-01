extends VBoxContainer

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModLoaderUserProfile = preload("res://addons/mod_loader/api/profile.gd")
const ModData = preload("res://addons/mod_loader/resources/mod_data.gd")
const VersionCheck = preload("res://addons/mod_loader/version_check.gd")

# The loader's mods with a button to switch each, shown both in its own window and on the game's Mods page.

signal refreshed

const ORANGE := Color("f2a33a")
const GREEN := Color("7ac74f")
const RED := Color("f0605a")
const GREY := Color(1, 1, 1, 0.6)

# Both places can be open at once, so a change in one has to show in the other.
const GROUP := &"mod_loader_mod_lists"

# By mod id, what each mod was set to when the game started.
var active_at_start := {}

# One dictionary for each mod, with its mod, note and button. The button is null for a mod that can't be switched.
var _rows: Array[Dictionary] = []
var _restart_note: Label
var _restart_button: Button


func _init(p_active_at_start := {}) -> void:
	active_at_start = p_active_at_start


func _ready() -> void:
	add_to_group(GROUP)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var mods := _sorted_mods()
	for mod in mods:
		list.add_child(_row(mod))
	if mods.is_empty():
		list.add_child(_label("No mods installed.", 16, GREY))

	_restart_note = _wrapped("", 14, ORANGE)
	_restart_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_restart_note)

	_restart_button = _button("Restart now", _restart)
	_restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_restart_button)

	refresh()


# The buttons that can be used now, from top to bottom.
func get_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for row in _rows:
		if row.button:
			buttons.append(row.button)
	if _restart_button.visible:
		buttons.append(_restart_button)
	return buttons


# What to show for a mod: [status, colour, reason].
static func describe_status(mod: ModData) -> Array:
	if not mod.is_loadable:
		if not mod.start_errors.is_empty():
			return ["Failed to start", RED, "\n".join(mod.start_errors)]
		var reasons := mod.manifest.validation_messages_error + mod.load_errors
		if reasons.is_empty():
			reasons = _outdated_dependencies(mod)
			if ModLoaderStore.mod_missing_dependencies.has(mod.dir_name):
				reasons.append("It needs these mods, which are missing or not loaded: %s" % ", ".join(ModLoaderStore.mod_missing_dependencies[mod.dir_name]))
		return ["Not loaded", RED, "\n".join(reasons)]
	if not mod.is_active:
		return ["Disabled", GREY, ""]
	if not mod.start_errors.is_empty():
		return ["Started with errors", ORANGE, "\n".join(mod.start_errors)]
	return ["Loaded", GREEN, ""]


# A warning for a mod that is made for a newer loader, or an empty text. It is still loaded, because it may work anyway.
static func describe_loader_version(mod: ModData) -> String:
	var lowest := ""
	for version in mod.manifest.compatible_mod_loader_version:
		if lowest == "" or VersionCheck.is_newer(lowest, version):
			lowest = version
	if not VersionCheck.is_newer(lowest, ModLoaderStore.MODLOADER_VERSION):
		return ""
	return "It needs a newer mod loader: v%s, and you have v%s." % [lowest, ModLoaderStore.MODLOADER_VERSION]


static func _outdated_dependencies(mod: ModData) -> Array[String]:
	var reasons: Array[String] = []
	var outdated: Dictionary = ModLoaderStore.mod_outdated_dependencies.get(mod.dir_name, {})
	for id: String in outdated:
		var dependency: ModData = ModLoaderStore.mod_data[id]
		reasons.append("It needs %s v%s or newer, and you have v%s." % [display_name(dependency), outdated[id], dependency.manifest.version_number])
	return reasons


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
		lines.add_child(_wrapped(status[2], 14, status[1]))
	var loader_version := describe_loader_version(mod)
	if loader_version != "":
		lines.add_child(_wrapped(loader_version, 14, ORANGE))
	var note := _wrapped("", 14, ORANGE)
	lines.add_child(note)
	_rows.append({mod = mod, note = note, button = button})
	return row


# A mod with something wrong with it can't run either way. One that only misses another mod can.
func _can_switch(mod: ModData) -> bool:
	return not mod.is_locked and mod.load_errors.is_empty() and mod.manifest.validation_messages_error.is_empty()


func _switch(mod: ModData) -> void:
	var activate := not ModLoaderUserProfile.is_active_on_next_start(mod.dir_name)
	var is_saved := ModLoaderUserProfile.set_active_on_next_start(mod.dir_name, activate)
	get_tree().call_group(GROUP, &"refresh")
	if is_saved:
		ModLoaderLog.info("%s will be %s from the next start" % [mod.dir_name, "enabled" if activate else "disabled"], "ModLoader:ModList")
	else:
		_restart_note.text = "Your change could not be saved."
		_restart_note.show()


func _restart() -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


func refresh() -> void:
	var is_restart_needed := false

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

	# While playing, a button here could throw away progress that isn't saved yet.
	var menu := get_node_or_null(^"/root/Menu")
	var is_on_main_menu: bool = menu != null and menu.has_method("is_main_menu") and menu.call("is_main_menu")
	_restart_note.text = "Restart the game to apply your changes." + ("" if is_on_main_menu else " Save first.")
	_restart_note.visible = is_restart_needed
	_restart_button.visible = is_restart_needed and is_on_main_menu
	refreshed.emit()


# The mods it needs that are being switched off now. Ones that were off already are in its status.
func _needs_switched_off(mod: ModData) -> Array[String]:
	var found: Array[String] = []
	if not mod.is_loadable:
		return found
	for id in mod.manifest.dependencies:
		if ModLoaderStore.mod_data.has(id) and active_at_start.get(id, true) and not ModLoaderUserProfile.is_active_on_next_start(id):
			found.append(display_name(ModLoaderStore.mod_data[id]))
	return found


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
