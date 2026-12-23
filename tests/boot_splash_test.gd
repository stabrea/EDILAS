extends SceneTree

func _initialize() -> void:
	var failures := 0
	if ProjectSettings.get_setting("application/boot_splash/show_image",true):
		printerr("Default splash is enabled")
		failures += 1
	if ProjectSettings.get_setting("application/boot_splash/minimum_display_time",-1) != 0:
		failures += 1
	var config := ConfigFile.new()
	if config.load("res://export_presets.cfg") != OK:
		quit(1)
		return
	var key := "preset.2.options"
	if config.get_value("preset.2","custom_features","") != "edilas_play" or config.get_value(key,"gradle_build/export_format",0)!=1:
		failures += 1
	if not config.get_value(key,"splash_screen/disable_godot_boot_splash",false):
		failures += 1
	if config.get_value(key,"splash_screen/icon","") != "res://icons/emblem.png":
		failures += 1
	if "android.permission.REQUEST_INSTALL_PACKAGES" in config.get_value(key,"permissions/custom_permissions",PackedStringArray()):
		failures += 1
	var test_key := "preset.3.options"
	if config.get_value("preset.3","custom_features","")!="edilas_preview" or config.get_value(test_key,"package/unique_name","")!="io.github.stabrea.edilas.preview":
		failures += 1
	if not config.get_value(test_key,"splash_screen/disable_godot_boot_splash",false) or config.get_value(test_key,"permissions/internet",true):
		failures += 1
	if config.get_value(test_key,"permissions/custom_permissions",[]).size()!=0:
		failures += 1
	print("Startup and store profile failures ",failures)
	quit(1 if failures else 0)
