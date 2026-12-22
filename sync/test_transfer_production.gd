extends SceneTree
## This test only uses freshly randomized isolated namespaces.
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
func _initialize() -> void:
	var suffix := Crypto.new().generate_random_bytes(16).hex_encode()
	var origin := "sync_test_origin_" + suffix
	var branch := "sync_branch_fixture_" + suffix
	var output := ProjectSettings.globalize_path("user://sync_export_fixture_" + suffix)
	var origin_path := ProjectSettings.globalize_path("user://" + origin)
	if DirAccess.make_dir_absolute(origin_path) != OK:
		printerr("FAIL cannot create isolated namespace")
		quit(1)
		return
	var game := Session.new()
	game.begin(4,3871,1)
	var db := Archive.new(origin,true)
	var first_written := db.write(game.s)
	check(first_written,"create isolated slot")
	game.s.gold = 731
	var second_written := db.write(game.s) if first_written else false
	check(second_written,"write both generations")
	var first := FileAccess.get_file_as_bytes(db._path(4,0))
	var second := FileAccess.get_file_as_bytes(db._path(4,1))
	var other := Session.new()
	other.begin(5,9876,1)
	var other_written := Archive.new(origin,true).write(other.s)
	check(other_written,"create unrelated isolated slot")
	var other_before := FileAccess.get_file_as_bytes(db._path(5,0))
	var transfer := Transfer.new()
	var exported := transfer.export_record(origin,4,output)
	check(exported,"isolated source export")
	check(FileAccess.get_file_as_bytes(db._path(4,0)) == first and FileAccess.get_file_as_bytes(db._path(4,1)) == second,"both source generations unchanged")
	check(FileAccess.get_file_as_bytes(db._path(5,0)) == other_before,"unrelated slot unchanged")
	var imported_ok := transfer.import_record(output,branch,7) if exported else false
	check(imported_ok,"import into fresh branch")
	if imported_ok:
		var imported = Archive.new(branch,true).read_slot(7)
		check(imported != null and imported.gold == 731 and imported.slot == 7,"branch reopened")
		check(not transfer.import_record(output,branch,6),"existing branch protected")
	check(FileAccess.get_file_as_bytes(db._path(4,0)) == first and FileAccess.get_file_as_bytes(db._path(4,1)) == second and FileAccess.get_file_as_bytes(db._path(5,0)) == other_before,"source still unchanged")
	# Remove only files inside the uniquely named namespaces this test created.
	if first_written:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db._path(4,0)))
	if second_written:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db._path(4,1)))
	if other_written:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db._path(5,0)))
	DirAccess.remove_absolute(origin_path)
	if exported:
		DirAccess.remove_absolute(output.path_join("pilgrimage.edilas"))
		DirAccess.remove_absolute(output)
	if imported_ok:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + branch + "/7.0.edilas"))
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + branch))
	print("Isolated transfer checks %d, failures %d" % [checks,failures])
	quit(1 if failures else 0)
