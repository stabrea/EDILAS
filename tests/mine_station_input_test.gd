extends SceneTree
## Scene-tree input with staged coordinates and a private test archive.
const Game = preload("res://main.gd")
var game := Game.new()
var checks := 0
var failures := 0
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL mine input: ",message)
func frames(count: int = 4) -> void:
	for i: int in count:
		await process_frame
func key(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		Input.flush_buffered_events()
		await frames(1)
func finger(action: String) -> void:
	for down: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 73
		event.pressed = down
		event.position = game.touch.button_rect(action).get_center()
		root.push_input(event,true)
		Input.flush_buffered_events()
		await frames(1)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	await frames()
	game.session.begin(1,1927,0)
	game._activate()
	game.set_physics_process(false)
	game.session.move_to("dungeon","dungeon0",0,2)
	var s = game.s
	var puzzle = game.session.puzzle
	var anchor: Dictionary = game.session.world.lookup("mine_valve_0")
	check(not anchor.is_empty(),"valve exists")
	if not anchor.is_empty():
		s.pos = Vector2(anchor.p)
		game._last_cell = Vector2i.MAX
		game._target()
		game._render(0.0)
		check(game.target.get("id") == "mine_valve_0","nearest valve targeted")
		check(game.hud._prompt.text.contains("Left valve"),"valve named in visible prompt")
		var before: int = puzzle._read(s)
		await key(KEY_E)
		check(puzzle._read(s) != before,"keyboard E operates real valve")
		await frames()
		var prior: int = puzzle._read(s)
		await finger("interact")
		check(puzzle._read(s) != prior,"touch Use operates valve")
		# Locate any reachable point with multiple genuine candidates and cycle them.
		var shrine: Dictionary = game.session.world.lookup("shrine")
		check(shrine.get("name") == "Drainage valves","F2 shrine advertises the active valve rules")
		var found := false
		for other: Dictionary in game.session.world.anchors:
			if other.kind != "mine_station": continue
			for x: int in range(-4,5):
				for y: int in range(-4,5):
					var candidate := Vector2(other.p) + Vector2(x,y) * 0.5
					if bool(game.session.world.tile(Vector2i(candidate.round())).solid): continue
					s.pos = candidate
					game._last_cell = Vector2i.MAX
					game._target()
					if game.targets.size() >= 2:
						found = true
						break
				if found: break
			if found: break
		check(found,"reachable point with multiple candidates exists")
		if found:
			var original: String = game.target.id
			await finger("next")
			check(game.target.id != original,"touch Next cycles candidates")
		# Visit the shrine directly and verify the accessible fallback through Use.
		s.pos = Vector2(shrine.p)
		game._last_cell = Vector2i.MAX
		game._target()
		check(game.target.get("id") == "shrine","shrine targeted at its location")
		if game.target.get("id") == "shrine":
			await finger("interact")
			check(game.folio.visible and game.stack.has("puzzle:shrine"),"touch Use opens accessible shrine fallback")

	var folder: String = game.archive._directory
	await game.music.shutdown()
	game.queue_free()
	await frames()
	OS.delay_msec(220)
	# Never delete fixed paths, game.testing created an exclusive per-process namespace.
	if folder.get_file().begins_with("test_") and DirAccess.dir_exists_absolute(folder):
		for item: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(item))
		DirAccess.remove_absolute(folder)
	print("MINE STATION INPUT ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
