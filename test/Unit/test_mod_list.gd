extends GutTest

const ModList = preload("res://addons/mod_loader/mod_list.gd")
const ModLoaderUserProfile = preload("res://addons/mod_loader/api/profile.gd")
const ModUserProfile = preload("res://addons/mod_loader/resources/mod_user_profile.gd")
const _ModLoaderDependency = preload("res://addons/mod_loader/internal/dependency.gd")
const ModListWindow = preload("res://addons/mod_loader/mod_list_window.gd")
const ModListView = preload("res://addons/mod_loader/mod_list_view.gd")
const ModData = preload("res://addons/mod_loader/resources/mod_data.gd")
const ModManifest = preload("res://addons/mod_loader/resources/mod_manifest.gd")
const _ModLoaderFile = preload("res://addons/mod_loader/internal/file.gd")

const RESTART_SCENE := "res://addons/mod_loader/restart_notification.tscn"
# The game's own, in alapok_menu/menu.gd.
const GAME_MENU_LAYER := 110

var _mods_before := {}
var _profiles_before := {}
var _profile_before: ModUserProfile


func before_each() -> void:
	_mods_before = ModLoaderStore.mod_data.duplicate()
	_profiles_before = ModLoaderStore.user_profiles.duplicate()
	_profile_before = ModLoaderStore.current_user_profile


func after_each() -> void:
	ModLoaderStore.mod_data.assign(_mods_before)
	ModLoaderStore.user_profiles.assign(_profiles_before)
	ModLoaderStore.current_user_profile = _profile_before
	ModLoaderStore.mod_missing_dependencies.clear()
	ModLoaderStore.mod_outdated_dependencies.clear()
	for child in get_tree().root.get_children():
		if child is ModListWindow:
			child.free()


func _windows() -> Array:
	return get_tree().root.get_children().filter(func(child: Node) -> bool: return child is ModListWindow and not child.is_queued_for_deletion())


