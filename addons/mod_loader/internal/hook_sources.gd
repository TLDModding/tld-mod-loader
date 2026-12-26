extends RefCounted

# The game only ships compiled scripts, and hooks need their source. The Workshop decompiles the game when a mod with
# hooks is installed, and leaves the scripts those mods list as "hooked_scripts" in sources.zip.
#
# bootstrap.gd calls mount() before anything else has loaded, so nothing here may use the loader's autoloads.

const PACK_PATH := "user://modloader/sources.zip"
# Says which scripts are in the zip and which game they came from.
const INFO_PATH := "user://modloader/sources.json"

enum Status {
	## No installed mod needs any.
	NONE,
	READY,
	## They are from a different version of the game, or damaged, so nothing that relies on them may load.
	OUT_OF_DATE,
}

static var status := Status.NONE

# Changes whenever the sources do, so a hook pack made from older ones can be recognised.
static var stamp := ""

static var _scripts := {}


static func mount() -> void:
	if OS.has_feature("editor") or not FileAccess.file_exists(INFO_PATH):
		return

	stamp = FileAccess.get_file_as_string(INFO_PATH)
	status = Status.OUT_OF_DATE

	var info: Variant = JSON.parse_string(stamp)
	if not info is Dictionary or not _is_from_this_game(info):
		return

	var scripts: Array = info.get("scripts", [])
	# Replaces the compiled scripts, which only works because the game has not loaded them yet.
	if not scripts.is_empty() and not ProjectSettings.load_resource_pack(PACK_PATH, true):
		return

	for path: String in scripts:
		_scripts[path] = true
	status = Status.READY


static func has_script_source(path: String) -> bool:
	return status == Status.READY and _scripts.has(path)


# Steam can update the game without the Workshop knowing, and running old scripts in a new game could break it.
static func _is_from_this_game(info: Dictionary) -> bool:
	var exe_path := OS.get_executable_path()
	var exe := FileAccess.open(exe_path, FileAccess.READ)
	if exe == null:
		return false

	return (
		int(info.get("exe_size", -1)) == exe.get_length()
		and int(info.get("exe_modified", -1)) == FileAccess.get_modified_time(exe_path)
	)
