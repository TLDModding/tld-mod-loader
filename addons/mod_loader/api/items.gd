extends Object
##
## This Class adds custom items to the game.
##
## Items have to be registered in the [code]_init()[/code] of your [code]mod_main.gd[/code].[br]
## See docs/custom-items.md in the mod loader's repository for the full guide.

const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")


## Starts a new item. Nothing is added to the game until [method ModItem.register] is called on it.[br]
## [br]
## [b]Parameters:[/b][br]
## - [param mod_id] ([String]): Your mod's ID, such as [code]"TLDModding-Husky"[/code].[br]
## - [param item_id] ([String]): A name for the item that is unique in your mod, in lower case letters, numbers and underscores.
##   Saves refer to it, so changing it later removes the item from players' saves.[br]
## - [param model_path] ([String]): A [code].glb[/code] file or a Godot scene in your mod.[br]
## [br]
## [b]Examples:[/b][br]
## [codeblock]
## const ModLoaderItems := preload("res://addons/mod_loader/api/items.gd")
##
## func _init() -> void:
##     ModLoaderItems.create("TLDModding-Husky", "husky", "res://mods-unpacked/TLDModding-Husky/husky.glb") \
##         .with_name("Husky plush") \
##         .with_mass(1.0) \
##         .spawn_like(["elephant", "jimmy"], 1.0) \
##         .register()
## [/codeblock]
static func create(mod_id: String, item_id: String, model_path: String) -> ModItem:
	return ModItem.new(mod_id, item_id, model_path)
