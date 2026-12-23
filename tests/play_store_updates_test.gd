extends SceneTree
## Exercise the store edition without contacting Google Play or a release server.
class StoreGame extends "res://main.gd":
	var source_reads := 0
	var opened: Array[String] = []
	var result := OK
	func _play_store_enabled() -> bool:
		return true
	func _android_updates_enabled() -> bool:
		return true
	func _release_source() -> Variant:
		source_reads += 1
		return {}
	func _open_release_page(url: String) -> Error:
		opened.append(url)
		return result

var failures := 0
var checks := 0

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",detail)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(1)
		return
	var game := StoreGame.new()
	game.testing = true
	root.add_child(game)
	await process_frame
	await process_frame
	check(game.pages.play_updates and not game.pages.mac_updates,"Play channel")
	check(game._update_checker == null and game._update_download == null and game._update_installer == null,"no direct updater on Play")
	check(game.source_reads == 0 and game.opened.is_empty(),"offline launch")
	game._action("options")
	game._select("play_store")
	game._settings_tab("Update")
	await process_frame
	check(game.opened.is_empty(),"no implicit store launch")
	check(game.folio.rows.size()==1 and game.folio.rows[0].get_meta("id")=="play_store","single store action")
	for action: String in ["check_update","download_update","install_update","source_settings","discard_old_update:test.apk","mac_update"]:
		game._select(action)
	check(game.source_reads == 0 and game.opened.is_empty(),"direct actions blocked")
	game.result = FAILED
	game.folio.rows[0].pressed.emit()
	check(game.pages.update_status.contains("Could not open Google Play"),"store failure visible")
	game.result = OK
	game.folio.rows[0].pressed.emit()
	var listing := "https://play.google.com/store/apps/details?id=io.github.stabrea.edilas"
	check(game.opened == [listing,listing] and not game.pages.update_status.contains("Could not"),"retry official listing")
	game._back()
	game.session.begin(1,73412,1)
	game._activate()
	game._open("root:pause")
	game._select("page:settings")
	game._settings_tab("Update")
	check(game.folio.rows.size()==1 and game.opened.size()==2,"same explicit action in pause")
	game.folio.rows[0].pressed.emit()
	check(game.opened == [listing,listing,listing] and game.source_reads==0 and not game._update_handoff,"no APK handoff")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Play update checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
