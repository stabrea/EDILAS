extends SceneTree
const Game = preload("res://main.gd")
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
var fails := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL transfer UI ", label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	# This fixture creates and enumerates branches. It must never run in a player user directory.
	var user_name := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not user_name.begins_with("EDILAS_QA_"):
		printerr("FAIL transfer UI requires isolated EDILAS_QA user directory")
		quit(1)
		return
	var source := "sync_test_ui_" + Crypto.new().generate_random_bytes(12).hex_encode()
	var parent := ProjectSettings.globalize_path("user://transfer_ui_" + Crypto.new().generate_random_bytes(12).hex_encode())
	check(DirAccess.make_dir_absolute(parent) == OK, "isolated export parent")
	var run := Session.new()
	run.begin(1, 923, 0)
	run.s.gold = 137
	run.s.flags["transfer_fixture_id"] = source
	var db := Archive.new(source,true)
	check(db.write(run.s), "create isolated source")
	var game := Game.new()
	game.testing = true
	root.add_child(game)
	await process_frame
	game.archive = db
	game._home_archive = db
	game.pages.archive = db
	game._title()
	game._action("transfer")
	check(game.stack.has("root:transfer"), "title opens transfer panel")
	var data: Dictionary = game.pages.make(null,"transfer")
	check(data.rows.any(func(row: Dictionary) -> bool: return row.id == "export_record:1"), "export action shown for selected record")
	game._transfer_mode = "export_record"
	game._transfer_slot = 1
	game._transfer_source = source
	game._transfer_selected(parent)
	var dirs := DirAccess.open(parent)
	var export_folder := ""
	if dirs:
		dirs.list_dir_begin()
		var item := dirs.get_next()
		while not item.is_empty():
			if item.begins_with("EDILAS-export-"):
				export_folder = parent.path_join(item)
			item = dirs.get_next()
		dirs.list_dir_end()
	check(FileAccess.file_exists(export_folder.path_join("pilgrimage.edilas")), "export folder contains validated record")
	game._transfer_mode = "import_record"
	game._transfer_selected(export_folder)
	check(game.stack.back()=="root:review_file" and game._file_review.pending(),"folder imports ask before creating a copy")
	var decision: Dictionary = game._file_review.panel()
	check(decision.body.contains("Same copy as Record 01"),"folder import compares the same revision")
	for row: Dictionary in decision.rows:
		if row.id.begins_with("confirm_copy:"):
			game._select(row.id)
			break
	data = game.pages.make(null,"transfer")
	var branch := ""
	for row: Dictionary in data.rows:
		if str(row.id).begins_with("open_transfer:sync_branch_"):
			var candidate := str(row.id).get_slice(":",1)
			var probe := Archive.new(candidate,true).read_slot(1)
			if probe != null and probe.flags.get("transfer_fixture_id", "") == source:
				branch = candidate
				break
	check(not branch.is_empty(), "new branch listed")
	if not branch.is_empty():
		game._select("open_transfer:" + branch + ":1")
		check(game.s != null and game.s.gold == 137, "branch loads saved state")
		check(game.archive._directory.ends_with(branch) and game.pages.archive == game.archive, "active archive and pages use branch")
		if game.s == null:
			game.music.shutdown()
			game.queue_free()
			quit(1)
			return
		game.s.gold = 136
		check(game.save(false), "branch saves")
		game._title()
		check(game.archive == db and game.pages.archive == db, "return title restores original archive")
		check(db.read_slot(1).gold == 137, "original record unchanged")
		var branch_db := Archive.new(branch,true)
		check(branch_db.read_slot(1).gold == 136, "branch save survives reopen")
		var next_run := Session.new()
		next_run.begin(2, 456, 0)
		next_run.s.flags.resume_story = "intro"
		check(branch_db.write(next_run.s), "create separate branch slot with pending story")
		data = game.pages.make(null,"transfer")
		check(data.rows.any(func(row: Dictionary) -> bool: return row.id == "open_transfer:%s:2" % branch), "later branch slot appears")
		check(data.rows.any(func(row: Dictionary) -> bool: return row.id == "export_branch:%s:2" % branch), "later branch slot can be exported")
		game._open("root:transfer")
		game._select("open_transfer:%s:2" % branch)
		check(game.s != null and game.s.slot == 2, "later branch slot opens")
		check(game.stack.has("story:intro"), "pending story resumes on branch load")
		game._title()
		game._open("root:transfer")
		game._transfer_mode = "export_record"
		game._transfer_source = branch
		game._transfer_slot = 2
		game._transfer_selected(parent)
		var found_branch_export := false
		var dir2 := DirAccess.open(parent)
		dir2.list_dir_begin()
		var item2 := dir2.get_next()
		while not item2.is_empty():
			var candidate := parent.path_join(item2).path_join("pilgrimage.edilas")
			if item2.begins_with("EDILAS-export-") and item2 != export_folder.get_file() and FileAccess.file_exists(candidate):
				var raw := FileAccess.get_file_as_bytes(candidate)
				found_branch_export = raw.decode_u16(10) == 2
				DirAccess.remove_absolute(candidate)
				DirAccess.remove_absolute(parent.path_join(item2))
			item2 = dir2.get_next()
		dir2.list_dir_end()
		check(found_branch_export, "later branch exported with its actual slot")
		for slot: int in [1,2]:
			for i: int in 2:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(branch_db._path(slot,i)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + branch))
	for i: int in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db._path(1,i)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + source))
	DirAccess.remove_absolute(export_folder.path_join("pilgrimage.edilas"))
	DirAccess.remove_absolute(export_folder)
	DirAccess.remove_absolute(parent)
	game.music.shutdown()
	await create_timer(0.3,true,false,true).timeout
	game.queue_free()
	await process_frame
	await create_timer(0.3,true,false,true).timeout
	print("TRANSFER UI ", checks, " checks ", fails, " failures")
	quit(1 if fails else 0)
