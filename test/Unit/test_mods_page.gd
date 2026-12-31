extends GutTest

const ModList = preload("res://addons/mod_loader/mod_list.gd")
const ModsPage = preload("res://addons/mod_loader/mods_page.gd")
const ModData = preload("res://addons/mod_loader/resources/mod_data.gd")
const ModManifest = preload("res://addons/mod_loader/resources/mod_manifest.gd")
const _ModLoaderFile = preload("res://addons/mod_loader/internal/file.gd")

# Stands in for the game's own page, tld_mods_page.gd.
const GAME_PAGE := "res://Unit/fixtures/game_mods_page.gd"

var _mods_before := {}


# Stands in for the game's menu, which the loader finds at /root/Menu.
class FakeMenu extends Node:
	const IN_MAIN := 2
	var pages := {}

	func add_page(id: String, text: String, builder: Callable, order := 50, menus := 3) -> void:
		pages[id] = {text = text, builder = builder, order = order, menus = menus}


# One where the game no longer says which menus a page can be in.
class FakeOldMenu extends Node:
	var calls := 0

	func add_page(_id: String, _text: String, _builder: Callable, _order := 50, _menus := 3) -> void:
		calls += 1


func before_each() -> void:
	_mods_before = ModLoaderStore.mod_data.duplicate()
	ModLoaderStore.mod_data.clear()


func after_each() -> void:
	ModLoaderStore.mod_data.assign(_mods_before)


func _add_menu(menu: Node) -> void:
	menu.name = "Menu"
	get_tree().root.add_child(menu)
	autofree(menu)


func _install(id: String, zip: String) -> void:
	var path := "res://mods-unpacked/test-mod1/"
	var mod := ModData.new(ModManifest.new(_ModLoaderFile.load_manifest_file(path), path), path)
	mod.dir_name = id
	mod.zip_path = "C:/mods/" + zip
	ModLoaderStore.mod_data[zip] = mod


func test_it_takes_the_games_mods_button() -> void:
	var menu := FakeMenu.new()
	_add_menu(menu)
	add_child_autofree(ModList.new())

	assert_eq(menu.pages.keys(), ["mods"])
	assert_eq(menu.pages.mods.menus, FakeMenu.IN_MAIN)
	var page: Control = add_child_autofree(menu.pages.mods.builder.call())
	assert_true(page is ModsPage)


func test_a_menu_that_changed_is_left_alone() -> void:
	var menu := FakeOldMenu.new()
	_add_menu(menu)
	add_child_autofree(ModList.new())

	assert_eq(menu.calls, 0)


func test_the_tabs_switch_between_the_lists() -> void:
	var page: ModsPage = add_child_autofree(ModsPage.new({}, GAME_PAGE))
	assert_true(page._loader_page.visible)
	assert_false(page._game_page.visible)

	page._game_tab.button_pressed = true
	assert_false(page._loader_page.visible)
	assert_true(page._game_page.visible)
	assert_eq(page._game_page.times_shown, 1)

	page.on_shown()
	assert_eq(page._game_page.times_shown, 2, "the game fills its list each time its page is opened")

	page._loader_tab.button_pressed = true
	assert_true(page._loader_page.visible)
	assert_false(page._game_page.visible)


func test_without_the_games_page_there_are_no_tabs() -> void:
	var page: ModsPage = add_child_autofree(ModsPage.new({}, "res://gone.gd"))
	page.on_shown()

	assert_null(page._game_page)
	assert_null(page._loader_tab)
	assert_true(page._loader_page.visible)


func test_only_loader_mods_are_not_said_to_need_unpacking() -> void:
	_install("Test-A", "Test-A.zip")
	# The loader finds no mod in this one, so it is a packed mod for the game.
	_install("", "Retexture.zip")
	var page: ModsPage = add_child_autofree(ModsPage.new({}, GAME_PAGE))
	page._game_page.says = "The change shows after a restart.\nTest-A.zip is packed: unpack it into a folder of its own.\nRetexture.zip is packed: unpack it into a folder of its own."
	page._game_tab.button_pressed = true

	assert_eq(page._game_page.note.text, "The change shows after a restart.\nRetexture.zip is packed: unpack it into a folder of its own.")
	assert_true(page._game_page.note.visible)

	# The game writes it again on its own, such as when a mod is switched.
	page._game_page.says = "Test-A.zip is packed: unpack it into a folder of its own."
	page._game_page.on_shown()
	await wait_process_frames(2)
	assert_eq(page._game_page.note.text, "")
	assert_false(page._game_page.note.visible)
