extends "res://addons/tld_items/tld_buildings.gd"

const _ModLoaderItemLoot = preload("res://addons/mod_loader/internal/item_loot.gd")


# What to put in building j, and where. The game asks more than once, so the answer always has to be the same.
func _loot_plan(j: int) -> Array:
	var plan: Array = super(j)
	_ModLoaderItemLoot.add_for_building(self, plan, j, _kind(j))
	return plan
