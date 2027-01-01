extends RefCounted

const ModLoaderLog = preload("res://addons/mod_loader/api/log.gd")
const ModData = preload("res://addons/mod_loader/resources/mod_data.gd")
const VersionCheck = preload("res://addons/mod_loader/version_check.gd")


# This Class provides methods for working with dependencies.
# Currently all of the included methods are internal and should only be used by the mod loader itself.

const LOG_NAME := "ModLoader:Dependency"


# Run dependency checks on a mod, checking any dependencies it lists in its
# mod_manifest (ie. its manifest.json file). If a mod depends on another mod that
# hasn't been loaded, the dependent mod won't be loaded, if it is a required dependency.
#
# Parameters:
# - mod: A ModData object representing the mod being checked.
# - dependency_chain: An array that stores the IDs of the mods that have already
#   been checked to avoid circular dependencies.
# - is_required: A boolean indicating whether the mod is a required or optional
#   dependency. Optional dependencies will not prevent the dependent mod from
#   loading if they are missing.
#
# Returns: A boolean indicating whether a circular dependency was detected.
static func check_dependencies(mod: ModData, is_required := true, dependency_chain := []) -> bool:
	var dependency_type := "required" if is_required else "optional"
	# Get the dependency array based on the is_required flag
	var dependencies := mod.manifest.dependencies if is_required else mod.manifest.optional_dependencies
	# Get the ID of the mod being checked
	var mod_id := mod.dir_name

	ModLoaderLog.debug("Checking dependencies - mod_id: %s %s dependencies: %s" % [mod_id, dependency_type, dependencies], LOG_NAME)

	# Check for circular dependency
	if mod_id in dependency_chain:
		ModLoaderLog.debug("%s dependency check - circular dependency detected for mod with ID %s." % [dependency_type.capitalize(), mod_id], LOG_NAME)
		return true

	# Add mod_id to dependency_chain to avoid circular dependencies
	dependency_chain.append(mod_id)

	# Loop through each dependency listed in the mod's manifest
	for dependency_id in dependencies:
		# Check if dependency is missing
		if not ModLoaderStore.mod_data.has(dependency_id) or not ModLoaderStore.mod_data[dependency_id].is_loadable or not ModLoaderStore.mod_data[dependency_id].is_active:
			# Skip to the next dependency if it's optional
			if not is_required:
				ModLoaderLog.info("Missing optional dependency - mod: -> %s dependency -> %s" % [mod_id, dependency_id], LOG_NAME)
				continue
			_handle_missing_dependency(mod_id, dependency_id)
			# Flag the mod so it's not loaded later
			mod.is_loadable = false
			mod.is_active = false
		else:
			var dependency: ModData = ModLoaderStore.mod_data[dependency_id]

			if is_required and _is_outdated(mod, dependency):
				_handle_outdated_dependency(mod, dependency)
				mod.is_loadable = false
				mod.is_active = false
				continue

			# Increase the importance score of the dependency by 1
			dependency.importance += 1
			ModLoaderLog.debug("%s dependency -> %s importance -> %s" % [dependency_type.capitalize(), dependency_id, dependency.importance], LOG_NAME)

			# Check if the dependency has any dependencies of its own
			if dependency.manifest.dependencies.size() > 0:
				if check_dependencies(dependency, is_required, dependency_chain):
					return true

				# That can find out that the dependency won't be loaded either
				if is_required and not dependency.is_loadable:
					_handle_missing_dependency(mod_id, dependency_id)
					mod.is_loadable = false
					mod.is_active = false

	# Return false if all dependencies have been resolved
	return false


