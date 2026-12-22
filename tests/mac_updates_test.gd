extends SceneTree
const Release = preload("res://updater/release.gd")
const Download = preload("res://updater/download.gd")
const ROOT := "https://github.com/stabrea/EDILAS/releases/"

class Probe extends "res://updater/checker.gd":
	var urls: Array[String] = []
	func _request(url: String) -> Error:
		urls.append(url)
		return OK

class Game extends "res://main.gd":
	var links: Array[String] = []
	var open_result := OK
	func _mac_updates_enabled() -> bool:
		return true
	func _android_updates_enabled() -> bool:
		return false
	func _mac_version() -> String:
		return "0.1.9"
	func _open_release_page(url: String) -> Error:
		links.append(url)
		return open_result

var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func metadata(tag: String) -> Dictionary:
	var base := ROOT + "download/" + tag + "/"
	return {"draft":false, "prerelease":false, "tag_name":tag, "html_url":ROOT+"tag/"+tag,
		"assets":[{"name":"EDILAS-macOS.zip", "state":"uploaded", "size":3000,
			"browser_download_url":base+"EDILAS-macOS.zip"},
			{"name":"EDILAS.apk", "label":"android-v14", "size":10000, "digest":"sha256:"+"a".repeat(64),
			"browser_download_url":base+"EDILAS.apk"}]}

func encoded(data: Dictionary) -> PackedByteArray:
	return JSON.stringify(data).to_utf8_buffer()

func validate() -> void:
	var release := metadata("v0.1.10")
	for label: String in ["0.1.9","0.0.90"]:
		check(Release.inspect_mac(label,encoded(release)).state=="available","newer tagged version")
	for label: String in ["0.1.10","0.1.11","0.3.0","2.0.0"]:
		check(Release.inspect_mac(label,encoded(release)).state=="current","same or older release")
	for bad: String in ["0.2.0","v1.2","v1.2.0-rc","v01.2.3","v1.2.-1","v1.2.3/..","v1.2.3?x","v1.2.3\n"]:
		check(Release.inspect_mac("0.1.9",encoded(metadata(bad))).state=="error","reject malformed tag")
	for flag: String in ["draft","prerelease"]:
		var data := release.duplicate(true)
		data[flag]=true
		check(Release.inspect_mac("0.1.9",encoded(data)).state=="error","exclude unstable release")
	for field: String in ["html_url","browser_download_url","state","size","missing","duplicate"]:
		var data := release.duplicate(true)
		match field:
			"html_url": data.html_url="https://example.invalid/releases/tag/v0.1.10"
			"browser_download_url": data.assets[0][field]="https://example.invalid/EDILAS-macOS.zip"
			"state": data.assets[0][field]="open"
			"size": data.assets[0][field]=-10
			"missing": data.assets.remove_at(0)
			"duplicate": data.assets.append(data.assets[0])
		check(Release.inspect_mac("0.1.9",encoded(data)).state=="error","reject "+field)
	var android := Release.inspect_release("stabrea","EDILAS",13,encoded(release))
	check(android.state=="available" and android.version==14,"combined release Android code")
	check(Download.valid_request("stabrea","EDILAS",14,android.asset_url,android.asset_size,android.sha256,android.tag),"tagged APK URL accepted")
	check(not Download.valid_request("stabrea","EDILAS",14,android.asset_url,android.asset_size,android.sha256,"v0.1.11"),"wrong tag APK rejected")
	release.assets[1].label="android-v014"
	check(Release.inspect_release("stabrea","EDILAS",13,encoded(release)).state=="error","malformed APK code")

func choose(game: Game,id: String) -> bool:
	if id=="page:updates":
		var tab := game.folio.book.find_child("Update",true,false) as Button
		if tab:
			tab.pressed.emit()
			return game.stack.back()=="root:updates"
		return false
	for button: Button in game.folio.rows:
		if button.get_meta("id","")==id:
			button.pressed.emit()
			return true
	return false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(1)
		return
	validate()
	var game := Game.new()
	game.testing=true
	var probe := Probe.new()
	game._update_checker.free()
	game._update_checker=probe
	root.add_child(game)
	await process_frame
	check(probe.urls.is_empty(),"Mac startup is offline")
	check(probe.check_mac("other","EDILAS","0.1.9").state=="error" and probe.urls.is_empty(),"foreign repo rejected")
	game._action("options")
	check(not game.folio.rows.any(func(b: Button) -> bool: return b.get_meta("id","")=="page:updates"),"no extra update row")
	check(choose(game,"page:updates"),"title Settings")
	var version := game.folio.book.find_child("InstalledVersion",true,false) as Label
	check(version != null and version.text.contains(ProjectSettings.get_setting("application/config/version")),"installed version")
	check(game.folio.rows.size()==1 and game.folio.rows[0].get_meta("id","")=="check_update","single check action")
	check(probe.urls.is_empty(),"no request until Check")
	check(choose(game,"check_update"),"manual check")
	check(game.folio.rows[0].disabled,"no duplicate check while busy")
	check(probe.urls==["https://api.github.com/repos/stabrea/EDILAS/releases/latest"],"official release endpoint")
	probe._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),encoded(metadata("v0.1.10")))
	check(game.folio.rows[0].get_meta("id","")=="mac_update","new release is first action")
	check(game.links.is_empty() and game.pages.update_available,"no automatic browser handoff")
	game.open_result=FAILED
	check(choose(game,"mac_update") and game.pages.update_status.contains("Could not open"),"browser failure")
	game.open_result=OK
	check(choose(game,"mac_update") and game.links.back()==ROOT+"tag/v0.1.10","official version-specific page")
	check(game.pages.update_status.contains("replace EDILAS.app"),"manual replacement explained")
	game._resume()
	game.session.begin(1,73621,1)
	game._activate()
	game._open("root:pause")
	check(choose(game,"page:settings") and choose(game,"page:updates"),"in-game Settings")
	check(choose(game,"check_update") and not game.pages.update_available,"clear previous suggestion")
	probe._finished(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	check(not choose(game,"mac_update") and game.pages.update_status.contains("failed"),"offline failure clears stale link")
	var status := game.folio.book.find_child("UpdateStatus",true,false) as Label
	check(status != null and status.text==game.pages.update_status,"real failed status shown")
	check(choose(game,"check_update"),"retry after timeout")
	probe._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),encoded(metadata("v0.1.9")))
	check(not choose(game,"mac_update") and game.pages.update_status.contains("No newer"),"current build")
	check(not game._update_download.busy() and not game._update_handoff,"no Android handoff")
	await game.music.shutdown()
	game.queue_free()
	await create_timer(.3).timeout
	print("Mac update checks ",checks," failures ",failures)
	quit(1 if failures else 0)
