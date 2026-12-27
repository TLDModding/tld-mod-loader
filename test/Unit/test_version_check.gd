extends GutTest

const VersionCheck = preload("res://addons/mod_loader/version_check.gd")


func test_only_a_newer_version_counts(params = use_parameters([
	["1.0.1", "1.0.0", true],
	["v1.0.1", "1.0.0", true],
	["1.10.0", "1.9.0", true],
	["2.0.0", "1.9.9", true],
	["1.0.0", "1.0.0", false],
	["1.0.0", "1.0.1", false],
	["1.0.0", "1.0.0-beta.1", true],
	["1.0.0-beta.1", "1.0.0", false],
	["latest", "1.0.0", false],
	["", "1.0.0", false],
])) -> void:
	assert_eq(VersionCheck.is_newer(params[0], params[1]), params[2])


func test_tells_about_an_update_only_when_there_is_one(params = use_parameters([
	[HTTPRequest.RESULT_SUCCESS, 200, '{"version":"v1.1.0"}', "1.1.0"],
	[HTTPRequest.RESULT_SUCCESS, 200, '{"version":"1.0.0"}', ""],
	[HTTPRequest.RESULT_SUCCESS, 404, '{"version":"1.1.0"}', ""],
	[HTTPRequest.RESULT_CANT_CONNECT, 0, "", ""],
	[HTTPRequest.RESULT_SUCCESS, 200, "<html>", ""],
	[HTTPRequest.RESULT_SUCCESS, 200, "[]", ""],
	[HTTPRequest.RESULT_SUCCESS, 200, '{"version":null}', ""],
])) -> void:
	# Never added to the tree, so it doesn't ask the real Workshop.
	var check: HTTPRequest = autofree(VersionCheck.new())
	check.installed_version = "1.0.0"
	var found := [""]
	check.update_found.connect(func(version: String) -> void: found[0] = version)

	check._on_request_completed(params[0], params[1], PackedStringArray(), (params[2] as String).to_utf8_buffer())

	assert_eq(found[0], params[3])
