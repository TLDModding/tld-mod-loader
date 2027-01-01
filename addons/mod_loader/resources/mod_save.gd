extends RefCounted
##
## What one mod keeps with the player's saves. Made by [code]ModLoaderSaves.keep()[/code].

const ModSave = preload("res://addons/mod_loader/resources/mod_save.gd")

var mod_id: String
var save_function: Callable
var load_function: Callable
var is_before_world := false
var old_key := ""


func _init(p_mod_id: String, p_save: Callable, p_load: Callable) -> void:
	mod_id = p_mod_id
	save_function = p_save
	load_function = p_load


## Loads the data before the things in the world are made, for mods that change how that happens. There is no player yet then.
func before_world() -> ModSave:
	is_before_world = true
	return self


## For a mod that put its data into the game's saves by itself before. Saves without the new data use what is at this key.
func with_old_key(key: String) -> ModSave:
	old_key = key
	return self


# False once the mod is gone, for example because it failed to start.
func is_usable() -> bool:
	return save_function.is_valid() and load_function.is_valid()
