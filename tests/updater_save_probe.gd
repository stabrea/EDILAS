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
	if mode == "write" and DirAccess.dir_exists_absolute(archive._directory):
		quit(1)
		return
	# Exercise the public 1.0 record and a legacy record without mine variants.
	for slot: int in [1,2]:
		if not _verify_record(archive,mode,slot):
			quit(1)
			return
	print("Packaged game save ",mode," OK")
	quit(0)

func _verify_record(archive: Archive, mode: String, slot: int) -> bool:
	var session := Session.new()
	if mode == "write":
		session.begin(slot,73411+slot,1)
		session.s.gold = 136+slot
		if slot == 2:
			session.s.flags.erase("mine_ruleset")
	else:
		var pilgrim = archive.read_slot(slot)
		if pilgrim == null or pilgrim.gold != (137 if mode == "reopen" else 136)+slot or pilgrim.seed_value != 73411+slot:
			printerr("FAIL upgrade balance or seed for slot ",slot," ",archive.error)
			return false
		if (slot == 1 and pilgrim.flags.get("mine_ruleset") != 1) or (slot == 2 and pilgrim.flags.has("mine_ruleset")):
			printerr("FAIL upgrade mine rules for slot ",slot)
			return false
		session.restore(pilgrim)
		session.s.gold += 1
	if mode != "reopen" and not archive.write(session.s):
		printerr("FAIL upgrade write ",archive.error)
		return false
	return true
