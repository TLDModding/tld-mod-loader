extends "res://addons/tld_items/tld_buildings.gd"

const _ModLoaderItemLoot = preload("res://addons/mod_loader/internal/item_loot.gd")


# The same as _loot_plan(), for the shacks by the road.
func _shack_plan(j: int) -> Array:
	var plan: Array = super(j)
	_ModLoaderItemLoot.add_for_building(self, plan, j, SHACK, "Shack/")
	return plan
