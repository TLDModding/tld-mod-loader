extends Object

# This Class puts the data of mods into the game's saves, and gives it back.
# All of the included methods are internal and should only be used by the mod loader itself.
#
# The game only writes what it is given at that moment, so the data of a mod that is switched off would be lost.
# All of it is under one key here, which makes it possible to also write back what no mod has asked for.

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModSave = preload("res://addons/mod_loader/resources/mod_save.gd")

const LOG_NAME := "ModLoader:Saves"
# Is in players' saves, so it can't be changed.
const KEY := "mod_loader"

static var _mod_saves: Array[ModSave] = []
# By mod id, everything that is kept with the current world. Also from mods that aren't there now.
static var _kept := {}
static var _is_restored := false


static func add(mod_save: ModSave) -> void:
	for other in _mod_saves:
		if other.mod_id == mod_save.mod_id and other.is_usable():
			ModLoaderLog.error("\"%s\" already keeps data with saves. Put everything into one dictionary." % mod_save.mod_id, LOG_NAME)
			return
	_mod_saves.append(mod_save)


# The game is about to save, and writes whatever is in the dictionary.
static func on_collecting(extra: Dictionary) -> void:
	for mod_save in _get_usable():
		var data: Variant = mod_save.save_function.call()
		# Also what it gives if there was an error in it, so that isn't a reason to throw anything away.
		if data != null:
			_kept[mod_save.mod_id] = data
	if not _kept.is_empty():
		extra[KEY] = _kept


# The game has read a save, and makes its world next.
static func on_opening(extra: Dictionary) -> void:
	_is_restored = false
	_load(true, extra)


# The world of the save is there.
static func on_restoring(extra: Dictionary) -> void:
	_is_restored = true
	var kept: Variant = extra.get(KEY)
	_kept = kept.duplicate(true) if kept is Dictionary else {}
	# A mod that has moved to the loader's saves and is switched off now would lose its old data otherwise.
	for mod_save in _get_usable():
		if mod_save.old_key != "" and extra.has(mod_save.old_key) and not _kept.has(mod_save.mod_id):
			_kept[mod_save.mod_id] = extra[mod_save.old_key]
	_load(false, extra)


# A world that doesn't come from a save is being made.
static func on_new_world() -> void:
	_is_restored = false
	_kept = {}
	_load(true, {})


static func on_world_ready() -> void:
	if not _is_restored:
		_kept = {}
		_load(false, {})


static func on_world_left() -> void:
	_is_restored = false


static func _load(is_before_world: bool, extra: Dictionary) -> void:
	var kept: Variant = extra.get(KEY)
	for mod_save in _get_usable():
		if mod_save.is_before_world != is_before_world:
			continue
		var data: Variant = null
		if kept is Dictionary and kept.has(mod_save.mod_id):
			data = kept[mod_save.mod_id]
		elif mod_save.old_key != "":
			data = extra.get(mod_save.old_key)
		# The mod's own copy, so that changing it doesn't change what is kept.
		mod_save.load_function.call(data.duplicate(true) if data is Dictionary or data is Array else data)


static func _get_usable() -> Array[ModSave]:
	return _mod_saves.filter(func(mod_save: ModSave) -> bool: return mod_save.is_usable())