func _press(keycode: Key, ctrl := false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.keycode = keycode
		event.ctrl_pressed = ctrl
		# What makes a text box take it as typing.
		event.unicode = 0 if ctrl or keycode == KEY_ESCAPE else String.chr(keycode).to_lower().unicode_at(0)
		event.pressed = pressed
		get_tree().root.push_input(event)


func _mod(folder: String) -> ModData:
	var path := "res://mods-unpacked/%s/" % folder
	return ModData.new(ModManifest.new(_ModLoaderFile.load_manifest_file(path), path), path)


func test_m_opens_and_closes_it() -> void:
	add_child_autofree(ModList.new())

	_press(KEY_M)
	assert_eq(_windows().size(), 1)
	_press(KEY_M)
	assert_eq(_windows().size(), 0)


func test_escape_closes_it() -> void:
	add_child_autofree(ModList.new())

	_press(KEY_M)
	_press(KEY_ESCAPE)
	assert_eq(_windows().size(), 0)


func test_ctrl_m_is_left_to_the_game() -> void:
	add_child_autofree(ModList.new())

	_press(KEY_M, true)
	assert_eq(_windows().size(), 0)


func test_typing_an_m_does_not_open_it() -> void:
	add_child_autofree(ModList.new())
	var box: LineEdit = add_child_autofree(LineEdit.new())
	box.grab_focus()
	box.edit()

	_press(KEY_M)
	assert_eq(_windows().size(), 0)
	assert_eq(box.text, "m")


func test_it_and_the_restart_message_are_in_front_of_the_menu() -> void:
	var restart: CanvasLayer = autofree(load(RESTART_SCENE).instantiate())

	assert_gt(ModListWindow.LAYER, GAME_MENU_LAYER)
	assert_gt(restart.layer, ModListWindow.LAYER)


func test_status_of_each_mod() -> void:
	var mod := _mod("test-mod1")
	mod.is_loadable = true
	mod.is_active = true
	assert_eq(ModListView.describe_status(mod)[0], "Loaded")

	mod.is_active = false
	assert_eq(ModListView.describe_status(mod)[0], "Disabled")

	mod.is_loadable = false
	mod.load_errors.assign(["It is broken"])
	assert_eq(ModListView.describe_status(mod)[0], "Not loaded")
	assert_string_contains(ModListView.describe_status(mod)[2], "It is broken")


func test_a_missing_dependency_is_named() -> void:
	var mod := _mod("test-mod1")
	mod.is_loadable = false
	mod.load_errors.clear()
	mod.manifest.validation_messages_error.clear()
	mod.dir_name = "Test-Needy"
	ModLoaderStore.mod_missing_dependencies["Test-Needy"] = ["Author-Library"]

	assert_string_contains(ModListView.describe_status(mod)[2], "Author-Library")


func test_a_mod_that_failed_to_start_says_why() -> void:
	var mod := _mod("test-mod1")
	mod.is_loadable = true
	mod.start_errors.assign(["mod_main.gd, line 3: Oops"])
	assert_eq(ModListView.describe_status(mod)[0], "Started with errors")

	mod.is_loadable = false
	assert_eq(ModListView.describe_status(mod)[0], "Failed to start")
	assert_eq(ModListView.describe_status(mod)[2], "mod_main.gd, line 3: Oops")


func test_a_newer_loader_is_asked_for(params = use_parameters([
	[["1.0.0"], ""],
	[[ModLoaderStore.MODLOADER_VERSION], ""],
	[["99.0.0", "1.0.0"], ""],
	[["99.10.0", "99.2.0"], "v99.2.0"],
])) -> void:
	var mod := _mod("test-mod1")
	mod.manifest.compatible_mod_loader_version = PackedStringArray(params[0])
	var text := ModListView.describe_loader_version(mod)

	if params[1] == "":
		assert_eq(text, "")
	else:
		assert_string_contains(text, params[1])


# Mods that need each other in a line, as the only ones installed: Test-C needs Test-B, which needs Test-A.
func _install_chain() -> void:
	var needs := {"Test-C": ["Test-B"], "Test-B": ["Test-A"], "Test-A": []}
	var profile := ModUserProfile.new("test", {})
	ModLoaderStore.mod_data.clear()
	for id: String in needs:
		var mod := _mod("test-mod1")
		mod.dir_name = id
		mod.is_loadable = true
		mod.is_active = true
		mod.load_errors.clear()
		mod.manifest.validation_messages_error.clear()
		mod.manifest.name = id
		mod.manifest.dependencies = PackedStringArray(needs[id])
		ModLoaderStore.mod_data[id] = mod
		profile.mod_list[id] = {"is_active": true, "zip_path": ""}
	ModLoaderStore.user_profiles.assign({"test": profile})
	ModLoaderStore.current_user_profile = profile


func _row(window: ModListWindow, id: String) -> Dictionary:
	return window._view._rows.filter(func(row: Dictionary) -> bool: return row.mod.dir_name == id)[0]


func test_disabling_waits_for_a_restart_and_can_be_undone() -> void:
	_install_chain()
	var list: ModList = add_child_autofree(ModList.new())
	list.open()
	var window: ModListWindow = _windows()[0]
	var row := _row(window, "Test-A")
	assert_eq(row.button.text, "Disable")
	assert_false(window._view._restart_note.visible)

	row.button.pressed.emit()
	assert_false(ModLoaderUserProfile.is_active_on_next_start("Test-A"))
	assert_true(ModLoaderStore.mod_data["Test-A"].is_active, "it keeps running until the restart")
	assert_eq(row.button.text, "Undo")
	assert_string_contains(row.note.text, "disabled after a restart")
	assert_string_contains(_row(window, "Test-B").note.text, "needs Test-A")
	assert_true(window._view._restart_note.visible)
	assert_false(window._view._restart_button.visible, "only the main menu has nothing to lose")

	row.button.pressed.emit()
	assert_true(ModLoaderUserProfile.is_active_on_next_start("Test-A"))
	assert_eq(row.button.text, "Disable")
	assert_false(row.note.visible)
	assert_false(_row(window, "Test-B").note.visible)
	assert_false(window._view._restart_note.visible)


func test_a_change_is_still_shown_after_reopening() -> void:
	_install_chain()
	var list: ModList = add_child_autofree(ModList.new())
	list.open()
	_row(_windows()[0], "Test-A").button.pressed.emit()
	_windows()[0].close()
	await wait_process_frames(2)
	list.open()

	assert_true(_windows()[0]._view._restart_note.visible)
	assert_eq(_row(_windows()[0], "Test-A").button.text, "Undo")


func test_the_choice_is_saved() -> void:
	_install_chain()

	assert_true(ModLoaderUserProfile.set_active_on_next_start("Test-A", false))
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ModLoaderUserProfile.FILE_PATH_USER_PROFILES))
	assert_false(saved.profiles.test.mod_list["Test-A"].is_active)
	assert_true(saved.profiles.test.mod_list["Test-B"].is_active)


