extends SceneTree

## Integration check using keyboard events on the real application. Explicitly
## uses Main's QA archive and settings path. No operating-system input or audio.
const Game := preload("res://main.gd")
const Controls := preload("res://ui/controls.gd")
var app := Game.new()
var failures := 0
var steps := 0
var config := ""
var directory := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> bool:
	steps += 1
	if not condition:
		printerr("FAIL ", label)
		failures += 1
	return condition

func _key(code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame
	await process_frame

func _choose(id: String) -> void:
	for index in mini(9,app.folio.rows.size()):
		if app.folio.rows[index].get_meta("id") == id:
			await _key(KEY_1 + index)
			return
	_check(false, "no visible numeric shortcut for " + id)

func _adjust(bus: String, direction: Key) -> void:
	for row: Button in app.folio.rows:
		if str(row.get_meta("id")) == "sound:" + bus:
			row.grab_focus()
			app.folio.scroll.ensure_control_visible(row)
			await process_frame
			await _key(direction)
			return
	_check(false,"no slider for " + bus)

func _run() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		printerr("Choose --headless --audio-driver Dummy")
		app.free()
		quit(2)
		return
	app.testing = true
	root.add_child(app)
	await process_frame
	await process_frame
	config = app.controls.path
	directory = app.archive._directory
	if not config.begins_with("user://test_") or not directory.begins_with("user://test_") or FileAccess.file_exists(config) or DirAccess.dir_exists_absolute(directory):
		printerr("No isolated QA target")
		app.free()
		quit(2)
		return
	_check(not app.music.active,"gesture gating")
	# Traverse the real title focus order, which can include optional entries.
	for attempt: int in app.hud._menu.get_child_count():
		var focused := root.gui_get_focus_owner() as Button
		if focused != null and focused.text.strip_edges() == "Settings":
			break
		await _key(KEY_DOWN)
	var focused := root.gui_get_focus_owner() as Button
	_check(focused != null and focused.text.strip_edges() == "Settings", "keyboard reaches Settings on title")
	await _key(KEY_ENTER)
	if _check(app.stack == ["root:settings"] and app.music.active, "keyboard opens Settings and enables audio"):
		await _key(KEY_UP)
		await _key(KEY_RIGHT)
		await _key(KEY_ENTER)
		_check(app.folio._settings_group=="Audio","keyboard selects the Audio tab")
		for bus: String in ["music","effects","ambient"]:
			var before: float = app.controls.get(bus)
			await _adjust(bus,KEY_LEFT)
			_check(not is_equal_approx(app.controls.get(bus),before),bus+" setting advances")
		for i in 21:
			if app.controls.master == 0:
				break
			await _adjust("master",KEY_LEFT)
		_check(app.music.levels.x == 0 and AudioServer.is_bus_mute(app.music._index("game")), "mute from Settings")
		var saved := Controls.new()
		saved.path = config
		saved.load_config()
		_check(FileAccess.file_exists(config) and saved.master == 0 and is_equal_approx(saved.music,app.controls.music) and is_equal_approx(saved.effects,app.controls.effects) and is_equal_approx(saved.ambient,app.controls.ambient),"fresh controls read all persisted levels")
		await _adjust("master",KEY_RIGHT)
		_check(is_equal_approx(app.music.levels.x,.05) and not AudioServer.is_bus_mute(app.music._index("game")),"resume at 5 percent")
		await _key(KEY_ESCAPE)
		await _key(KEY_ENTER)
		await _choose("slot:1")
		await _key(KEY_1)
		await _key(KEY_ENTER)
		if _check(app.s != null and app.music.score.theme == "town", "Haven score follows new game"):
			await _key(KEY_ESCAPE)
			await _key(KEY_ESCAPE)
			_check(app.stack == ["root:pause"],"pause opens")
			await create_timer(.23).timeout
			_check(app.music._duck <= -5.9,"pause ducks")
			await _choose("save")
			_check(app.music._cooldown.has("save"),"checked manual save plays feedback")
			await _choose("close")
			await create_timer(.86).timeout
			_check(app.music._duck == 0 and not app.paused(), "resume restores mix")
	await app.music.shutdown()
	app.music.activate()
	_check(not app.music.active and app.music._pending.is_empty(),"no reactivation during quit")
	app.free()
	# These paths were verified absent before the first key event.
	if FileAccess.file_exists(config):
		_check(DirAccess.remove_absolute(config)==OK, "QA config cleanup")
	for suffix: int in 2:
		var path := directory.path_join("1.%d.edilas" % suffix)
		if FileAccess.file_exists(path):
			_check(DirAccess.remove_absolute(path)==OK, "QA slot cleanup")
	if DirAccess.dir_exists_absolute(directory):
		_check(DirAccess.remove_absolute(directory)==OK, "QA folder cleanup")
	print("Audio application keyboard journey: %d checks, %d failures" % [steps,failures])
	quit(1 if failures else 0)
