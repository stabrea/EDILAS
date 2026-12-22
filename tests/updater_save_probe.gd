extends SceneTree

const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")

func _initialize() -> void:
	var folder := OS.get_environment("EDILAS_UPGRADE_QA")
	var mode := OS.get_environment("EDILAS_UPGRADE_STEP")
	if not folder.get_file().begins_with("edilas-upgrade-") or not folder.is_absolute_path():
		quit(1)
		return
	var archive := Archive.new("qa",true)
	archive._directory = folder.path_join("qa")
	var session := Session.new()
	if mode == "write":
		if DirAccess.dir_exists_absolute(archive._directory):
			quit(1)
			return
		session.begin(1,73412,1)
		session.s.gold = 137
	else:
		var pilgrim = archive.read_slot(1)
		if pilgrim == null or pilgrim.gold != (138 if mode == "reopen" else 137) or pilgrim.seed_value != 73412 or pilgrim.flags.has("mine_ruleset"):
			printerr("FAIL upgrade save ",archive.error)
			quit(1)
			return
		session.restore(pilgrim)
		session.s.gold = 138
	if mode != "reopen" and not archive.write(session.s):
		printerr("FAIL upgrade write ",archive.error)
		quit(1)
		return
	print("Packaged game save ",mode," OK")
	quit(0)
