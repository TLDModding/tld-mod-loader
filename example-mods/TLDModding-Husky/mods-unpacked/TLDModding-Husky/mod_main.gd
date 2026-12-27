extends Node

const ModLoaderItems := preload("res://addons/mod_loader/api/items.gd")

const MOD_ID := "TLDModding-Husky"


# Items have to be registered in _init(). In _ready() it is too late.
func _init() -> void:
	ModLoaderItems.create(MOD_ID, "husky", "res://mods-unpacked/TLDModding-Husky/husky.glb") \
		.with_name("Husky plush") \
		.with_mass(1.0) \
		.attachable() \
		.spawn_like(["elephant", "jimmy"], 1.0) \
		.spawn_in_crates(0.05) \
		.register()
