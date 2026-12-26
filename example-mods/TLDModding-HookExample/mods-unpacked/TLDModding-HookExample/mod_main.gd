extends Node

const HookChain := preload("res://addons/mod_loader/api/hook_chain.gd")

const LOG_NAME := "TLDModding-HookExample"
# Has to be listed in the manifest's hooked_scripts too, or the hook is refused.
const BUILD_STAMP := "res://addons/tld_items/tld_build_stamp.gd"

var _logged := false


func _init() -> void:
	ModLoaderMod.add_hook(_text, BUILD_STAMP, "text")


# Runs in place of the game's text(), which only the menu's version label uses.
# Core.version() would be a bad choice, because saves and multiplayer compare it.
func _text(chain: HookChain) -> String:
	var stamp: String = chain.execute_next()
	# The menu asks for this again and again, so it is only logged the first time.
	if not _logged:
		_logged = true
		print("%s: hook ran" % LOG_NAME)
	return "Modded  " + (stamp if stamp != "" else Core.version())
