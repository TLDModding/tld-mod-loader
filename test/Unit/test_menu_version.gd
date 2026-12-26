extends GutTest

const MenuVersion = preload("res://addons/mod_loader/menu_version.gd")


# Stands in for the game's menu, which the loader finds at /root/Menu.
class FakeMenu extends Node:
	signal opened
	signal closed

	var is_shown := true

	func is_open() -> bool:
		return is_shown


func _add_menu(menu: Node) -> void:
	menu.name = "Menu"
	get_tree().root.add_child(menu)
	autofree(menu)


func test_shows_the_version_only_while_the_menu_is_open() -> void:
	var menu := FakeMenu.new()
	_add_menu(menu)
	var version: CanvasLayer = add_child_autofree(MenuVersion.new())
	await wait_process_frames(2)

	assert_true(version.visible)
	assert_eq((version.get_child(0) as Label).text, "Mod loader v" + ModLoaderStore.MODLOADER_VERSION)

	menu.is_shown = false
	menu.closed.emit()
	assert_false(version.visible)

	# The pause menu is the same menu, opened while playing.
	menu.is_shown = true
	menu.opened.emit()
	assert_true(version.visible)


func test_goes_away_if_the_menu_is_not_recognised() -> void:
	_add_menu(Node.new())
	var version := MenuVersion.new()
	add_child(version)
	await wait_process_frames(3)

	assert_false(is_instance_valid(version))
