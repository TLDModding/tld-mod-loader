extends Object
##
## This Class keeps a mod's data with the player's saves.
##
## See docs/game-and-saves.md in the mod loader's repository for the full guide.

const ModSave = preload("res://addons/mod_loader/resources/mod_save.gd")
const _ModLoaderSaves = preload("res://addons/mod_loader/internal/saves.gd")


## Keeps data with each world. Do this in the [code]_init()[/code] or [code]_ready()[/code] of your [code]mod_main.gd[/code].[br]
## [br]
## [b]Parameters:[/b][br]
## - [param mod_id] ([String]): Your mod's ID, such as [code]"YourName-YourMod"[/code]. Saves refer to it, so don't change it later.[br]
## - [param save_function] ([Callable]): Returns what to keep. With [code]null[/code], what was kept before stays.[br]
## - [param load_function] ([Callable]): Gets what was kept, for every world. [code]null[/code] if there is nothing, like for a new world.[br]
## [br]
## [b]Examples:[/b][br]
## [codeblock]
## const ModLoaderSaves := preload("res://addons/mod_loader/api/saves.gd")
##
## var _trips := 0
##
## func _ready() -> void:
##     ModLoaderSaves.keep("YourName-YourMod", _save, _load)
##
## func _save() -> Variant:
##     return {trips = _trips}
##
## func _load(data: Variant) -> void:
##     _trips = data.trips if data else 0
## [/codeblock]
static func keep(mod_id: String, save_function: Callable, load_function: Callable) -> ModSave:
	var mod_save := ModSave.new(mod_id, save_function, load_function)
	_ModLoaderSaves.add(mod_save)
	return mod_save
