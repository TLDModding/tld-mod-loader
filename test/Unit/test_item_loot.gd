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


func _plan(item: ModItem, kind: String, roll: Callable, plan := [], prefix := "") -> Array:
	_ModLoaderItemLoot.add_to_plan(plan, SPAWNS, kind, roll, prefix, [item])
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
	var plan := _plan(_item().spawn_like(["elephant"], 100.0), "house", _dice(1), vanilla.duplicate(true))
	assert_eq(plan.slice(0, 2), vanilla)
	assert_eq(plan.size(), 4)


func test_free_places_are_used_first() -> void:
	var plan := _plan(_item().spawn_like(["elephant"], 100.0), "house", _always, [["Shelf", BEER, "1", {}], ["Table/Left", ELEPHANT, "2", {}]])
	assert_eq(plan[2][0], "Table/Right")


func test_full_buildings_still_get_items() -> void:
	var plan := _plan(_item().spawn_in(["hut"], 1.0), "hut", _always, [["Floor", BEER, "1", {}]])
	assert_eq(plan.size(), 2)
	assert_eq(plan[1][0], "Floor")


func test_places_inside_another_node() -> void:
	var item := _item().spawn_in(["house"], 1.0)
	var taken := ["Shelf", "Table/Left", "Table/Right"].map(func(place: String) -> Array: return ["Shack/" + place, BEER, "1"])
	assert_eq(_plan(item, "house", _always, taken, "Shack/")[3][0], "Shack/Fridge", "The only free one")


func test_buildings_that_share_a_table() -> void:
	var table := {"Deck": {"chance": 1.0, "entries": [[1, "s", BEER, []]]}}
	var spawns := {"ship": table, "other_ship": table, "house": table.duplicate()}
	var item := _item().spawn_in(["ship"], 1.0)
	for kind: String in spawns:
		var plan := []
		_ModLoaderItemLoot.add_to_plan(plan, spawns, kind, _always, "", [item])
		assert_eq(plan.size(), 0 if kind == "house" else 1, kind)


func test_spawned_items_are_known_by_name() -> void:
	var item := _item().spawn_in(["hut"], 1.0)
	var tag: String = _plan(item, "hut", _always)[0][2]
	assert_true(_ModLoaderItemLoot.is_loot_name("%s_%s_Buildings3" % [item.get_node_name(), tag]))
	assert_false(_ModLoaderItemLoot.is_loot_name(item.get_node_name() + "_m1_1798382317_1"), "From the spawn menu")
	assert_false(_ModLoaderItemLoot.is_loot_name("beer_4_Buildings3"))


# How many of 4000 crates have each scene, and the most that was in one.
func _open_crates(items: Array) -> Dictionary:
	var found := {}
	for i in 4000:
		var got := _ModLoaderItemLoot.pick_for_crate("Items/box_%s" % i, 7, [BEER, 2], items)
		var so_far: Array = found.get(got[0], [0, 0])
		found[got[0]] = [so_far[0] + 1, maxi(so_far[1], got[1])]
	return found


func test_crates_have_the_item_as_often_as_asked() -> void:
	var item := _item().spawn_in_crates(0.2, 3)
	var found := _open_crates([_item("not_in_crates"), item])
	assert_almost_eq(found[item.get_scene_path()][0] / 4000.0, 0.2, 0.03)
	assert_eq(found[item.get_scene_path()][1], 3)
	assert_almost_eq(found[BEER][0] / 4000.0, 0.8, 0.03, "The rest keep what the game put in")
	assert_eq(found.size(), 2)


func test_crates_are_shared_when_items_want_more_than_all() -> void:
	var first := _item("first").spawn_in_crates(1.0)
	var second := _item("second").spawn_in_crates(1.0)
	var found := _open_crates([first, second])
	assert_almost_eq(found[first.get_scene_path()][0] / 4000.0, 0.5, 0.03)
	assert_eq(found.size(), 2)
	assert_eq(_open_crates([second, first]), found, "The order that mods load in doesn't matter")


func test_unknown_names_are_found() -> void:
	var item := _item().spawn_like(["elephant", "elefant"]).spawn_in(["hut", "castle", "_cats"], 0.5)
	assert_eq(_ModLoaderItemLoot.find_unknown_names(item, SPAWNS), ["castle", "_cats", "elefant"])
