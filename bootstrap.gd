extends Node
# Installed to user://modloader and listed last in override.cfg's [autoload_prepend], which makes it run first.
# It mounts the loader before Godot opens the next autoloads, which live inside the zip.

const LOADER_PACK := "user://modloader/godot-mod-loader.zip"

# Kept so the script stays loaded, because what it finds out is stored in it.
var _hook_sources: GDScript


func _init() -> void:
	if not ProjectSettings.load_resource_pack(LOADER_PACK, false):
		push_error("TLD mod loader: could not mount %s" % LOADER_PACK)
		return

	_hook_sources = load("res://addons/mod_loader/internal/hook_sources.gd")
	_hook_sources.mount()
