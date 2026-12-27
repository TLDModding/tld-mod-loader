extends ResourceFormatLoader

# Answers when the game loads a custom item by its path, as there is no such file.
#
# If the item's mod isn't there, the game gets a stand-in. Without one, the game would drop the item, and it would be gone
# from the save for good. This way the game keeps it like any other, however it saves its items.

const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")
const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")


func _get_recognized_extensions() -> PackedStringArray:
	return ["tscn"]


func _recognize_path(path: String, _type: StringName) -> bool:
	return ModItem.is_item_path(path)


func _handles_type(type: StringName) -> bool:
	return type == &"PackedScene"


func _get_resource_type(path: String) -> String:
	return "PackedScene" if ModItem.is_item_path(path) else ""


func _exists(path: String) -> bool:
	return ModItem.is_item_path(path)


func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
	var item := _ModLoaderItems.find_by_scene_path(path)
	return item.scene if item else _ModLoaderItems.make_stand_in(path)
