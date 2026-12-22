extends SceneTree
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
var checks := 0
var failures := 0
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", text)
func _initialize() -> void:
	var suffix := Crypto.new().generate_random_bytes(8).hex_encode()
	var origin := "sync_test_origin_" + suffix
	var dest := "sync_branch_dest_" + suffix
	var output_name := "sync_export_" + suffix
	var output := ProjectSettings.globalize_path("user://" + output_name)
	var bad_name := "sync_export_bad_" + suffix
	var bad := ProjectSettings.globalize_path("user://" + bad_name)
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path("user://" + origin)) != OK:
		printerr("FAIL isolated source folder exists")
		quit(1)
		return
	var game := Session.new()
	game.begin(1,1234,1)
	game.s.gold = 421
	var archive := Archive.new(origin,true)
	check(archive.write(game.s),"create source")
	var source_path := archive._path(1,0)
	var source_before := FileAccess.get_file_as_bytes(source_path)
	var transfer := Transfer.new()
	check(not transfer.export_record("slots",13,output),"invalid production slot refused without reading it")
	check(not transfer.export_record(origin,1,"relative_path"),"relative output refused")
	check(transfer.export_record(origin,1,output),"export validated record")
	check(not transfer.export_record(origin,1,output),"export does not overwrite")
	check(not transfer.import_record(output,"slots",2),"production destination refused")
	check(not transfer.import_record(output,dest,13),"invalid slot rejected")
	check(transfer.import_record(output,dest,2),"import into fresh isolated folder")
	var imported = Archive.new(dest,true).read_slot(2)
	check(imported != null and imported.gold == 421 and imported.seed_value == 1234 and imported.slot == 2,"reopened retargeted record")
	check(not transfer.import_record(output,dest,3),"existing destination protected")
	check(FileAccess.get_file_as_bytes(source_path) == source_before,"source unchanged")
	var path := bad
	if DirAccess.make_dir_absolute(path) != OK:
		printerr("FAIL isolated malformed-input folder exists")
		quit(1)
		return
	var f := FileAccess.open(path.path_join("pilgrimage.edilas"),FileAccess.WRITE)
	var garbage := source_before.duplicate()
	garbage[Archive.HEADER+5] ^= 1
	f.store_buffer(garbage)
	f.close()
	var bad_dest := "sync_test_bad_" + suffix
	check(not transfer.import_record(bad,bad_dest,1),"corruption rejected")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://"+bad_dest)),"invalid import creates no destination")
	# A new-version header must protect the destination even if the remainder is intact.
	var future := source_before.duplicate()
	future.encode_u16(4,99)
	f = FileAccess.open(path.path_join("pilgrimage.edilas"),FileAccess.WRITE)
	f.store_buffer(future)
	f.close()
	check(not transfer.import_record(bad,bad_dest,1),"future version rejected")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://"+bad_dest)),"future version does not create destination")
	# Re-signing a header with a mismatched embedded slot is insufficient.
	var data: Dictionary = bytes_to_var(source_before.slice(Archive.HEADER,-Archive.DIGEST))
	data.slot = 9
	var forged := archive._encode(1,1,var_to_bytes(data))
	f = FileAccess.open(path.path_join("pilgrimage.edilas"),FileAccess.WRITE)
	f.store_buffer(forged)
	f.close()
	check(not transfer.import_record(bad,bad_dest,1),"mismatched payload slot rejected")
	check(FileAccess.get_file_as_bytes(source_path) == source_before,"source remains byte-identical")
	# Refuse to silently export an older recovered generation.
	game.s.gold = 777
	check(archive.write(game.s),"write second source generation")
	var newer := archive._path(1,1)
	var broken_newer := FileAccess.get_file_as_bytes(newer)
	broken_newer[Archive.HEADER+5] ^= 1
	f = FileAccess.open(newer,FileAccess.WRITE)
	f.store_buffer(broken_newer)
	f.close()
	var recovered_export := ProjectSettings.globalize_path("user://sync_export_recovered_" + suffix)
	check(not transfer.export_record(origin,1,recovered_export) and transfer.error.contains("damaged"),"recovered source cannot silently export")
	check(not DirAccess.dir_exists_absolute(recovered_export),"recovered source produces no export")
	# Retain uniquely created test artifacts rather than delete paths after failures.
	print("Local transfer checks %d, failures %d" % [checks,failures])
	quit(1 if failures else 0)
