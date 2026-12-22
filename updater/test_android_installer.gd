extends SceneTree
const Installer = preload("res://updater/android_installer.gd")
var failures := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("INSTALLER FAIL ",label)
func _initialize() -> void:
	check(Installer.allowed_path("user://updates/stage-0123456789abcdef0123456789abcdef.apk"),"random stage path")
	for path: String in ["user://updates/../edilas-update.apk", "user://updates/other.apk", "file:///tmp/a.apk", "user://updates/edilas-update.apk/../x", "", "user://updates//edilas-update.apk", "user://updates/stage-0123456789ABCDEF0123456789abcdef.apk", "user://updates/stage-0123456789abcdef0123456789abcde.apk", "user://updates/stage-0123456789abcdef0123456789abcdef.apk/evil"]:
		check(not Installer.allowed_path(path),"reject path " + path)
	check(Installer.valid_size(1),"minimum")
	check(Installer.valid_size(Installer.MAX_APK),"maximum")
	check(not Installer.valid_size(0) and not Installer.valid_size(Installer.MAX_APK + 1),"size bounds")
	var installer := Installer.new()
	var result: Dictionary = installer.open_installer("user://updates/stage-0123456789abcdef0123456789abcdef.apk",8)
	check(result.state == "unavailable" and not result.message.is_empty(),"non-Android or unverified fails closed")
	print("Installer tests ", checks, " failures ", failures)
	quit(0 if failures == 0 else 1)
