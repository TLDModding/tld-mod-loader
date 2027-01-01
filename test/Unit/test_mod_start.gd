extends GutTest

const _ModLoaderModStart = preload("res://addons/mod_loader/internal/mod_start.gd")

# The tests run in Godot's debugger, which stops at real mistakes in scripts. So these only pretend that there is one.


func _hear(catcher: Logger, file: String, line: int, text: String, type := Logger.ERROR_TYPE_SCRIPT) -> void:
	catcher._log_error("", file, line, text, "", false, type, [])


func test_a_good_script() -> void:
	var made := _ModLoaderModStart.make("res://mods-unpacked/test-mod1/mod_main.gd")

	assert_true(autofree(made.instance) is Node)
	assert_eq(made.errors.size(), 0)


func test_errors_say_where_they_are() -> void:
	var catcher := _ModLoaderModStart.ErrorCatcher.new()
	_hear(catcher, "res://mods-unpacked/Author-Mod/page.gd", 3, "Parse Error: Oops")

	assert_eq(catcher.get_errors(), ["Author-Mod/page.gd, line 3: Parse Error: Oops"])


func test_only_errors_in_scripts_count() -> void:
	var catcher := _ModLoaderModStart.ErrorCatcher.new()
	_hear(catcher, "core/object.cpp", 3, "Oops", Logger.ERROR_TYPE_ERROR)
	_hear(catcher, "core/object.cpp", 3, "Oops", Logger.ERROR_TYPE_WARNING)

	assert_eq(catcher.get_errors().size(), 0)


func test_it_stops_after_a_few() -> void:
	var catcher := _ModLoaderModStart.ErrorCatcher.new()
	for line in 20:
		_hear(catcher, "a.gd", line, "Oops")

	assert_eq(catcher.get_errors().size(), _ModLoaderModStart.MOST_ERRORS)


func test_the_broken_script_is_found() -> void:
	var page := "res://mods-unpacked/Author-Mod/page.gd"
	var errors: Array[String] = ["Author-Mod/mod_main.gd, line 2: Could not preload resource script \"%s\"." % page]

	assert_eq(_ModLoaderModStart.find_used_script(errors, []), page)
	assert_eq(_ModLoaderModStart.find_used_script(errors, [page]), "", "two scripts can use each other")
