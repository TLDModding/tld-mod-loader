extends Object

const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")

# This Class decides which custom items spawn in the game's buildings.
#
# The game doesn't save what a building holds. It works that out again from the world's seed each time, and saves only match
# an item by its name. So custom items are added after the game's own, with their own dice rolls and names. Putting them in
# the game's tables would change what every building holds, and items players already have would vanish from their saves.

# How often a spot that is only a list of items has one. LOOT_CHANCE in the game's tld_buildings.gd.
const PLAIN_SPOT_CHANCE := 0.5
const MAX_CATEGORY_DEPTH := 8

# What each item can do in each kind of building, because the mansion alone has over 600 spots.
static var _options := {}


# Adds to the game's list of [where, what, name, rule] for one building.
# roll takes a number and always gives the same answer from 0 to 1 for it. saved_names are the items a save has in this building.
static func add_to_plan(plan: Array, spawns: Dictionary, kind: String, roll: Callable, saved_names := {}, items: Array = _all_items()) -> void:
	var used := {}
	for entry: Array in plan:
		used[str(entry[0])] = true

	for item: ModItem in items:
		var tags := {}
		for option: Dictionary in _get_options(item, spawns, kind):
			if roll.call(option.salt) < option.chance:
				var place := _find_place(option, used, roll)
				if place != "":
					tags[option.tag] = place

		# Kept even if the item no longer spawns here, or an update that makes it rarer would take it from players.
		for saved_name: String in saved_names:
			var tag := saved_name.trim_prefix(item.get_node_name() + "_")
			if tag != saved_name and not tags.has(tag):
				# The save knows where it is, so it only has to start somewhere.
				tags[tag] = "."

		for tag: String in tags:
			plan.append([tags[tag], item.get_scene_path(), tag, {}])


# The names of the saved items that are still waiting for this building to be there.
static func get_saved_names(buildings: Node, building_name: String) -> Dictionary:
	var names := {}
	var saves := buildings.get_node_or_null(^"/root/Saves")
	if saves == null:
		return names
	var late: Variant = saves.get("_late")
	var root: Variant = saves.get("_late_root")
	if not late is Dictionary or not is_instance_valid(root) or not (root as Node).is_ancestor_of(buildings):
		return names

	var prefix := "%s/%s/Loot/mod_item_" % [(root as Node).get_path_to(buildings), building_name]
	for id: String in late:
		if id.begins_with(prefix):
			names[id.get_slice("/Loot/", 1).get_slice("/", 0)] = true
	return names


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
			_add_option(options, item, spot.path, spot.chance * rule.rarity, spot.places, all_places)

	for rule: Dictionary in item.building_rules:
		if rule.buildings.is_empty() or rule.buildings.has(kind):
			_add_option(options, item, "building", rule.chance, _get_all_places(spawns, kind), [])

	_options[key] = options.values()
	return _options[key]


# The tag ends up in the item's name, which is how saves find it again, so it must not depend on other rules or mods.
static func _add_option(options: Dictionary, item: ModItem, what: String, chance: float, places: Array, other_places: Array) -> void:
	var hashed := ("%s|%s" % [item.get_full_id(), what]).md5_text().left(8)
	var tag := "m" + hashed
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
# buildings the game fills up, like its shacks. Our extension of the game's script then puts it on top of what is there.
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
