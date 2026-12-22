extends SceneTree
## Real settings and folio signals in an isolated QA namespace.
class Game extends "res://main.gd":
	func _release_source() -> Variant:
		return {"owner":"","repo":""}
	func _mac_updates_enabled() -> bool:
		return false
const Checker = preload("res://updater/checker.gd")
var failures := 0
var checks := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL updater UI ", label)
func _initialize() -> void:
	_run.call_deferred()
func frames(n: int = 5) -> void:
	for i: int in n:
		await process_frame
func choose(game: Node, id: String) -> bool:
	if id=="page:updates":
		var tab := game.folio.book.find_child("Update",true,false) as Button
		if tab:
			tab.pressed.emit()
			return game.stack.back()=="root:updates"
		return false
	for button: Button in game.folio.rows:
		if button.get_meta("id", "") == id:
			button.pressed.emit()
			return true
	return false
func simulated_flow(game: Node, label: String) -> void:
	var before: Array = [game.controls.master, game.controls.music, game.controls.effects, game.controls.ambient, game.controls.text_scale]
	game._update_checked({"state":"available", "message":"Synthetic candidate", "version":8, "asset_url":"", "asset_size":5, "sha256":""})
	await frames()
	check(game.pages.update_available and choose(game,"download_update"), label + " available download action")
	await frames()
	check(not game.pages.update_downloading and game.pages.update_status.contains("invalid"), label + " invalid mocked download is rejected")
	game.pages.update_downloading = true
	game._install_after_download = true
	game._update_refresh()
	check(game.folio.rows.size()==1 and choose(game,"cancel_update"),label+" cancel available while downloading")
	check(not game.pages.update_downloading and not game._install_after_download and game.pages.update_status.contains("canceled"),label+" cancel clears pending handoff")
	var path := "user://updates/stage-" + Crypto.new().generate_random_bytes(16).hex_encode() + ".apk"
	check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://updates")) == OK, label + " QA storage available")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		check(false, label + " synthetic file created")
		return
	file.store_buffer("dummy".to_utf8_buffer())
	file.close()
	game.pages.update_downloading = true
	game._install_after_download = true
	game._update_downloaded({"state":"ready","message":"Synthetic download complete", "path":path})
	await frames()
	check(not game._install_after_download and game.pages.update_status.contains("only available on Android"), label + " Update requests handoff once on foreground completion")
	check(game.pages.update_downloaded and not game.pages.update_downloading and choose(game,"install_update"), label + " ready installer action")
	await frames()
	check(game.pages.update_status.contains("only available on Android") and FileAccess.file_exists(path), label + " unavailable installer preserves file")
	game._update_handoff = true
	game._update_installer_opened = false
	game._update_refresh()
	await frames()
	check(not choose(game,"install_update") and not choose(game,"discard_update"),label+" pending installer hides unsafe actions")
	game._update_action("discard_update")
	check(FileAccess.file_exists(path), label + " pending installer cannot discard")
	check(not game.pages.update_installer_active, label + " pending does not offer closed action")
	game._root("installer_closed")
	check(game._update_handoff, label + " forged close cannot clear pending handoff")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(game._update_handoff, label + " focus return does not clear pending handoff")
	game._update_installer_outcome("permission_required", "Synthetic permission required")
	await frames()
	check(game.folio.rows.any(func(b: Button) -> bool: return b.get_meta("id")=="source_settings"),label+" explicit Android settings option")
	check(not game._update_handoff and not game.pages.update_installer_active, label + " denied permission releases pending guard")
	check(choose(game,"install_update"), label + " permission denial permits retry")
	await frames()
	game._update_handoff = true
	game._update_installer_outcome("installer_opened", "Synthetic installer opened")
	await frames()
	check(game._update_handoff and game.pages.update_installer_active, label + " opened installer keeps guard and offers close")
	check(choose(game,"installer_closed"), label + " explicit installer-closed action visible")
	await frames()
	check(not game._update_handoff and not game.pages.update_installer_active, label + " explicit close releases guard")
	var closed_status: String = game.pages.update_status
	game._root("installer_closed")
	check(game.pages.update_status == closed_status and not game._update_handoff, label + " repeated close ignored")
	check(choose(game,"install_update"), label + " installer retry reachable")
	await frames()
	check(game.pages.update_status.contains("only available on Android"), label + " retry reports unsupported platform")
	check(choose(game,"discard_update"), label + " discard action exists")
	await frames()
	check(not FileAccess.file_exists(path) and not game.pages.update_downloaded, label + " explicit discard removes only staged file")
	check(before == [game.controls.master, game.controls.music, game.controls.effects, game.controls.ambient, game.controls.text_scale], label + " settings unchanged")
	game._update_candidate = {}
	game.pages.update_available = false

