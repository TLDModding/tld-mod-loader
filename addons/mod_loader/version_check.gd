extends HTTPRequest

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const _ModLoaderCLI = preload("res://addons/mod_loader/internal/cli.gd")

# Asks the Workshop which version of the loader is the current one. It only tells the player, and the Workshop does the updating.

signal update_found(version: String)

const LOG_NAME := "ModLoader:VersionCheck"
const WORKSHOP_URL := "https://tldworkshop.com"
const VERSION_PATH := "/api/loader/version?target=godot"

var installed_version: String = ModLoaderStore.MODLOADER_VERSION


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	timeout = 15.0
	body_size_limit = 65536
	request_completed.connect(_on_request_completed)

	# For testing against another Workshop, with for example --workshop-url="http://localhost:5210"
	var url := _ModLoaderCLI.get_cmd_line_arg_value("--workshop-url")
	if url == "":
		url = WORKSHOP_URL

	var error := request(url.trim_suffix("/") + VERSION_PATH)
	if error != OK:
		ModLoaderLog.info("Could not check for a new version of the loader (%s)." % error_string(error), LOG_NAME)
		queue_free()


# Being offline is ordinary, so failing is only worth a line in the log.
func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	queue_free()

	if result != RESULT_SUCCESS or response_code != 200:
		ModLoaderLog.info("Could not check for a new version of the loader (result %d, status %d)." % [result, response_code], LOG_NAME)
		return

	var json := JSON.new()
	var latest := ""
	if json.parse(body.get_string_from_utf8()) == OK and json.data is Dictionary:
		latest = str(json.data.get("version", "")).strip_edges().trim_prefix("v")
	if _parse(latest).is_empty():
		ModLoaderLog.warning("The Workshop's answer about the loader's version was not understood.", LOG_NAME)
		return

	if is_newer(latest, installed_version):
		ModLoaderLog.info("Version %s of the loader is available, and this is %s." % [latest, installed_version], LOG_NAME)
		update_found.emit(latest)


# Only a newer version counts, so that a build that isn't released yet doesn't ask to be replaced with an older one.
static func is_newer(version: String, than: String) -> bool:
	var a := _parse(version)
	var b := _parse(than)
	return not a.is_empty() and not b.is_empty() and a > b


# [major, minor, patch, 1 for a release or 0 for a pre-release], or empty if it isn't a version.
static func _parse(version: String) -> Array:
	var found := RegEx.create_from_string("^v?(\\d{1,9})\\.(\\d{1,9})\\.(\\d{1,9})(-[0-9A-Za-z.-]{1,40})?$").search(version)
	if found == null:
		return []
	return [found.get_string(1).to_int(), found.get_string(2).to_int(), found.get_string(3).to_int(), 1 if found.get_string(4) == "" else 0]
