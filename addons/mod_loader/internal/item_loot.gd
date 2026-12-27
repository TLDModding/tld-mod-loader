extends Object

const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")

# This Class decides which custom items spawn in the game's buildings and crates.
#
# They are added after the game's own, with their own dice rolls. Putting them in the game's tables would change what every
# building holds in worlds people already play in.

# How often a spot that is only a list of items has one. LOOT_CHANCE in the game's tld_buildings.gd.
const PLAIN_SPOT_CHANCE := 0.5
const MAX_CATEGORY_DEPTH := 8

# What each item can do in each kind of building, because the mansion alone has over 600 spots.
static var _options := {}


# Adds to the game's list of [where, what, name, rule] for one building. buildings is the game's node that makes them.
# The places in some kinds of buildings are inside another node, which the prefix is for.
static func add_for_building(buildings: Node, plan: Array, j: int, kind: String, prefix := "") -> void:
	var roll := func(salt: int) -> float: return buildings.call("_rand", j, salt)
	add_to_plan(plan, buildings.get("_spawns"), kind, roll, prefix, _all_items())


# roll takes a number and always gives the same answer from 0 to 1 for it.
static func add_to_plan(plan: Array, spawns: Dictionary, kind: String, roll: Callable, prefix: String, items: Array) -> void:
	var used := {}
	for entry: Array in plan:
		used[str(entry[0]).trim_prefix(prefix)] = true

	for item: ModItem in items:
		for option: Dictionary in _get_options(item, spawns, kind):
			if roll.call(option.salt) < option.chance:
				var place := _find_place(option, used, roll)
				if place != "":
					plan.append([prefix + place, item.get_scene_path(), option.tag, {}])


# The contents of a crate, as [scene path, how many]. vanilla is what the game chose, which stays unless a custom item wins.
static func pick_for_crate(key: String, world_seed: int, vanilla: Array, items: Array = _all_items()) -> Array:
	# In multiplayer everyone works this out for themselves, so it can't depend on the order that mods loaded in.
	var candidates := items.filter(func(item: ModItem) -> bool: return item.crate_chance > 0.0)
	candidates.sort_custom(func(a: ModItem, b: ModItem) -> bool: return a.get_full_id() < b.get_full_id())
	var total := 0.0
	for item: ModItem in candidates:
		total += item.crate_chance

	# A crate only has one kind of item. If the chances add up to more than all crates, they are shared out.
	var left := _roll_crate(key, world_seed, "which") * maxf(total, 1.0)
	for item: ModItem in candidates:
		left -= item.crate_chance
		if left < 0.0:
			return [item.get_scene_path(), 1 + int(_roll_crate(key, world_seed, "how many") * item.crate_most)]
	return vanilla


static func _roll_crate(key: String, world_seed: int, what: String) -> float:
	return float(hash([world_seed, "mod crate", key, what]) & 0xffffff) / float(0x1000000)


# The game names what it spawns after its scene and the tag from the plan.
static func is_loot_name(node_name: String) -> bool:
	return RegEx.create_from_string("^mod_item_[0-9a-f]{10}_loot[0-9a-f]{8}(_|$)").search(node_name) != null


static func find_unknown_names(item: ModItem, spawns: Dictionary) -> Array[String]:
	var unknown: Array[String] = []
	for rule: Dictionary in item.building_rules:
		for building: String in rule.buildings:
			if building.begins_with("_") or not spawns.get(building) is Dictionary:
				unknown.append(building)
	for rule: Dictionary in item.like_rules:
		for wanted: String in rule.items:
			var is_known := spawns.keys().any(func(kind: String) -> bool:
				return not kind.begins_with("_") and not _get_like_spots(spawns, kind, [wanted]).is_empty()
			)
			if not is_known:
				unknown.append(wanted)
	return unknown


static func _all_items() -> Array:
	# Not a constant, because that script uses this one.
	return load("res://addons/mod_loader/internal/items.gd").get_all()


# Every separate chance the item has in a kind of building: {tag, salt, chance, places, other_places}.
static func _get_options(item: ModItem, spawns: Dictionary, kind: String) -> Array:
	var key := [item.get_instance_id(), kind]
	if _options.has(key):
		return _options[key]

	var options := {}
	for rule: Dictionary in item.like_rules:
		var spots := _get_like_spots(spawns, kind, rule.items)
		var all_places := []
		for spot: Dictionary in spots:
			all_places.append_array(spot.places)
		for spot: Dictionary in spots:
			_add_option(options, item, kind, spot.path, spot.chance * rule.rarity, spot.places, all_places)

	for rule: Dictionary in item.building_rules:
		if _is_listed(rule.buildings, spawns, kind):
			_add_option(options, item, kind, "building", rule.chance, _get_all_places(spawns, kind), [])

	_options[key] = options.values()
	return _options[key]


