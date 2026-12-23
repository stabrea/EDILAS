extends SceneTree
## Run after importing PNGs. Real InputEvents enter an isolated Main window.
const Game = preload("res://main.gd")
var game: Game
var group := ""
var done := false

func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	game = Game.new()
	game.testing = true
	root.add_child(game)
	group = game.controls.path.trim_suffix(".cfg")
	await _idle(4)
	await _press(KEY_ENTER)
	for expected: String in ["root:new","root:journey","story:intro"]:
		if game.stack.is_empty() or game.stack.back() != expected:
			_finish("Expected "+expected+" on screen")
			return
		await _press(KEY_ENTER if expected == "root:journey" else KEY_1)
	if game.paused():
		_finish("Intro failed to close")
		return
	_key(KEY_S,true)
	for i: int in 150:
		await physics_frame
		if game.s.pos.y > 4.45:
			break
	_key(KEY_S,false)
	await _idle(2)
	for i: int in game.targets.size():
		if game.target.id == "fish":
			break
		await _press(KEY_TAB)
	if game.target.get("id","") != "fish":
		_finish("No fishing target in range")
		return
	await _press(KEY_E)
	if game.stack.is_empty() or game.stack.back() != "eco:fish":
		_finish("Fish panel never opened")
		return
	var before := game.s.elapsed
	await _press(KEY_1)
	for i: int in 4:
		if game.stack.is_empty():
			break
		if game.s.elapsed != before:
			_finish("Game clock moved inside the fishing panel")
			return
		var choice := -1
		for j: int in game.folio.rows.size():
			var row: Button = game.folio.rows[j]
			if str(row.get_meta("id")).begins_with("line:") and not row.accessibility_description.contains("escapes"):
				choice = j
				break
		if choice < 0:
			_finish("No safe reel")
			return
		await _press(KEY_1+choice)
	if game.s.count("fish") != 1 or not game.stack.is_empty():
		_finish("Expected one fish and closed dialog")
		return
	await _press(KEY_F5)
	var restored := game.archive.read_slot(1)
	if not restored or restored.count("fish") != 1 or restored.flags.eco.log.trout.caught != 1:
		_finish("Catch not saved")
		return
	print("ECOLOGY INPUT seed=",game.s.seed_value," position=",game.s.pos," fish=",restored.count("fish")," record=",restored.slot)
	_finish("")

func _idle(ticks: int) -> void:
	for i: int in ticks:
		await process_frame

func _press(key: int) -> void:
	_key(key,true)
	await _idle(2)
	_key(key,false)
	await _idle(3)

func _key(key: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.pressed = pressed
	event.keycode = key
	event.physical_keycode = key
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _finish(why: String) -> void:
	done = true
	if why != "":
		printerr("ECOLOGY INPUT FAIL ",why," stack=",game.stack," at ",game.s.pos if game.s else "menu")
	else:
		print("ECOLOGY INPUT PASS")
	if group.begins_with("user://test_") and game.testing:
		for copy: int in 2:
			var file := group.path_join("1.%d.edilas" % copy)
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
		if DirAccess.dir_exists_absolute(group):
			DirAccess.remove_absolute(group)
	game.set_physics_process(false)
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	# Bus removal happens during free. Allow the real audio thread to drain
	# before this fixed-FPS process exits, even if simulated frames run quickly.
	var until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < until:
		await process_frame
	quit(0 if why == "" else 1)

func _process(_delta: float) -> bool:
	if Engine.get_process_frames() > 650 and not done:
		_finish("Timeout")
	return false
