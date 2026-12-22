extends SceneTree
const Game = preload("res://main.gd")
const Controls = preload("res://ui/controls.gd")
var app := Game.new()
var errors := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ",label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	root.size = Vector2i(1280,720)
	app.testing = true
	root.add_child(app)
	await process_frame
	await process_frame
	var path: String = app.controls.path
	check(path.begins_with("user://test_") and not FileAccess.file_exists(path),"isolated config")
	app._open("root:settings")
	await process_frame
	await process_frame
	var audio := app.folio.book.find_child("Audio",true,false) as Button
	check(audio != null, "Audio tab available")
	if audio:
		audio.pressed.emit()
		await process_frame
		await process_frame
	var sliders := app.folio.find_children("*","HSlider",true,false)
	check(sliders.size() == 4,"four accessible audio sliders")
	if sliders.size() == 4:
		var slider: HSlider = sliders[0]
		check(slider.min_value == 0 and slider.max_value == 100,"slider bounds")
		var row: Button
		for item: Button in app.folio.rows:
			if item.has_meta("slider") and item.get_meta("slider")==slider:
				row = item
		check(row != null and row.accessibility_description.contains("left and right"),"accessible volume instructions")
		if row:
			row.grab_focus()
			var right := InputEventAction.new()
			right.action = "ui_right"
			right.pressed = true
			var prior := slider.value
			check(app.folio.shortcut(right) and slider.value > prior,"keyboard or gamepad adjusts focused slider")
			check(row.accessibility_description.contains(str(roundi(slider.value))),"accessible value updates")
		if row:
			app.folio.scroll.ensure_control_visible(row)
			await process_frame
			await process_frame
			var point := slider.get_global_rect().position + Vector2(slider.size.x * 0.22,slider.size.y * 0.5)
			var motion := InputEventMouseMotion.new()
			motion.position = point
			motion.global_position = point
			root.push_input(motion,true)
			await process_frame
			var before_click := slider.value
			for pressed: bool in [true,false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				click.position = point
				click.global_position = point
				root.push_input(click,true)
				await process_frame
			check(slider.value != before_click,"pointer adjusts slider")
		slider.value = 0
		await process_frame
		check(app.controls.master == 0 and app.music.levels.x == 0,"slider applies mute")
		slider.value = 100
		await process_frame
		check(app.controls.master == 1 and app.music.levels.x == 1,"slider applies maximum")
		var loaded := Controls.new()
		loaded.path = path
		loaded.load_config()
		check(loaded.master == 1,"slider persists")
	var old_path := path + ".legacy"
	var legacy := ConfigFile.new()
	legacy.set_value("audio","master",0.3)
	check(legacy.save(old_path) == OK,"write isolated old settings")
	var old := Controls.new()
	old.path = old_path
	old.load_config()
	check(not old.high_contrast and is_equal_approx(old.master,0.3),"old settings preserve volume and default contrast")
	DirAccess.remove_absolute(old_path)
	check(app.controls.get("high_contrast") == false,"contrast default")
	app._root("contrast")
	check(app.controls.get("high_contrast") == true,"contrast setting applies")
	var fresh := Controls.new()
	fresh.path = path
	fresh.load_config()
	check(fresh.get("high_contrast") == true,"contrast persists")
	await app.music.shutdown()
	app.free()
	await create_timer(.25).timeout
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("Audio sliders checks ",checks," failures ",errors)
	quit(1 if errors else 0)