static func _is_listed(buildings: Array, spawns: Dictionary, kind: String) -> bool:
	# The game has different looking buildings that share a table, like its ships.
	return buildings.is_empty() or buildings.any(func(building: String) -> bool:
		return building == kind or (spawns.has(building) and is_same(spawns[building], spawns.get(kind)))
	)


# The tag ends up in the item's name, and has to be different for each item in a building.
static func _add_option(options: Dictionary, item: ModItem, kind: String, what: String, chance: float, places: Array, other_places: Array) -> void:
	var hashed := ("%s|%s|%s" % [item.get_full_id(), kind, what]).md5_text().left(8)
	var tag := "loot" + hashed
	if options.has(tag) and options[tag].chance >= chance:
		return
	options[tag] = {tag = tag, salt = hashed.hex_to_int(), chance = chance, places = places, other_places = other_places}


# Where the game could put any of the wanted items, and how likely each spot is to have one.
static func _get_like_spots(spawns: Dictionary, kind: String, wanted: Array) -> Array:
	var spots := []
	var table: Dictionary = spawns.get(kind, {})
	var categories: Dictionary = spawns.get("_cats", {})
	var paths := table.keys()
	paths.sort()
	for path: String in paths:
		var spot: Variant = table[path]
		if spot is Array:
			var matching: Array = spot.filter(func(scene: Variant) -> bool: return _is_wanted(str(scene), wanted))
			if not matching.is_empty():
				spots.append({path = path, chance = PLAIN_SPOT_CHANCE * matching.size() / spot.size(), places = [path]})
			continue

		var total := 0.0
		var share := 0.0
		var places := []
		for entry: Array in spot.get("entries", []):
			var entry_share := _get_entry_share(entry, wanted, categories)
			total += float(entry[0])
			share += float(entry[0]) * entry_share
			if entry_share > 0.0:
				places.append_array(_get_places(entry, path))
		if share > 0.0:
			spots.append({path = path, chance = float(spot.get("chance", 0.0)) * share / total, places = places})
	return spots


# Entries are [weight, "s" for a scene or "c" for a category, which one, places].
static func _get_entry_share(entry: Array, wanted: Array, categories: Dictionary) -> float:
	if str(entry[1]) == "s":
		return 1.0 if _is_wanted(str(entry[2]), wanted) else 0.0
	return _get_category_share(str(entry[2]), wanted, categories, 0)


static func _get_category_share(category_name: String, wanted: Array, categories: Dictionary, depth: int) -> float:
	if depth > MAX_CATEGORY_DEPTH:
		return 0.0
	var category: Dictionary = categories.get(category_name, {})
	var total := 0.0
	var share := 0.0
	for scene: Array in category.get("items", []):
		total += float(scene[1])
		if _is_wanted(str(scene[0]), wanted):
			share += float(scene[1])
	for inner: Array in category.get("cats", []):
		total += float(inner[1])
		share += float(inner[1]) * _get_category_share(str(inner[0]), wanted, categories, depth + 1)
	return share / total if total > 0.0 else 0.0


static func _is_wanted(scene_path: String, wanted: Array) -> bool:
	return wanted.has(scene_path.get_file().get_basename())


# An entry can name several places for the item. Without any, it goes where the spot itself is.
static func _get_places(entry: Array, spot_path: String) -> Array:
	var places: Array = entry[3] if entry.size() > 3 else []
	return [spot_path] if places.is_empty() else places.map(func(place: Array) -> String: return str(place[0]))


static func _get_all_places(spawns: Dictionary, kind: String) -> Array:
	var places := []
	var table: Dictionary = spawns.get(kind, {})
	var paths := table.keys()
	paths.sort()
	for path: String in paths:
		if table[path] is Array:
			places.append(path)
			continue
		for entry: Array in table[path].get("entries", []):
			places.append_array(_get_places(entry, path))
	return places


# A free place, starting from a random one. If they are all taken it shares one, or items would hardly ever spawn in
# buildings the game fills up, like its shacks. item_placer.gd then puts it on top of what is there.
static func _find_place(option: Dictionary, used: Dictionary, roll: Callable) -> String:
	for places: Array in [option.places, option.other_places]:
		var start := int(roll.call(option.salt + 1) * places.size())
		for i in places.size():
			var place: String = places[(start + i) % places.size()]
			if not used.has(place):
				used[place] = true
				return place
	var own_places: Array = option.places
	return "" if own_places.is_empty() else own_places[int(roll.call(option.salt + 1) * own_places.size()) % own_places.size()]
