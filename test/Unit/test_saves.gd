extends GutTest

const ModLoaderSaves = preload("res://addons/mod_loader/api/saves.gd")
const ModSave = preload("res://addons/mod_loader/resources/mod_save.gd")
const _ModLoaderSaves = preload("res://addons/mod_loader/internal/saves.gd")

const ID := "Author-Mod"

# What the mod has now, and everything it was given.
var _data: Variant = null
var _loaded := []


func before_each() -> void:
	_ModLoaderSaves._mod_saves.clear()
	_ModLoaderSaves._kept = {}
	_ModLoaderSaves._is_restored = false
	_data = null
	_loaded.clear()


func after_all() -> void:
	_ModLoaderSaves._mod_saves.clear()
	_ModLoaderSaves._kept = {}


func _keep() -> ModSave:
	return ModLoaderSaves.keep(ID, func() -> Variant: return _data, func(data: Variant) -> void: _loaded.append(data))


# Like the game does, which writes it to a file right away.
func _save() -> Dictionary:
	var extra := {}
	_ModLoaderSaves.on_collecting(extra)
	return bytes_to_var(var_to_bytes(extra))


func _open(extra: Dictionary) -> void:
	_ModLoaderSaves.on_opening(extra)
	_ModLoaderSaves.on_restoring(extra)
	_ModLoaderSaves.on_world_ready()


func _open_new() -> void:
	_ModLoaderSaves.on_world_left()
	_ModLoaderSaves.on_new_world()
	_ModLoaderSaves.on_world_ready()


func test_data_comes_back() -> void:
	_keep()
	_data = {trips = 3, at = Vector3.ONE}
	_open(_save())

	assert_eq(_loaded, [_data])


func test_a_new_world_has_nothing() -> void:
	_keep()
	_data = 3
	_open(_save())
	_data = null
	_open_new()

	assert_eq(_loaded, [3, null])
	assert_eq(_save(), {}, "nor does it get what the last world had")


func test_data_of_a_mod_that_is_off_stays() -> void:
	_keep()
	_data = {trips = 3}
	var saved := _save()

	_ModLoaderSaves._mod_saves.clear()
	_open(saved)
	saved = _save()

	_keep()
	_open(saved)
	assert_eq(_loaded, [{trips = 3}])


func test_null_leaves_what_was_there() -> void:
	_keep()
	_data = 3
	_open(_save())
	_data = null

	assert_eq(_save(), {_ModLoaderSaves.KEY: {ID: 3}})


func test_falsy_data_is_data() -> void:
	_keep()
	_data = false
	_open(_save())

	assert_eq(_loaded, [false])


func test_changing_what_was_loaded_does_not_change_what_is_kept() -> void:
	_keep()
	_data = {list = [1]}
	_open(_save())
	_data = null
	_loaded[0].list.append(2)

	assert_eq(_save()[_ModLoaderSaves.KEY][ID], {list = [1]})


func test_before_the_world() -> void:
	_keep().before_world()
	_data = 3
	var saved := _save()

	_ModLoaderSaves.on_opening(saved)
	assert_eq(_loaded, [3])
	_ModLoaderSaves.on_restoring(saved)
	_ModLoaderSaves.on_world_ready()
	assert_eq(_loaded, [3], "only once")
	_ModLoaderSaves.on_world_left()
	_ModLoaderSaves.on_new_world()
	assert_eq(_loaded, [3, null])


func test_old_data_is_used_until_there_is_new_data() -> void:
	_keep().with_old_key("old")
	_open({"old": 1})
	_data = 2
	var saved := _save()
	saved["old"] = 1
	_open(saved)

	assert_eq(_loaded, [1, 2])


func test_a_mod_can_not_be_there_twice() -> void:
	_keep()
	_keep()

	assert_push_error("already keeps data")
	assert_eq(_ModLoaderSaves._mod_saves.size(), 1)


func test_a_mod_that_is_gone_is_left_out() -> void:
	var mod := Node.new()
	ModLoaderSaves.keep(ID, mod.get_index, mod.set_name)
	mod.free()
	_open({_ModLoaderSaves.KEY: {ID: 3}})

	assert_eq(_save(), {_ModLoaderSaves.KEY: {ID: 3}})
