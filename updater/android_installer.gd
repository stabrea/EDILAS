extends RefCounted
## Android installer handoff. Permission and installation stay with Android.
## Never infer installation success from an Activity launch.
signal outcome(state: String, message: String)
const APK_PREFIX := "user://updates/stage-"
const MAX_APK := 256 * 1024 * 1024
const GET_SIGNING_CERTIFICATES := 0x08000000

static func allowed_path(path: String) -> bool:
	if not path.begins_with(APK_PREFIX) or not path.ends_with(".apk"):
		return false
	var id := path.substr(APK_PREFIX.length(),path.length() - APK_PREFIX.length() - 4)
	if id.length() != 32:
		return false
	for i: int in id.length():
		if not id.substr(i,1) in "0123456789abcdef":
			return false
	return true

static func valid_size(length: int) -> bool:
	return length > 0 and length <= MAX_APK

func open_installer(path: String, expected_code: int) -> Dictionary:
	if OS.get_name() != "Android":
		return {"state":"unavailable", "message":"Android installer handoff is only available on Android."}
	if expected_code <= 0 or not allowed_path(path):
		return {"state":"error", "message":"Invalid update file path."}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"state":"error", "message":"Downloaded update could not be opened."}
	var length := file.get_length()
	file.close()
	if not valid_size(length):
		return {"state":"error", "message":"Downloaded update has an invalid size."}
	if not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return {"state":"error", "message":"Android installer bridge is unavailable."}
	var runtime: Object = Engine.get_singleton("AndroidRuntime")
	var java: Object = Engine.get_singleton("JavaClassWrapper")
	var activity: Variant = runtime.getActivity()
	if activity == null or java == null:
		return {"state":"error", "message":"Android activity is unavailable."}
	var runnable: Variant = runtime.createRunnableFromGodotCallable(_install_on_ui.bind(activity,java,ProjectSettings.globalize_path(path),expected_code))
	if runnable == null:
		return {"state":"error", "message":"Could not prepare installer request."}
	activity.runOnUiThread(runnable)
	if java.get_exception() != null:
		return {"state":"error", "message":"Android could not schedule the installer request."}
	return {"state":"pending", "message":"Checking Android installation requirements."}

func _emit_outcome(state: String, message: String) -> void:
	outcome.emit(state,message)

# Only called from a separate, explicit tap after a denied install request.
# Opening this system page never grants permission or starts an installation.
func show_source_settings() -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return false
	var runtime: Object = Engine.get_singleton("AndroidRuntime")
	var java: Object = Engine.get_singleton("JavaClassWrapper")
	var activity: Variant = runtime.getActivity()
	if activity == null or java == null:
		return false
	var task: Variant = runtime.createRunnableFromGodotCallable(_settings_on_ui.bind(activity,java))
	if task == null:
		return false
	activity.runOnUiThread(task)
	return java.get_exception() == null

func _settings_on_ui(activity: Variant, java: Object) -> void:
	var fallback := "Open Install unknown apps in Android settings and choose EDILAS."
	var intents: Variant = java.wrap("android.content.Intent")
	var uris: Variant = java.wrap("android.net.Uri")
	if java.get_exception() != null or intents == null or uris == null:
		call_deferred("_emit_outcome","permission_required",fallback)
		return
	var intent: Variant = intents.Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES")
	var uri: Variant = uris.parse("package:"+str(activity.getPackageName()))
	if java.get_exception() != null or intent == null or uri == null:
		call_deferred("_emit_outcome","permission_required",fallback)
		return
	intent.setData(uri)
	if java.get_exception() != null:
		call_deferred("_emit_outcome","permission_required",fallback)
		return
	activity.startActivity(intent)
	if java.get_exception() != null:
		call_deferred("_emit_outcome","permission_required",fallback)

func _install_on_ui(activity: Variant, java: Object, absolute_path: String, expected_code: int) -> void:
	var version: Variant = java.wrap("android.os.Build$VERSION")
	var manager: Variant = activity.getPackageManager()
	if version == null or manager == null or java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android package manager is unavailable.")
		return
	var api := int(version.SDK_INT)
	if api >= 26:
		var permitted := bool(manager.canRequestPackageInstalls())
		if java.get_exception() != null:
			call_deferred("_emit_outcome","error","Android could not check installation permission.")
			return
		if not permitted:
			call_deferred("_emit_outcome","permission_required","Android must allow installs from this app before it can open an update.")
			return
	var package_name := str(activity.getPackageName())
	if java.get_exception() != null or package_name.is_empty():
		call_deferred("_emit_outcome","error","Android could not identify this app.")
		return
	var flags := GET_SIGNING_CERTIFICATES if api >= 36 else 0
	var archive: Variant = manager.getPackageArchiveInfo(absolute_path,flags)
	if java.get_exception() != null or archive == null:
		call_deferred("_emit_outcome","error","Android could not inspect the update package.")
		return
	var installed: Variant = manager.getPackageInfo(package_name,flags)
	if java.get_exception() != null or archive == null or installed == null:
		call_deferred("_emit_outcome","error","Android could not inspect the update package.")
		return
	var newer := false
	if api >= 28:
		var archive_code := int(archive.getLongVersionCode())
		if java.get_exception() != null:
			call_deferred("_emit_outcome","error","Android could not inspect the update version.")
			return
		var installed_code := int(installed.getLongVersionCode())
		if java.get_exception() != null:
			call_deferred("_emit_outcome","error","Android could not inspect the installed version.")
			return
		newer = archive_code == expected_code and archive_code > installed_code
	else:
		newer = int(archive.versionCode) == expected_code and expected_code > int(installed.versionCode)
	if java.get_exception() != null or str(archive.packageName) != package_name or not newer:
		call_deferred("_emit_outcome","error","The APK must match the selected release and upgrade this app.")
		return
	if api >= 36 and (archive.signingInfo == null or installed.signingInfo == null or not archive.signingInfo.signersMatchExactly(installed.signingInfo) or java.get_exception() != null):
		call_deferred("_emit_outcome","error","Android could not confirm the current app's signing certificate on this update.")
		return
	var file_class: Variant = java.wrap("java.io.File")
	var provider: Variant = java.wrap("androidx.core.content.FileProvider")
	var intent_class: Variant = java.wrap("android.content.Intent")
	if file_class == null or provider == null or intent_class == null or java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android installer components are unavailable.")
		return
	var apk_file: Variant = file_class.File(absolute_path)
	if apk_file == null or java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android could not open the update file.")
		return
	var uri: Variant = provider.getUriForFile(activity,package_name + ".fileprovider",apk_file)
	if uri == null or java.get_exception() != null:
		call_deferred("_emit_outcome","error","Could not share the update with Android's installer.")
		return
	var intent: Variant = intent_class.Intent(intent_class.ACTION_VIEW)
	if intent == null or java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android could not create an installer request.")
		return
	intent.setDataAndType(uri,"application/vnd.android.package-archive")
	if java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android could not prepare the update URI.")
		return
	intent.addFlags(intent_class.FLAG_GRANT_READ_URI_PERMISSION)
	if java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android could not grant update-file access.")
		return
	activity.startActivity(intent)
	if java.get_exception() != null:
		call_deferred("_emit_outcome","error","Android could not open the package installer.")
		return
	call_deferred("_emit_outcome","installer_opened","Android's installer was opened. Confirm the update there.")
