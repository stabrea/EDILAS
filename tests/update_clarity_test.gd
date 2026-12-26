extends SceneTree
## The real update panel and callback, with no internet, installer or personal data.
class Android extends "res://main.gd":
	func _android_updates_enabled() -> bool: return true
	func _installed_update_code() -> int: return 5
	func _release_source() -> Variant: return {"owner":"fixture", "repo":"game"}

class Feed extends "res://updater/checker.gd":
	func _request(_url: String) -> Error: return OK

var game := Android.new()
var feed := Feed.new()
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", label)

func reply(tag: String, code: int, state: String = "uploaded", response: int = 200) -> void:
	game._check_update()
	check(feed.checking() and not game.pages.update_available, "new check clears old offer")
	var url := "https://github.com/fixture/game/releases/download/" + tag + "/EDILAS.apk"
	var asset := {"name":"EDILAS.apk","size":24500000,"label":"android-v%d"%code,
		"digest":"sha256:"+"a".repeat(64),"state":state,"browser_download_url":url}
	var body := {"draft":false,"prerelease":false,"tag_name":tag,"assets":[asset]}
	feed._finished(HTTPRequest.RESULT_SUCCESS,response,PackedStringArray(),JSON.stringify(body).to_utf8_buffer())
	var status := game.folio.find_child("UpdateStatus",true,false) as Label
	check(status != null and status.text == game.pages.update_status,"status visible")
	check(game.pages.update_available==game.pages._updates_page(null).rows.any(
		func(row: Dictionary)->bool: return row.id=="download_update"),"download matches status")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(1)
		return
	game.testing = true
	game._update_checker.free()
	game._update_checker = feed
	root.add_child(game)
	await process_frame
	await process_frame
	game._action("options")
	game._open("root:updates")
	reply("v1.2.1",5)
	check(not game.pages.update_available and game.pages.update_status.contains("v1.2.1") and game.pages.update_status.contains("current"),"same build names release")
	reply("v1.2.0",4)
	check(not game.pages.update_available and game.pages.update_status.contains("v1.2.0") and game.pages.update_status.contains("newer"),"older feed never suggests downgrade")
	reply("v1.2.2",6)
	check(game.pages.update_available and game.pages.update_status.contains("v1.2.2") and game.pages.update_status.contains("24.5 MB"),"show version and payload")
	reply("v1.2.2",6,"starter")
	check(not game.pages.update_available and game._update_candidate.is_empty(),"incomplete upload clears stale action")
	reply("v1.2.2",6,"uploaded",429)
	check(not game.pages.update_available and game.pages.update_status.contains("later"),"throttling offers retry")
	reply("android-v6",6)
	check(game.pages.update_available and game.pages.update_status.contains("build 6"),"legacy label")
	game.queue_free()
	await process_frame
	print("Update clarity ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
