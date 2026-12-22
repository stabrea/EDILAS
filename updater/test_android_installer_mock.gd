extends SceneTree
const Installer = preload("res://updater/android_installer.gd")
class Version:
	extends RefCounted
	var SDK_INT := 36
class Signer:
	extends RefCounted
	var identity := "fixture"
	func signersMatchExactly(other: Signer) -> bool:
		return identity == other.identity
class Package:
	extends RefCounted
	var signingInfo := Signer.new()
	var packageName := "io.github.stabrea.edilas"
	var versionCode := 8
	func getLongVersionCode() -> int:
		return versionCode
class Manager:
	extends RefCounted
	var allowed := true
	var candidate := Package.new()
	var installed := Package.new()
	func _init() -> void:
		installed.versionCode = 7
	func canRequestPackageInstalls() -> bool:
		return allowed
	func getPackageArchiveInfo(_path: String, _flags: int) -> Variant:
		return candidate
	func getPackageInfo(_name: String, _flags: int) -> Variant:
		return installed
class Activity:
	extends RefCounted
	var manager := Manager.new()
	var launches := 0
	func getPackageManager() -> Variant:
		return manager
	func getPackageName() -> String:
		return "io.github.stabrea.edilas"
	func startActivity(_intent: Variant) -> void:
		launches += 1
class FileClass:
	extends RefCounted
	func File(path: String) -> Variant:
		return path
class Provider:
	extends RefCounted
	func getUriForFile(_a: Variant, _authority: String, _file: Variant) -> Variant:
		return "content://test/file"
class IntentObject:
	extends RefCounted
	var uri := ""
	var mime := ""
	var flags := 0
	func setData(value: String) -> void:
		uri = value
	func setDataAndType(value: String, content_type: String) -> void:
		uri = value
		mime = content_type
	func addFlags(value: int) -> void:
		flags = value
	func resolveActivity(_manager: Variant) -> Variant:
		return "installer"
class IntentClass:
	extends RefCounted
	var ACTION_VIEW := "android.intent.action.VIEW"
	var FLAG_GRANT_READ_URI_PERMISSION := 1
	var last: IntentObject
	var action := ""
	func Intent(_action: String) -> Variant:
		action = _action
		last = IntentObject.new()
		return last
class UriClass:
	extends RefCounted
	func parse(value: String) -> String:
		return value
class Java:
	extends RefCounted
	var intent := IntentClass.new()
	func get_exception() -> Variant:
		return null
	func wrap(name: String) -> Variant:
		match name:
			"android.os.Build$VERSION": return Version.new()
			"java.io.File": return FileClass.new()
			"androidx.core.content.FileProvider": return Provider.new()
			"android.content.Intent": return intent
			"android.net.Uri": return UriClass.new()
		return null
var failures := 0
var checks := 0
var events: Array[String] = []
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("MOCK INSTALLER FAIL ",message)
func record(state: String, _message: String) -> void:
	events.append(state)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var installer := Installer.new()
	installer.outcome.connect(record)
	var java := Java.new()
	var activity := Activity.new()
	activity.manager.allowed = false
	installer._install_on_ui(activity,java,"/app/update.apk",8)
	check(events.is_empty(),"outcome must be deferred")
	await process_frame
	check(events == ["permission_required"] and activity.launches == 0,"denied permission")
	events.clear()
	activity.manager.allowed = true
	activity.manager.candidate.packageName = "other.package"
	installer._install_on_ui(activity,java,"/app/update.apk",8)
	await process_frame
	check(events == ["error"] and activity.launches == 0,"different package")
	events.clear()
	activity.manager.candidate.packageName = activity.getPackageName()
	activity.manager.candidate.versionCode = 7
	installer._install_on_ui(activity,java,"/app/update.apk",8)
	await process_frame
	check(events == ["error"] and activity.launches == 0,"same version")
	events.clear()
	activity.manager.candidate.versionCode = 6
	installer._install_on_ui(activity,java,"/app/update.apk",8)
	await process_frame
	check(events == ["error"] and activity.launches == 0,"older version")
	events.clear()
	activity.manager.candidate.versionCode = 8
	installer._install_on_ui(activity,java,"/app/update.apk",9)
	await process_frame
	check(events == ["error"] and activity.launches == 0,"release tag differs from APK")
	events.clear()
	activity.manager.candidate.signingInfo.identity = "different"
	installer._install_on_ui(activity,java,"/app/update.apk",8)
	await process_frame
	check(events == ["error"] and activity.launches == 0,"different signer")
	events.clear()
	activity.manager.candidate.signingInfo.identity = "fixture"
	installer._install_on_ui(activity,java,"/app/update.apk",8)
	await process_frame
	check(events == ["installer_opened"] and activity.launches == 1,"installer opened, not installed")
	check(java.intent.last.uri == "content://test/file" and java.intent.last.mime == "application/vnd.android.package-archive" and java.intent.last.flags == 1,"content grant")
	activity.manager.allowed = false
	installer._settings_on_ui(activity,java)
	check(activity.launches == 2 and java.intent.action == "android.settings.MANAGE_UNKNOWN_APP_SOURCES","separate settings action")
	check(java.intent.last.uri == "package:"+activity.getPackageName() and not activity.manager.allowed,"only opens this app's permission screen")
	print("Installer mock checks ",checks," failures ",failures)
	quit(0 if failures == 0 else 1)
