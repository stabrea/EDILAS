extends SceneTree

class LaunchGame extends "res://main.gd":
	var source: Dictionary = {}
	func _android_updates_enabled() -> bool:
		return true
	func _release_source() -> Variant:
		return source
	func _installed_update_code() -> int:
		return 10

class Probe extends "res://updater/checker.gd":
	var requests := 0
	func _request(_url: String) -> Error:
		requests += 1
		return OK

var failures := 0

func expect(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("EDILAS_QA_"):
		quit(1)
		return
	for configured: bool in [false,true]:
		var game := LaunchGame.new()
		game.testing = true
		if configured:
			game.source = {"owner":"fixture","repo":"game"}
		var probe := Probe.new()
		game._update_checker.free()
		game._update_checker = probe
		root.add_child(game)
		await process_frame
		await process_frame
		expect(game.stack.is_empty() and game.hud.visible,"title remains interactive")
		expect(probe.requests == int(configured),"one launch request only when configured")
		if configured:
			game._action("options")
			game._open("root:updates")
			expect(probe.requests == 1,"Settings shares pending launch request")
			probe._finished(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray())
			expect(not game.pages.update_available and game.pages.update_status.contains("failed"),"offline state can retry")
			game._resume()
			game._check_update()
			var body := {"draft":false,"prerelease":false,"tag_name":"android-v11","assets":[{"name":"EDILAS.apk","size":5,"digest":"sha256:"+"a".repeat(64),"browser_download_url":"https://github.com/fixture/game/releases/download/android-v11/EDILAS.apk"}]}
			var focus := root.gui_get_focus_owner()
			probe._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(body).to_utf8_buffer())
			expect(game.hud._title_settings.text.contains("Update available") and focus == root.gui_get_focus_owner(),"notice preserves title focus")
			expect(not game._update_download.busy() and not game._update_handoff,"notice does not download or install")
			game._open("root:updates")
			expect(probe.requests == 2 and game.pages.update_available,"Settings retains available release")
			game._resume()
			game.session.begin(1,73412,1)
			game._activate()
			expect(game.save(false),"saved synthetic journey")
			var path: String = game.archive._path(1,0)
			var before := FileAccess.get_sha256(path)
			game._check_update()
			probe._finished(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
			expect(not before.is_empty() and before == FileAccess.get_sha256(path) and not FileAccess.file_exists(game.archive._path(1,1)), "timeout leaves checkpoint unchanged")
			expect(game.stack.is_empty() and game.s != null and not game.paused(),"late failure leaves gameplay running")
		game.music.shutdown()
		game.queue_free()
		await process_frame
	await create_timer(0.25,true,false,true).timeout
	print("Launch update failures ",failures)
	quit(1 if failures else 0)
