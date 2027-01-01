extends RefCounted

# This Class makes the objects that mods start with. It finds out what went wrong if that fails, so that players can be told.
# All of the included methods are internal and should only be used by the mod loader itself.

const MODS_FOLDER := "res://mods-unpacked/"
# One mistake often causes many more.
const MOST_ERRORS := 3
# How many scripts to follow to the one with the mistake.
const MOST_SCRIPTS := 10


# Makes an object from a script of a mod.
#
# Returns a dictionary with:
# - instance: The object, or null if it could not be made.
# - errors: What went wrong, as an array of texts. There can be errors with an instance too, when its _init() stopped halfway.
static func make(path: String) -> Dictionary:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var script := ResourceLoader.load(path) as GDScript
	var instance: Object = null
	if script and script.can_instantiate():
		instance = script.new()
	OS.remove_logger(catcher)

	var errors := catcher.get_errors()
	if instance == null:
		errors = _find_cause(path, errors)
	if instance == null and errors.is_empty():
		errors.append("%s could not be loaded." % path.trim_prefix(MODS_FOLDER))
	return {"instance": instance, "errors": errors}


# A script that uses a broken one only says that it can't be loaded. This looks for the errors in the broken one itself.
static func _find_cause(path: String, errors: Array[String]) -> Array[String]:
	var seen: Array[String] = [path]
	for i in MOST_SCRIPTS:
		var used := find_used_script(errors, seen)
		if used == "":
			break
		seen.append(used)
		var catcher := ErrorCatcher.new()
		OS.add_logger(catcher)
		ResourceLoader.load(used, "", ResourceLoader.CACHE_MODE_IGNORE)
		OS.remove_logger(catcher)
		if catcher.get_errors().is_empty():
			break
		errors = catcher.get_errors()
	return errors


# The first script of a mod that the errors are about, or an empty text. Skips the ones in seen.
static func find_used_script(errors: Array[String], seen: Array[String]) -> String:
	var script_path := RegEx.create_from_string("\"(%s[^\"]+\\.gd)\"" % MODS_FOLDER)
	for error in errors:
		for found in script_path.search_all(error):
			if found.get_string(1) not in seen:
				return found.get_string(1)
	return ""


# Hears about the errors in scripts while it is added to the OS.
class ErrorCatcher extends Logger:
	var _errors: Array[String] = []
	# Errors can come from any thread.
	var _mutex := Mutex.new()


	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		var text := "%s, line %d: %s" % [file.trim_prefix(MODS_FOLDER), line, rationale if rationale != "" else code]
		_mutex.lock()
		if _errors.size() < MOST_ERRORS and text not in _errors:
			_errors.append(text)
		_mutex.unlock()


	func get_errors() -> Array[String]:
		_mutex.lock()
		var errors := _errors.duplicate()
		_mutex.unlock()
		return errors
