extends GutTest

const _ModLoaderHooks = preload("res://addons/mod_loader/internal/hooks.gd")
const _ModLoaderHookSources = preload("res://addons/mod_loader/internal/hook_sources.gd")
const ModLoaderHookChain = preload("res://addons/mod_loader/api/hook_chain.gd")
const _ModLoaderModHookPreProcessor = preload("res://addons/mod_loader/internal/mod_hook_preprocessor.gd")

const SCRIPT_PATH := "res://not_a_real_script.gd"


func after_each() -> void:
	ModLoaderStore.modding_hooks.clear()
	ModLoaderStore.hooked_script_paths.clear()
	_ModLoaderHooks.any_mod_hooked = false
	_ModLoaderHookSources.status = _ModLoaderHookSources.Status.NONE
	_ModLoaderHookSources._scripts.clear()


func _vanilla(value: int) -> int:
	return value + 1


func _double(chain: ModLoaderHookChain, value: int) -> int:
	return chain.execute_next([value]) * 2


func _add_ten(chain: ModLoaderHookChain, value: int) -> int:
	return chain.execute_next([value + 10])


func test_without_hooks_the_game_function_runs() -> void:
	assert_eq(_ModLoaderHooks.call_hooks(_vanilla, [1], 0), 2)


func test_hooks_change_arguments_and_results() -> void:
	ModLoaderMod.add_hook(_double, SCRIPT_PATH, "f")
	ModLoaderMod.add_hook(_add_ten, SCRIPT_PATH, "f")

	assert_eq(_ModLoaderHooks.call_hooks(_vanilla, [1], _ModLoaderHooks.get_hook_hash(SCRIPT_PATH, "f")), 24)
	assert_eq(ModLoaderStore.hooked_script_paths, {SCRIPT_PATH: ["f"]})


# The loader's classes have no global names in the game, so generated code that uses one would not compile there.
func test_generated_code_uses_no_global_names() -> void:
	var pre_processor := _ModLoaderModHookPreProcessor.new()

	for check: bool in [true, false]:
		pre_processor.process_begin()
		var source := pre_processor.process_script("res://test_mod_hook_preprocessor/test_script_B.gd", check)

		assert_false(source.contains("_ModLoaderHooks"))
		assert_true(source.contains("hooks.gd\").call_hooks("))


func test_sources_are_only_used_when_ready() -> void:
	_ModLoaderHookSources._scripts[SCRIPT_PATH] = true

	_ModLoaderHookSources.status = _ModLoaderHookSources.Status.OUT_OF_DATE
	assert_false(_ModLoaderHookSources.has_script_source(SCRIPT_PATH))

	_ModLoaderHookSources.status = _ModLoaderHookSources.Status.READY
	assert_true(_ModLoaderHookSources.has_script_source(SCRIPT_PATH))
	assert_false(_ModLoaderHookSources.has_script_source("res://other.gd"))


func test_sources_from_another_game_version_are_noticed() -> void:
	var exe := OS.get_executable_path()
	var info := {
		"exe_size": FileAccess.open(exe, FileAccess.READ).get_length(),
		"exe_modified": FileAccess.get_modified_time(exe),
	}
	assert_true(_ModLoaderHookSources._is_from_this_game(info))

	for key: String in info:
		var changed := info.duplicate()
		changed[key] += 1
		assert_false(_ModLoaderHookSources._is_from_this_game(changed), key)

	assert_false(_ModLoaderHookSources._is_from_this_game({}))
