extends SceneTree
## No real slot is enumerated, created, or changed.
const Game = preload("res://main.gd")
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Android transfer UI ",label)
func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()
func _run() -> void:
	var qa := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not qa.begins_with("EDILAS_QA_"):
		printerr("FAIL isolated QA directory required")
		quit(1)
		return
	var suffix := Crypto.new().generate_random_bytes(12).hex_encode()
	var source := "sync_test_android_" + suffix
	var origin := ProjectSettings.globalize_path("user://" + source)
	if DirAccess.make_dir_absolute(origin) != OK:
		printerr("FAIL synthetic namespace not fresh")
		quit(1)
		return
	var session := Session.new()
	session.begin(1,1783,0)
	var archive := Archive.new(source,true)
	check(archive.write(session.s),"write synthetic source")
	var before := FileAccess.get_file_as_bytes(archive._path(1,0))
	var game := Game.new()
	game.testing = true
	root.add_child(game)
	await process_frame
	game.archive = archive
	game._home_archive = archive
	game.pages.archive = archive
	game._title()
	game._open("root:transfer")
	game._transfer_mode = "android_export"
	game._transfer_source = source
	game._transfer_slot = 2
	check(not game._transfer_android_export_ready(),"empty slot blocked before document creation")
	check(game._transfer_mode.is_empty() and not game._receipt.is_empty(),"invalid export clears mode and explains error")
	check(FileAccess.get_file_as_bytes(archive._path(1,0)) == before,"failed check preserves source")
	game._transfer_mode = "android_export"
	game._transfer_slot = 1
	check(game._transfer_android_export_ready(),"valid synthetic source passes guard")
	check(game._transfer_mode == "android_export","successful guard preserves pending mode")
	game._transfer_dialog.canceled.emit()
	check(game._transfer_mode.is_empty(),"picker cancellation clears pending operation")
	var line := LineEdit.new()
	var text := TextEdit.new()
	var ordinary := Button.new()
	for op: String in ["android_import","android_export"]:
		check(Game._transfer_should_hide_keyboard("Android",op,null),"Android picker hides keyboard without editable focus")
		check(Game._transfer_should_hide_keyboard("Android",op,ordinary),"Android picker hides keyboard on ordinary control")
		check(not Game._transfer_should_hide_keyboard("Android",op,line),"Android line edit focus preserved")
		check(not Game._transfer_should_hide_keyboard("Android",op,text),"Android text edit focus preserved")
		check(not Game._transfer_should_hide_keyboard("macOS",op,null),"desktop keyboard unaffected")
		check(not Game._transfer_should_hide_keyboard("Web",op,null),"Web keyboard unaffected")
	check(not Game._transfer_should_hide_keyboard("Android","import_record",null),"unrelated operation unaffected")
	game._transfer_mode = "android_import"
	game._transfer_dialog_cancelled()
	check(game._transfer_mode.is_empty(),"explicit cancel callback clears mode")
	line.free()
	text.free()
	ordinary.free()
	game._transfer_mode = "android_import"
	game._transfer_file_selected("file:///not-a-content-uri")
	check(game._transfer_mode.is_empty() and game.folio._source_receipt.contains("did not return"),"invalid Android URI rejected")
	check(FileAccess.get_file_as_bytes(archive._path(1,0)) == before,"cancel and bad URI preserve source")
	game._transfer_mode = "android_import"
	game.stack.clear()
	game._transfer_file_selected("content://late-selection")
	check(game._transfer_mode.is_empty(),"late picker callback outside route is discarded")
	game._title()
	game._open("root:transfer")
	game._transfer_mode = "android_export"
	game._back()
	check(game._transfer_mode.is_empty(),"leaving transfer route cancels pending selection")
	check(FileAccess.get_file_as_bytes(archive._path(1,0)) == before,"late callback and route change preserve source")
	game.music.shutdown()
	await create_timer(0.3,true,false,true).timeout
	game.queue_free()
	await process_frame
	await create_timer(0.3,true,false,true).timeout
	print("Android transfer UI checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
