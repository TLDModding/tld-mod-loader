extends VBoxContainer

# The parts of the game's own Mods page that the loader relies on.

var note := Label.new()
var says := ""
var times_shown := 0


func _init() -> void:
	add_child(note)


func on_shown() -> void:
	times_shown += 1
	note.text = says
	note.visible = says != ""
