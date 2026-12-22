extends SceneTree
## Real UI controls from a fixture one step outside the lift, with a physically
## separate temporary archive. test_walk handles complete no-fixture traversal.
const Main = preload("res://main.gd")
const State = preload("res://core/state.gd")
var game := Main.new()
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _key(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		Input.parse_input_event(event)
		await process_frame
	for _i: int in 5:
		await process_frame

func _check(result: bool, label: String) -> void:
	if not result:
		printerr("FAIL ",label," ",game.stack)
		failures += 1

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--proof" in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png("res://depths/checks/%s.png"%name) == OK,"wrote "+name)

func _run() -> void:
	game.testing = true
	root.add_child(game)
	var path := game.archive._directory
	if not path.begins_with("user://test_") or DirAccess.dir_exists_absolute(path):
		game.free()
		quit(1)
		return
	game.session.begin(2,1927,1)
	var s: State = game.session.s
	s.chapter = 2
	s.unlocked = 1
	s.story.arrivals[0] = true
	s.story.clears[0] = true
	s.flags.ritual = true
	s.pos = Vector2(game.session.world.lookup("dungeon0").p)+Vector2.DOWN
	game._activate()
	await process_frame
	await process_frame
	await _key(KEY_E)
	_check(game.stack == ["mines:lift"],"entry")
	await _shot("lift")
	await _key(KEY_2)
	_check(game.stack.back()=="mines:kit:6","choose depth")
	await _shot("kit")
	await _key(KEY_1)
	_check(s.mode=="dungeon" and s.place=="strata" and s.floor_no==6,"enter")
	_check(game.session.mines.bonus(s,"resistance")==0.2,"borrowed lamp")
	await _shot("briar")
	await _key(KEY_F5)
	var saved: State = game.archive.read_slot(2)
	_check(saved != null and saved.place=="strata" and saved.flags.depths.kit=="lantern","quick save")
	if game.session.world.lookup("ledger").has("p"):
		s.pos = Vector2(game.session.world.lookup("ledger").p)+Vector2.DOWN
		await process_frame
		await _key(KEY_E)
		_check(game.stack == ["mines:ledger:6"],"inspect records")
		await _shot("ledger")
		await _key(KEY_ESCAPE)
		_check(not game.paused(),"resume")
	await game.music.shutdown()
	game.free()
	# Allow the audio server to release stopped playback after bus removal.
	var until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < until:
		await process_frame
	for n: int in 2:
		var file := path.path_join("2.%d.edilas" % n)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(path):
		DirAccess.remove_absolute(path)
	print("Mines controls failures=",failures)
	quit(1 if failures else 0)
