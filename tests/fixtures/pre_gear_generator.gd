extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
func _initialize() -> void:
	quit(1)
	var game := Session.new()
	game.begin(1, 68719, 1)
	var state = game.s
	state.bag["sword"] = 2
	state.bag["hide_coat"] = 1
	state.craft.armor = "hide_coat"
	state.blocks[Vector2i(10,10)] = ["chest"]
	state.blocks[Vector2i(11,10)] = ["chest"]
	state.craft.chests[Vector2i(10,10)] = {"sword":1,"wood":4}
	state.craft.chests[Vector2i(11,10)] = {"hide_coat":1}
	state.craft.chests["home"] = {"sword":1}
	var archive := Archive.new("edilas_legacy_fixture_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if not archive.write(state):
		printerr("WRITE FAILED " + archive.error)
		return
	print("SAVED " + ProjectSettings.globalize_path(archive._path(1,0)))
	quit(0)
