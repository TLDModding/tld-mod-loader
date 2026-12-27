# Adding items to the game

A mod can add its own items to The Long Drive. Each one:

- can be picked up, carried and thrown like the game's items
- spawns in buildings and crates, as often as you say
- is in the dev spawn menu, with an icon made from its model
- is kept in saves

The [Husky example](../example-mods/TLDModding-Husky/mods-unpacked/TLDModding-Husky) is a complete mod to copy from.

## The shortest version

```
mods-unpacked/
└── YourName-YourMod/
    ├── manifest.json
    ├── mod_main.gd
    └── husky.glb
```

```gdscript
extends Node

const ModLoaderItems := preload("res://addons/mod_loader/api/items.gd")


func _init() -> void:
	ModLoaderItems.create("YourName-YourMod", "husky", "res://mods-unpacked/YourName-YourMod/husky.glb") \
		.with_name("Husky plush") \
		.with_mass(1.0) \
		.spawn_like(["elephant", "jimmy"], 1.0) \
		.register()
```

Items have to be registered in `_init()`. In `_ready()` it is too late.

## The model

Use a `.glb` file, or a Godot scene (`.tscn`) if you need more than a model. Blender can export `.glb` files.

- One unit is one metre.
- Put the origin at the bottom of the model, where it should touch the floor.
- Face the front towards -Z, which is +Y in Blender. The icon is taken from that side.
- Pack textures into the `.glb`, which Blender does by default.

## Settings

| Function | What it does | Without it |
| --- | --- | --- |
| `with_name("Husky plush")` | The name players see | Made from the item's ID |
| `with_mass(1.0)` | Weight in kilograms | The game guesses from the size |
| `with_collider(shape, transform)` | Adds a collision shape. Can be used more than once | The shapes in your scene, or else one that wraps around the model |
| `with_physics_material(material)` | How bouncy and slippery it is | The game's default |
| `attachable()` | Players can stick it to things, like the car ornaments | It can't be attached |
| `attachable(true)` | The same, but it dangles | |
| `spawn_like(items, rarity)` | Spawns where those items do | It doesn't spawn |
| `spawn_in(buildings, chance)` | Spawns in those buildings | It doesn't spawn |
| `spawn_in_crates(chance, most)` | Can be inside crates | It's never in crates |

An item without any of the last three is only in the spawn menu.

## Where it spawns

### Like the game's own items

```gdscript
.spawn_like(["elephant", "jimmy"], 0.5)
```

The item spawns in the same buildings and places as the elephant and Jimmy. The number compares it to all of the listed items together:

| Number | How common |
| --- | --- |
| `0.5` | Half as common |
| `1.0` | As common |
| `2.0` | Twice as common |

Some names you can use:

| Kind | Names |
| --- | --- |
| Toys | `elephant` `jimmy` `ballfocilabda` |
| Car ornaments | `attachable01` `attachable02` `attachable03` `polip` |
| Food | `szalonna` `zsemle` `kiflike` `kolbasz` `linzer` `csoki` |
| Small things | `cigi` `music_box` `sunglasses` `hat` `book` `magazin` `radio01` `radio02` |
| Tools | `crowbar` `shovel` `katana` `drotkefe` `sponge` `paint_spray` |
| Lights | `ujlamp` `regizseblampa` |
| Guns | `revolver` `shotgun1` `shotgun2` `shotgun3` `geppityu` |

Any other item in the game's buildings works too. The name is its scene's file name without `.tscn`.

### In certain buildings

```gdscript
.spawn_in(["mansion", "old_house"], 0.2)
```

Each mansion and old house has a 20% chance of having one, anywhere in the building. An empty list means every kind of building.

`benzinkut01` `buszmegallo` `cabin` `csatornakert` `legjobb_benzinkut` `mansion` `muhely` `nagy_benzinkut` `old_house` `old_ship` `oldpetrolstation` `ramatyputri1` `torony` `turrethaz` `vizmu` `yellow_food_kut`

### In crates

```gdscript
.spawn_in_crates(0.05, 3)
```

5% of all crates have the item, with one to three in each. Without the second number it is always one.

A crate only ever has one kind of item, so yours replaces what the game would have put in. The game's toys are in about 4% of crates. `spawn_like` doesn't add an item to crates, even if the items you list can be in them.

### Using more than one

All three can be used on one item. `spawn_like` and `spawn_in` can be used more than once. The log has a warning if a name doesn't exist.

## Good to know

- **Don't change an item's ID or your mod's ID** after releasing it. Saves use them, so the item would vanish from them. The name, model and settings are fine to change.
- **Existing saves** get the item too, but not in buildings that the player has already been to.
- **Making an item rarer** doesn't remove the ones players already have.
- **If your mod is removed**, players get a small grey box called "Missing item" in place of each item. They turn back into the items if the mod returns.
- **In multiplayer**, everyone needs the mod.
- **The game's own items** aren't changed. Only crates have a custom item instead of one of the game's.
- In the spawn menu, items are under **Props**. Searching for "mods" shows all of them.
