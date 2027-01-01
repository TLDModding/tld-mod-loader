# The game and saves

Two parts of the loader that save you from looking for things in the game yourself. If a game update moves something, it only has to be fixed in the loader.

## The game

```gdscript
extends Node

const ModLoaderGame := preload("res://addons/mod_loader/api/game.gd")


func _ready() -> void:
	ModLoaderGame.on_world_ready(_start)
	ModLoaderGame.on_world_left(_stop)


func _start() -> void:
	print("Driving at ", ModLoaderGame.player().global_position)


func _stop() -> void:
	print("Bye")


func _process(_delta: float) -> void:
	if not ModLoaderGame.is_playing():
		return
	# The player, the camera and the world are all there now.
```

| Function | What it does |
| --- | --- |
| `on_world_ready(function)` | Calls it for each world, when the loading screen is gone and the save is back |
| `on_world_left(function)` | Calls it when that world goes away. Its things are already being removed, so only forget about them here |
| `is_playing()` | If the player is in a world. Not on the main menu or while loading. Still true while the game is paused |
| `player()` | The player at this computer, never one of the others in multiplayer |
| `camera()` | What the player sees through |
| `world()` | The scene that everything is in |
| `world_offset()` | How far the game has moved everything |
| `is_online()` | If this is multiplayer |
| `is_host()` | If the others play in this player's world |

`player()`, `camera()` and `world()` can be `null` while `is_playing()` is false.

### Positions

The game keeps moving everything, so that the player stays close to the middle of the world. A position is wrong after that, so add the offset before keeping one:

```gdscript
var home := ModLoaderGame.player().global_position + ModLoaderGame.world_offset()
# Later
var home_now := home - ModLoaderGame.world_offset()
```

## Saves

```gdscript
extends Node

const ModLoaderSaves := preload("res://addons/mod_loader/api/saves.gd")

var _trips := 0


func _ready() -> void:
	ModLoaderSaves.keep("YourName-YourMod", _save, _load)


func _save() -> Variant:
	return {trips = _trips}


func _load(data: Variant) -> void:
	_trips = data.trips if data else 0
```

- Call `keep` once, in `_init()` or `_ready()` of your `mod_main.gd`. Put everything into one dictionary.
- `_load` is called for every world, before `on_world_ready`. `data` is `null` for a new world, and for a save from before your mod was installed. Go back to the start then, or things from the last world stay.
- Numbers, text, positions, colours, arrays and dictionaries can be kept. Nodes and resources can't.
- If you return `null` from `_save`, what was kept before stays. To throw it away, return `{}`.
- The data stays in the save while your mod is switched off.
- In multiplayer everyone has their own. Nothing is sent to the others, and guests get `null` when they join.

### Before the world

To change how the world is made, you need your data earlier:

```gdscript
ModLoaderSaves.keep("YourName-YourMod", _save, _load).before_world()
```

There is no player yet then.

### If your mod used the game's saves by itself

`with_old_key` reads what your mod put there before, for saves that don't have the new data yet:

```gdscript
ModLoaderSaves.keep("YourName-YourMod", _save, _load).with_old_key("my_old_key")
```
