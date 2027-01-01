extends GutTest

const ModManifest = preload("res://addons/mod_loader/resources/mod_manifest.gd")
const _ModLoaderFile = preload("res://addons/mod_loader/internal/file.gd")

const DISABLED_GAME_VERSION := "res://test_options/game_version_validation_disabled/options_game_version_validation_disabled.tres"


func before_each() -> void:
	ModLoaderStore._update_ml_options_from_options_resource(DISABLED_GAME_VERSION)


func _manifest_with(godot_fields: Dictionary) -> ModManifest:
	var mod_path := "res://mods-unpacked/test-mod1/"
	var data: Dictionary = _ModLoaderFile.load_manifest_file(mod_path)
	data.extra.godot.merge(godot_fields, true)
	return ModManifest.new(data, mod_path)


func test_hooked_scripts_are_read() -> void:
	var scripts := ["res://a.gd", "res://b/c.gd"]
	var manifest := _manifest_with({"hooked_scripts": scripts})

	assert_true(manifest.is_valid)
	assert_eq(Array(manifest.hooked_scripts), scripts)


func test_hooked_scripts_are_optional() -> void:
	var manifest := _manifest_with({})

	assert_true(manifest.is_valid)
	assert_eq(manifest.hooked_scripts.size(), 0)


func test_mod_loader_version_is_a_list(params = use_parameters([
	[["1.0.0"], true],
	[["1.0.0", "1.1.0"], true],
	[[], false],
	["1.0.0", false],
	[["1.0"], false],
])) -> void:
	assert_eq(_manifest_with({"compatible_mod_loader_version": params[0]}).is_valid, params[1])


func test_dependency_versions(params = use_parameters([
	[{}, true],
	[{"Author-Library": "1.2.0"}, true],
	[{"Author-Library": "1.2"}, false],
	[{"Author-Library": 1.2}, false],
	[{"Author-Other": "1.2.0"}, false],
	["1.2.0", false],
])) -> void:
	var mod_path := "res://mods-unpacked/test-mod1/"
	var data: Dictionary = _ModLoaderFile.load_manifest_file(mod_path)
	data.dependencies = ["Author-Library"]
	data.extra.godot.dependency_versions = params[0]
	var manifest := ModManifest.new(data, mod_path)

	assert_eq(manifest.is_valid, params[1])
	if params[1]:
		assert_eq(manifest.dependency_versions, params[0])
