extends SceneTree
## Synthetic archives only, no production slots or fixed cleanup paths.
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)
func _initialize() -> void:
	quit(1)
	var suffix := Crypto.new().generate_random_bytes(16).hex_encode()
	var origin := "sync_test_origin_" + suffix
	var branch := "sync_branch_bytes_" + suffix
	var invalid := "sync_branch_invalid_" + suffix
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path("user://" + origin)) != OK:
		printerr("FAIL synthetic origin creation")
		quit(1)
		return
	var game := Session.new()
	game.begin(4,9017,1)
	game.s.gold = 731
	var db := Archive.new(origin,true)
	check(db.write(game.s),"write synthetic source")
	var source := FileAccess.get_file_as_bytes(db._path(4,0))
	var t := Transfer.new()
	check(t.read_record(origin,0).is_empty(),"invalid source slot rejected")
	check(t.read_record("invalid_source",4).is_empty(),"invalid source namespace rejected")
	var bytes: PackedByteArray = t.read_record(origin,4)
	check(bytes == source and not bytes.is_empty(),"export bytes exact")
	var oversized := PackedByteArray()
	oversized.resize(Archive.LIMIT + 1)
	check(not t.import_bytes(oversized,invalid,1),"oversized input rejected")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://"+invalid)),"oversized input creates no branch")
	check(not t.import_bytes(PackedByteArray(),invalid,1),"empty input rejected")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://"+invalid)),"empty input creates no branch")
	var bad := bytes.duplicate()
	bad[Archive.HEADER+5] ^= 1
	check(not t.import_bytes(bad,invalid,1),"corrupt input rejected")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://"+invalid)),"corrupt input creates no branch")
	check(not t.import_bytes(bytes,"slots",1),"production destination rejected")
	check(not t.import_bytes(bytes,branch,13),"invalid destination slot rejected")
	check(t.import_bytes(bytes,branch,7),"valid bytes import to fresh branch")
	var reopened = Archive.new(branch,true).read_slot(7)
	check(reopened != null and reopened.slot == 7 and reopened.gold == 731 and reopened.seed_value == 9017,"imported state preserves data and changes slot")
	check(not t.import_bytes(bytes,branch,6),"existing branch cannot be overwritten")
	check(FileAccess.get_file_as_bytes(db._path(4,0)) == source,"source remains byte-identical")
	print("Transfer byte checks %d, failures %d" % [checks,failures])
	quit(1 if failures else 0)
