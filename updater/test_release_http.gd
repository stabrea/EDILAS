extends SceneTree

class FixtureChecker extends "res://updater/checker.gd":
	func _request(_url: String) -> Error:
		return super._request(OS.get_environment("EDILAS_FIXTURE_URL") + "/release")

class FixtureDownload extends "res://updater/download.gd":
	var hops := 0
	func _request(url: String) -> Error:
		hops += 1
		var suffix := "/apk" if url == "https://release-assets.githubusercontent.com/fixture" else "/redirect"
		return super._request(OS.get_environment("EDILAS_FIXTURE_URL") + suffix)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("EDILAS_QA_checks-") or not OS.get_environment("EDILAS_FIXTURE_URL").begins_with("http://127.0.0.1:"):
		quit(1)
		return
	var checker := FixtureChecker.new()
	var download := FixtureDownload.new()
	root.add_child(checker)
	root.add_child(download)
	var expected := OS.get_environment("EDILAS_FIXTURE_VERSION").to_int()
	if checker.check("fixture","game",expected - 1).state != "checking":
		quit(1)
		return
	var release: Dictionary = await checker.completed
	if release.state != "available" or release.version != expected:
		printerr("FAIL local release ",release)
		quit(1)
		return
	if download.begin("fixture","game",release.version,release.asset_url,release.asset_size,release.sha256,release.tag).state != "downloading":
		quit(1)
		return
	var result: Dictionary = await download.finished
	if result.state != "ready" or download.hops != 2:
		printerr("FAIL local download ",result," hops ",download.hops)
		quit(1)
		return
	print("Verified redirected APK bytes ",release.asset_size," sha256 ",FileAccess.get_sha256(result.path))
	quit(0 if download.discard_retained(result.path,false) else 1)