# Run load before check on a mod, checking any load_before entries it lists in its
# mod_manifest (ie. its manifest.json file). Add the mod to the dependency of the
# mods inside the load_before array.
static func check_load_before(mod: ModData) -> void:
	# Skip if no entries in load_before
	if mod.manifest.load_before.size() == 0:
		return

	ModLoaderLog.debug("Load before - In mod %s detected." % mod.dir_name, LOG_NAME)

	# For each mod id in load_before
	for load_before_id in mod.manifest.load_before:
		# Check if the load_before mod exists
		if not ModLoaderStore.mod_data.has(load_before_id):
			ModLoaderLog.debug("Load before - Skipping %s because it's missing" % load_before_id, LOG_NAME)
			continue

		var load_before_mod_dependencies := ModLoaderStore.mod_data[load_before_id].manifest.dependencies as PackedStringArray

		# Check if it's already a dependency
		if mod.dir_name in load_before_mod_dependencies:
			ModLoaderLog.debug("Load before - Skipping because it's already a dependency for %s" % load_before_id, LOG_NAME)
			continue

		# Add the mod to the dependency array
		load_before_mod_dependencies.append(mod.dir_name)
		ModLoaderStore.mod_data[load_before_id].manifest.dependencies = load_before_mod_dependencies

		ModLoaderLog.debug("Load before - Added %s as dependency for %s" % [mod.dir_name, load_before_id], LOG_NAME)


# Get the load order of mods, using a custom sorter
static func get_load_order(mod_data_array: Array) -> Array:
	# Add loadable mods to the mod load order array
	for mod in mod_data_array:
		mod = mod as ModData
		if mod.is_loadable:
			ModLoaderStore.mod_load_order.append(mod)

	# Sort mods by the importance value
	ModLoaderStore.mod_load_order.sort_custom(Callable(CompareImportance, "_compare_importance"))
	return  ModLoaderStore.mod_load_order


# Flags the mod as not loadable if something it needs has failed to start. Dependencies start first, so this is known by then.
#
# Returns: A boolean indicating whether the mod can still be started.
static func check_started_dependencies(mod: ModData) -> bool:
	for dependency_id in mod.manifest.dependencies:
		var dependency: ModData = ModLoaderStore.mod_data.get(dependency_id)
		# A mod that only wants to load before this one is in the dependencies too, but isn't needed.
		if dependency == null or dependency.is_loadable or mod.dir_name in dependency.manifest.load_before:
			continue
		_handle_missing_dependency(mod.dir_name, dependency_id)
		mod.is_loadable = false
	return mod.is_loadable


static func _is_outdated(mod: ModData, dependency: ModData) -> bool:
	var needed: String = mod.manifest.dependency_versions.get(dependency.dir_name, "")
	return VersionCheck.is_newer(needed, dependency.manifest.version_number)


static func _handle_outdated_dependency(mod: ModData, dependency: ModData) -> void:
	var needed: String = mod.manifest.dependency_versions[dependency.dir_name]
	ModLoaderLog.error("Outdated dependency - mod: -> %s dependency -> %s needs version %s or newer, but this is %s" % [mod.dir_name, dependency.dir_name, needed, dependency.manifest.version_number], LOG_NAME)
	if not ModLoaderStore.mod_outdated_dependencies.has(mod.dir_name):
		ModLoaderStore.mod_outdated_dependencies[mod.dir_name] = {}
	ModLoaderStore.mod_outdated_dependencies[mod.dir_name][dependency.dir_name] = needed


# Handles a missing dependency for a given mod ID. Logs an error message indicating the missing dependency and adds
# the dependency ID to the mod_missing_dependencies dictionary for the specified mod.
static func _handle_missing_dependency(mod_id: String, dependency_id: String) -> void:
	ModLoaderLog.error("Missing dependency - mod: -> %s dependency -> %s" % [mod_id, dependency_id], LOG_NAME)
	# if mod is not present in the missing dependencies array
	if not ModLoaderStore.mod_missing_dependencies.has(mod_id):
		# add it
		ModLoaderStore.mod_missing_dependencies[mod_id] = []

	# A mod that others need is checked again for each of them
	if not dependency_id in ModLoaderStore.mod_missing_dependencies[mod_id]:
		ModLoaderStore.mod_missing_dependencies[mod_id].append(dependency_id)


# Inner class so the sort function can be called by get_load_order()
class CompareImportance:
	# Custom sorter that orders mods by important
	static func _compare_importance(a: ModData, b: ModData) -> bool:
		if a.importance > b.importance:
			return true # a -> b
		else:
			return false # b -> a