func test_locked_and_broken_mods_have_no_button() -> void:
	_install_chain()
	ModLoaderStore.mod_data["Test-A"].is_locked = true
	ModLoaderStore.mod_data["Test-B"].load_errors.assign(["It is broken"])
	var list: ModList = add_child_autofree(ModList.new())
	list.open()

	assert_null(_row(_windows()[0], "Test-A").button)
	assert_null(_row(_windows()[0], "Test-B").button)
	assert_not_null(_row(_windows()[0], "Test-C").button)
	assert_false(ModLoaderUserProfile.set_active_on_next_start("Test-A", false))


func test_everything_that_needs_a_disabled_mod_is_not_loaded() -> void:
	_install_chain()
	ModLoaderStore.mod_data["Test-A"].is_active = false

	# Test-C is first, so it is checked before Test-B is known not to load.
	_ModLoaderDependency.check_dependencies(ModLoaderStore.mod_data["Test-C"])
	assert_false(ModLoaderStore.mod_data["Test-B"].is_loadable)
	assert_false(ModLoaderStore.mod_data["Test-C"].is_loadable)
	assert_eq(ModLoaderStore.mod_missing_dependencies["Test-C"], ["Test-B"])
	assert_push_error("Test-A")
	assert_push_error("Test-B")


func test_a_dependency_can_be_too_old(params = use_parameters([
	["1.2.0", "1.10.0", true],
	["1.2.0", "1.2.0", true],
	["1.10.0", "1.2.0", false],
])) -> void:
	_install_chain()
	ModLoaderStore.mod_data["Test-B"].manifest.dependency_versions = {"Test-A": params[0]}
	ModLoaderStore.mod_data["Test-A"].manifest.version_number = params[1]

	# Test-C is first, so it is checked before Test-B is known not to load.
	for id: String in ["Test-C", "Test-B"]:
		_ModLoaderDependency.check_dependencies(ModLoaderStore.mod_data[id])
	assert_true(ModLoaderStore.mod_data["Test-A"].is_loadable)
	assert_eq(ModLoaderStore.mod_data["Test-B"].is_loadable, params[2])
	assert_eq(ModLoaderStore.mod_data["Test-C"].is_loadable, params[2])
	if not params[2]:
		assert_eq(ModListView.describe_status(ModLoaderStore.mod_data["Test-B"])[2], "It needs Test-A v1.10.0 or newer, and you have v1.2.0.")
		assert_string_contains(ModListView.describe_status(ModLoaderStore.mod_data["Test-C"])[2], "Test-B")
		assert_push_error("Outdated dependency")
		assert_push_error("Outdated dependency", "checked for Test-C and for itself")
		assert_push_error("Missing dependency")


func test_what_needs_a_mod_that_failed_does_not_start() -> void:
	_install_chain()
	ModLoaderStore.mod_data["Test-A"].is_loadable = false

	assert_false(_ModLoaderDependency.check_started_dependencies(ModLoaderStore.mod_data["Test-B"]))
	assert_false(_ModLoaderDependency.check_started_dependencies(ModLoaderStore.mod_data["Test-C"]))
	assert_push_error("Test-A")
	assert_push_error("Test-B")


func test_a_failed_mod_that_only_loads_before_is_not_needed() -> void:
	_install_chain()
	ModLoaderStore.mod_data["Test-A"].manifest.load_before = PackedStringArray(["Test-B"])
	ModLoaderStore.mod_data["Test-A"].is_loadable = false

	assert_true(_ModLoaderDependency.check_started_dependencies(ModLoaderStore.mod_data["Test-B"]))


func test_a_mod_that_started_disabled_can_be_enabled() -> void:
	_install_chain()
	ModLoaderStore.current_user_profile.mod_list["Test-C"].is_active = false
	ModLoaderStore.mod_data["Test-C"].is_active = false
	var list: ModList = add_child_autofree(ModList.new())
	list.open()
	var row := _row(_windows()[0], "Test-C")
	assert_eq(row.button.text, "Enable")

	row.button.pressed.emit()
	assert_true(ModLoaderUserProfile.is_active_on_next_start("Test-C"))
	assert_eq(row.button.text, "Undo")
	assert_string_contains(row.note.text, "enabled after a restart")
