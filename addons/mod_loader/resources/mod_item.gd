extends RefCounted
##
## A custom item. Create one with [code]create()[/code] in [code]api/items.gd[/code].

const ModItem = preload("res://addons/mod_loader/resources/mod_item.gd")
const _ModLoaderItems = preload("res://addons/mod_loader/internal/items.gd")

# The game only keeps items from this folder in its saves.
const SCENES_DIR := "res://assets/items/mods/"

var mod_id: String
var item_id: String
var model_path: String

var display_name: String
## In kilograms. Below zero leaves it to the game, which goes by the item's size.
var mass := -1.0
var physics_material: PhysicsMaterial
## Pairs of a [Shape3D] and its [Transform3D].
var colliders: Array[Array] = []
var is_attachable := false
var swings := false
## What [method spawn_like] was given: [code]{items, rarity}[/code].
var like_rules: Array[Dictionary] = []
## What [method spawn_in] was given: [code]{buildings, chance}[/code].
var building_rules: Array[Dictionary] = []
## The part of all crates that have the item, from 0.0 to 1.0.
var crate_chance := 0.0
## The most of the item that one crate can have.
var crate_most := 1

## The finished item, which only exists once every mod has loaded.
var scene: PackedScene


func _init(mod: String, item: String, model: String) -> void:
	mod_id = mod
	item_id = item
	model_path = model
	display_name = item.capitalize()


## The name players see.
func with_name(value: String) -> ModItem:
	display_name = value
	return self


## The weight in kilograms. Without this, the game guesses it from the item's size.
func with_mass(kilograms: float) -> ModItem:
	mass = kilograms
	return self


## Changes how bouncy and slippery the item is.
func with_physics_material(material: PhysicsMaterial) -> ModItem:
	physics_material = material
	return self


## Adds a collision shape. Can be used more than once.[br]
## Without this, the shapes in your scene are used, and if it has none, one is made to fit around the model.
func with_collider(shape: Shape3D, transform := Transform3D.IDENTITY) -> ModItem:
	colliders.append([shape, transform])
	return self


## Lets players stick the item to things, like the game's car ornaments.[br]
## With [param can_swing] it dangles from where it was attached, otherwise it stays still.
func attachable(can_swing := false) -> ModItem:
	is_attachable = true
	swings = can_swing
	return self


## Spawns the item where the game's own items spawn, about as often as they do.[br]
## [param items] are names of the game's items, such as [code]"elephant"[/code].
## With several, it is as common as all of them together.[br]
## [param rarity] changes how often: 0.5 is half as common, 2.0 is twice as common.
func spawn_like(items: Array, rarity := 1.0) -> ModItem:
	like_rules.append({items = items.map(func(item: Variant) -> String: return str(item)), rarity = rarity})
	return self


## Gives each building of these kinds a [param chance] from 0.0 to 1.0 of having one of the item in it.[br]
## An empty list means every kind of building.
func spawn_in(buildings: Array, chance: float) -> ModItem:
	building_rules.append({buildings = buildings.map(func(building: Variant) -> String: return str(building)), chance = chance})
	return self


## Gives each crate a [param chance] from 0.0 to 1.0 of having the item in it, instead of what the game would put there.[br]
## With [param most], a crate has a random number of them, from one up to that many.
func spawn_in_crates(chance: float, most := 1) -> ModItem:
	crate_chance = clampf(chance, 0.0, 1.0)
	# The game's names for them only have room for 100.
	crate_most = clampi(most, 1, 100)
	return self


## Adds the item to the game. Returns false, and logs why, if something is wrong with it.
func register() -> bool:
	return _ModLoaderItems.register(self)


func get_full_id() -> String:
	return "%s/%s" % [mod_id, item_id]


## The name of the item's scene, and the start of the name of each one in the world.[br]
## The game decides what some things do by looking for words in their names ("beer" can be drunk),
## so the item's own name is kept out of this.
func get_node_name() -> String:
	return "mod_item_%s" % get_full_id().md5_text().left(10)


## Where the game finds the item's scene. Saves store this, so it must never change.
func get_scene_path() -> String:
	return "%s%s/item_%s/%s.tscn" % [SCENES_DIR, mod_id, item_id, get_node_name()]


static func is_item_path(path: String) -> bool:
	return path.begins_with(SCENES_DIR) and path.get_extension() == "tscn"