func make_retained() -> String:
	var path := "user://updates/stage-" + Crypto.new().generate_random_bytes(16).hex_encode() + ".apk"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://updates")) != OK:
		return ""
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer("synthetic retained".to_utf8_buffer())
	f.close()
	return path

func retained_flow(game: Node, path: String, label: String) -> void:
	check(not path.is_empty() and FileAccess.file_exists(path),label + " prior file exists")
	game._show()
	await frames()
	var id := "discard_old_update:" + path.get_file()
	check(game.pages.update_retained.has(path),label + " prior file discovered")
	game._update_handoff = true
	check(choose(game,id),label + " prior discard action exists")
	await frames()
	check(FileAccess.file_exists(path) and game.pages.update_status.contains("installer"),label + " handoff prevents deletion")
	game._update_handoff = false
	var sentinel := "user://updates/unrelated-" + Crypto.new().generate_random_bytes(8).hex_encode() + ".apk"
	var f := FileAccess.open(sentinel,FileAccess.WRITE)
	if f == null:
		check(false,label + " sentinel created")
		return
	f.store_buffer("unrelated".to_utf8_buffer())
	f.close()
	game._root("discard_old_update:" + sentinel.get_file())
	check(FileAccess.file_exists(sentinel),label + " unrelated path not deleted")
	game._root("discard_old_update:../" + path.get_file())
	check(FileAccess.file_exists(path),label + " traversal rejected")
	game._show()
	await frames()
	check(choose(game,id),label + " explicit discard action reachable")
	await frames()
	check(not FileAccess.file_exists(path),label + " explicit discard removes old file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sentinel))

func _run() -> void:
	var user_name := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not user_name.begins_with("EDILAS_QA_"):
		printerr("FAIL updater UI requires isolated EDILAS_QA user directory")
		quit(1)
		return
	var old_title := make_retained() # Before startup, emulates retained file from prior process.
	var game := Game.new()
	game.testing = true
	root.add_child(game)
	await frames()
	game._action("options")
	await frames()
	check(game.stack == ["root:settings"], "title opens settings")
	check(choose(game,"page:updates"), "title settings has Update tab")
	await frames()
	check(game.stack.back() == "root:updates", "updates page opens from title")
	await retained_flow(game,old_title,"title restart")
	check(choose(game,"check_update"), "check button exists")
	await frames()
	check(game.pages.update_status.contains("No official release source"), "desktop reports unconfigured source honestly")
	await simulated_flow(game,"title")
	game.folio.book.back.pressed.emit()
	await frames()
	check(game.stack.is_empty() and game.s == null, "Back returns to title")
	var checker := Checker.new()
	root.add_child(checker)
	await frames()
	var blank: Dictionary = checker.check("","",7)
	check(blank.get("state") == "unconfigured" and str(blank.get("message")).contains("configured"), "empty source clearly unconfigured")
	checker.queue_free()
	game._resume()
	game.session.begin(1,1927,0)
	game._activate()
	await frames()
	var original: Vector2 = game.s.pos
	game._open("root:pause")
	await frames()
	check(choose(game,"page:settings"), "pause has Settings row")
	await frames()
	var old_in_game := make_retained()
	check(choose(game,"page:updates"), "in-game settings has Update tab")
	await frames()
	await retained_flow(game,old_in_game,"in-game")
	check(choose(game,"check_update"), "in-game check button exists")
	await frames()
	check(game.pages.update_status.contains("No official release source"), "in-game result truthful")
	await simulated_flow(game,"in-game")
	game._back()
	await frames()
	check(game.stack == ["root:pause"] and game.s.pos == original, "Back returns to pause and preserves active journey")
	game.music.shutdown()
	game.queue_free()
	await create_timer(0.3,true,false,true).timeout
	print("Updater UI checks ",checks," failures ",failures)
	quit(0 if failures == 0 else 1)
