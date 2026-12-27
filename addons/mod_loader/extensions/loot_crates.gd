extends "res://addons/tld_items/tld_crate_loot.gd"

const _ModLoaderItemLoot = preload("res://addons/mod_loader/internal/item_loot.gd")


# What is in a crate, as [scene path, how many]. The key is the crate's path in the world. The game asks both to show what is
# inside and when the crate breaks, so the answer always has to be the same.
static func of(key: String, world_seed: int) -> Array:
	return _ModLoaderItemLoot.pick_for_crate(key, world_seed, super(key, world_seed))
