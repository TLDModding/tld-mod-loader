extends GutTest

const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")
const _ModLoaderItemLoot = preload("res://addons/mod_loader/internal/item_loot.gd")

const ELEPHANT := "res://items/elephant/elephant.tscn"
const BEER := "res://items/beer/beer.tscn"

# The same layout as the game's tld_building_spawns.json.
const SPAWNS := {
	"_cats": {
		"toys": {"cats": [], "items": [[ELEPHANT, 1], ["res://items/jimmy/jimmy.tscn", 3]]},
		"things": {"cats": [["toys", 50]], "items": [[BEER, 50]]},
	},
	"_format": 2,
	"house": {
		"Shelf": {"chance": 0.8, "entries": [[1, "c", "things", []], [1, "s", BEER, []]]},
		"Table": {"chance": 0.5, "entries": [[1, "s", ELEPHANT, [["Table/Left", 1], ["Table/Right", 1]]]]},
		"Fridge": {"chance": 1.0, "entries": [[1, "s", BEER, []]]},
	},
	"hut": {
		"Floor": [ELEPHANT, BEER],
	},
}


func after_each() -> void:
	_ModLoaderItemLoot._options.clear()


func _item(id := "thing") -> ModItem:
	return ModItem.new("Some-Mod", id, "")


# Like the game's own dice: one building always gets the same answers.
func _dice(building: int) -> Callable:
	return func(salt: int) -> float: return float(hash([building, salt]) & 0xffffff) / float(0x1000000)


func _always(_salt: int) -> float:
	return 0.0


func _plan(item: ModItem, kind: String, roll: Callable, saved := {}, plan := []) -> Array:
	_ModLoaderItemLoot.add_to_plan(plan, SPAWNS, kind, roll, saved, [item])
	return plan


func test_chances_follow_the_games_tables() -> void:
	var spots := _ModLoaderItemLoot._get_like_spots(SPAWNS, "house", ["elephant"])
	assert_eq(spots.map(func(spot: Dictionary) -> String: return spot.path), ["Shelf", "Table"])
	# 0.8 for the shelf, half of which is things, half of which are toys, a quarter of which are elephants.
	assert_almost_eq(spots[0].chance, 0.8 * 0.5 * 0.5 * 0.25, 0.0001)
	assert_almost_eq(spots[1].chance, 0.5, 0.0001)
	assert_almost_eq(_ModLoaderItemLoot._get_like_spots(SPAWNS, "hut", ["elephant"])[0].chance, 0.25, 0.0001)


func test_spawns_as_often_as_the_rarity_says() -> void:
	for rarity: float in [0.5, 1.0]:
		var item := _item("thing_%s" % int(rarity * 10)).spawn_like(["elephant"], rarity)
		var count := 0
		for building in 4000:
			count += _plan(item, "house", _dice(building)).size()
		assert_almost_eq(count / 4000.0, 0.55 * rarity, 0.04)


func test_spawn_in_only_uses_the_listed_buildings() -> void:
	var item := _item().spawn_in(["hut"], 1.0)
	assert_eq(_plan(item, "house", _always).size(), 0)
	assert_eq(_plan(item, "hut", _always).size(), 1)
	assert_eq(_plan(_item("everywhere").spawn_in([], 1.0), "house", _always).size(), 1)


func test_the_games_items_are_not_changed() -> void:
	var vanilla := [["Shelf", BEER, "1", {}], ["Table/Left", ELEPHANT, "2", {}]]
	var plan := _plan(_item().spawn_like(["elephant"], 100.0), "house", _dice(1), {}, vanilla.duplicate(true))
	assert_eq(plan.slice(0, 2), vanilla)
	assert_eq(plan.size(), 4)


func test_free_places_are_used_first() -> void:
	var plan := _plan(_item().spawn_like(["elephant"], 100.0), "house", _always, {}, [["Shelf", BEER, "1", {}], ["Table/Left", ELEPHANT, "2", {}]])
	assert_eq(plan[2][0], "Table/Right")


func test_full_buildings_still_get_items() -> void:
	var plan := _plan(_item().spawn_in(["hut"], 1.0), "hut", _always, {}, [["Floor", BEER, "1", {}]])
	assert_eq(plan.size(), 2)
	assert_eq(plan[1][0], "Floor")


func test_names_do_not_depend_on_other_rules_or_items() -> void:
	var alone := _plan(_item().spawn_like(["elephant"], 100.0), "house", _always)
	_ModLoaderItemLoot._options.clear()
	var together := []
	_ModLoaderItemLoot.add_to_plan(together, SPAWNS, "house", _always, {}, [
		_item("another").spawn_like(["beer"], 100.0),
		_item().spawn_in(["house"], 1.0).spawn_like(["jimmy", "elephant"], 100.0),
	])
	var names := together.map(func(entry: Array) -> String: return entry[1] + entry[2])
	for entry: Array in alone:
		assert_has(names, entry[1] + entry[2])


func test_saved_items_stay_when_they_no_longer_spawn() -> void:
	var item := _item()
	var saved := {item.get_node_name() + "_m12345678": true, "mod_item_0000000000_m1": true}
	var plan := _plan(item, "house", _dice(1), saved)
	assert_eq(plan, [[".", item.get_scene_path(), "m12345678", {}]])


func test_saved_items_are_not_doubled() -> void:
	var item := _item().spawn_in(["hut"], 1.0)
	var first := _plan(item, "hut", _always)
	var saved := {"%s_%s" % [item.get_node_name(), first[0][2]]: true}
	assert_eq(_plan(item, "hut", _always, saved), first)


func test_unknown_names_are_found() -> void:
	var item := _item().spawn_like(["elephant", "elefant"]).spawn_in(["hut", "castle", "_cats"], 0.5)
	assert_eq(_ModLoaderItemLoot.find_unknown_names(item, SPAWNS), ["castle", "_cats", "elefant"])
