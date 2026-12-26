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
	var box:=game.touch.button_rect(action)
	check(game.touch.is_visible_in_tree() and box.has_area(),"visible "+action)
	await press_at(box)
func press_at(box:Rect2)->void:
	if not box.has_area():return
	for down: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 73
		event.pressed = down
		event.position = box.get_center()
		root.push_input(event,true)
		Input.flush_buffered_events()
		await frames(1)
func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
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
		check(game.hud._prompt.accessibility_name.contains("Left valve"),"accessible valve name")
		check(game.touch.hearth_label.contains("Left valve") and "interact" in game.touch.visible_ids(),"valve named in action ring")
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
			game._render(.016)
			var original:Dictionary=game.target
			var second:Dictionary=game.targets[1]
			var prior_state:int=puzzle._read(s)
			await finger("next")
			await frames()
			var picker:=game.nearby
			check(picker.is_visible_in_tree() and picker.index==0,"open named mine targets")
			if picker.visible:
				check(picker.items[0].anchor==original,"first target matches valve prompt")
				await press_at(picker._cycle.get_global_rect())
				check(picker.index==1 and picker.items[1].anchor==second,"touch Next cycles candidates")
				check(picker.confirm.text.contains(second.name),"confirmation names mine object")
				check(puzzle._read(s)==prior_state and game.target==original,"preview does not operate a valve")
				await press_at(picker._close.get_global_rect())
				await frames()
				check(not game.paused() and game.target==original,"Cancel restores selected mine target")
		# Visit the shrine directly and verify the accessible fallback through Use.
		s.pos = Vector2(shrine.p)
		game._last_cell = Vector2i.MAX
		game._target()
		game._render(.016)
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
