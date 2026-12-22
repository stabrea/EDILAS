extends SceneTree
## Disposable, in-memory chart fixtures, no slot access. Pass -- --capture to a GL run
## to save a native-rendered viewport matrix under cartography/captures/.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Map = preload("res://cartography/map.gd")
const Ink = preload("res://cartography/ink.gd")

var panel := Map.new()
var world := World.new()
var s := State.new()
var events: Array[String] = []
var failures := 0
var checks := 0
var capture := false
var opening := 0
var pan_us: Array[int] = []

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	root.add_child(panel)
	panel.closed.connect(func() -> void: events.append("closed"))
	panel.pinned.connect(func(id: String) -> void: events.append("pin:"+id))
	panel.travel.connect(func(id: String) -> void: events.append("travel:"+id))
	_run.call_deferred()

func _expect(cond: bool, explanation: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("Chart check failed: ", explanation)

func _open(id: String = "marcus", factor: float = 1.0) -> void:
	var start := Time.get_ticks_usec()
	var objective := "Take the Spirit Ember from the farmhouse hearth."
	if s.mode == "dungeon":
		objective = "Clear the floor and reach the stairs."
	elif s.mode == "room":
		objective = "Hear the story of the Chosen at the tavern."
	elif id.begins_with("dungeon"):
		objective = "Clear the %s." % world.lookup(id).name
	panel.open_map(s,world,id,objective,factor)
	opening = maxi(opening, Time.get_ticks_usec() - start)

func _button(code: Key, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	root.push_input(event, true)

func _mouse(p: Vector2, index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = index
		event.pressed = down
		root.push_input(event, true)

func _pad(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	root.push_input(event, true)

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	if capture:
		await RenderingServer.frame_post_draw
		for frame: int in 120:
			if not panel._chart.pending:
				break
			await RenderingServer.frame_post_draw
		_expect(not panel._chart.pending, "terrain bake finite for " + name)
		var output := "res://cartography/captures/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
		var f := FileAccess.open(output + ".gdignore", FileAccess.WRITE)
		f.close()
		var result := root.get_texture().get_image().save_png(output + name + ".png")
		_expect(result == OK, "viewport capture " + name)

func _run() -> void:
	await process_frame
	world.configure(s)
	for i: int in range(-1,2):
		for j: int in range(-1,2):
			s.visited[Vector2i(i,j)] = true
	s.visited.marcus = true
	var prior: PackedByteArray = var_to_bytes(s.visited)
	_open("home")
	await _shot("haven")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_expect(Ink._paper_bounds == panel._board and Ink._paper_points.size() == 190, "paper geometry matches initial chart dimensions")
		var expected_y := -40.0 + 20.0 * sin(-40.0 * 0.013) + 9.0 * cos(40.0 * 0.006)
		_expect(is_equal_approx(Ink._paper_lines[0][0].y, expected_y), "cached paper preserves original celestial geometry")
	var base_key := panel._chart._cache_key
	var heading := panel._columns.get_child(1)
	_button(KEY_M)
	_expect(panel._state == null and panel._chart._state == null and panel._chart._world == null, "dismissal releases session and world")
	_open("home")
	_expect(panel._columns.get_child(1) == heading and panel._chart._cache_key == base_key, "repeat lookup reuses the same panel and survey")
	_button(KEY_M)
	s.blocks[Vector2i(2,3)] = ["floor","lantern"]
	_open("home")
	_expect(panel._chart._cache_key != base_key, "new construction invalidates the survey")
	_button(KEY_M)
	s.blocks.clear()
	s.depleted[Vector2i(3,-8)] = s.day + 2
	_open("home")
	_expect(panel._chart._cache_key != base_key, "gathered node invalidates the survey")
	_button(KEY_M)
	s.depleted.clear()
	var other := State.new()
	other.slot = 3
	other.visited = s.visited.duplicate()
	var other_world := World.new()
	other_world.configure(other)
	panel.open_map(other, other_world, "home", "A second survey", 1.0)
	_expect(panel._chart._cache_key != base_key and panel._columns.get_child(1) != heading, "identical separate seeds never share a character cache")
	_button(KEY_M)
	events.clear()
	_open()
	await process_frame
	_expect(panel.visible and panel._selected.get("id") == "marcus","opens selected objective")
	_expect(panel._chart.strength_at(Vector2i(-5,-5)) > 0, "negative-coordinate survey")
	_expect(panel._chart.strength_at(Vector2i(-500,-500)) == 0.0,"unexplored terrain hidden")
	_expect(world.lookup("town1") not in panel._sites, "no visits beyond chapter gate")
	var home: Dictionary = world.lookup("home")
	var cell := panel._matrix() * Vector2(home.p)
	_mouse(cell)
	await process_frame
	_expect(panel._selected == home, "mouse selection in screen space")
	var before := panel._scale
	_mouse(cell, MOUSE_BUTTON_WHEEL_UP)
	_expect(panel._scale > before, "pointer zoom")
	_expect((panel._matrix() * Vector2(home.p)).distance_to(cell) < 0.01, "zoom fixed under pointer")
	_button(KEY_C)
	_button(KEY_LEFT)
	await process_frame
	await process_frame
	_button(KEY_LEFT, false)
	_expect(panel._camera != s.pos, "arrow pan")
	_pad(JOY_BUTTON_LEFT_STICK)
	_expect(panel._camera == s.pos, "controller recenter")
	_pad(JOY_BUTTON_Y)
	_expect(panel._filter == 1 and panel._selected.id == "town0", "controller filters to town")
	_button(KEY_T)
	_button(KEY_T)
	_expect(events.is_empty(), "no travel to rumors")
	_button(KEY_ESCAPE)
	_expect(events == ["closed"] and not panel.visible, "close emits once")
	_expect(prior == var_to_bytes(s.visited) and s.xp == 0, "camera actions do not write discovery or XP")
	s.visited.town0 = true
	s.battle.aggro = true
	_open("town0")
	_button(KEY_T)
	_button(KEY_T)
	_expect(not panel._confirm and panel.visible, "combat travel guard")
	_button(KEY_M)
	s.battle.aggro = false
	_open("town0")
	_pad(JOY_BUTTON_X)
	_expect(panel._confirm and panel.visible, "one press prompts, does not warp")
	_pad(JOY_BUTTON_X)
	_expect(not panel.visible and events.back() == "travel:town0", "confirmed town request")
	_open("town0")
	await process_frame
	await process_frame
	var travel_btn := panel._columns.get_child(4) as Button
	if travel_btn:
		_mouse(travel_btn.get_global_rect().get_center())
		await process_frame
		_expect(panel.visible and panel._confirm, "travel click waits for second click")
		_button(KEY_TAB)
		_expect(not panel._confirm, "new selection cancels travel")
	else:
		_expect(false, "missing travel button")
	_button(KEY_ESCAPE)
	_open("home")
	_button(KEY_ENTER)
	_expect(events.back() == "pin:home" and not panel.visible, "pin requests an existing field site")
	s.flags.pin = "home"
	_open("marcus")
	_pad(JOY_BUTTON_A)
	_expect(events.back() == "pin:", "clear existing pin")
	s.flags.erase("pin")
	for factor: float in [1.0,1.25,1.5,2.0]:
		_open("dungeon0",factor)
		for i: int in 6:
			_button(KEY_F)
			await process_frame
			_expect(panel._toolbar.get_rect().end.x < panel._board.end.x, "toolbar in bounds at %s" % factor)
			_expect(panel._columns.size.x <= panel._side.size.x + 1, "scroll column width at %s" % factor)
		if factor == 2.0:
			await _shot("large")
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				_expect(Ink._paper_bounds == panel._board and Ink._paper_points.size() == 190, "paper geometry updates for larger text")
		_mouse(panel._close_btn.get_global_rect().get_center())
		_expect(not panel.visible, "pointer close at %s" % factor)
	s.mode = "room"
	s.place = "tavern"
	world.configure(s)
	s.pos = world.spawn()
	_open("harold", 1.25)
	await _shot("tavern")
	_button(KEY_ENTER)
	_expect(panel.visible, "room pin guard")
	_pad(JOY_BUTTON_B)
	s.mode = "dungeon"
	s.place = "dungeon0"
	s.floor_no = 4
	world.configure(s)
	s.pos = world.spawn()
	_open("dungeon0")
	await _shot("mines")
	_expect(panel._selected.id == "shrine","floor directs to shrine before solving")
	_expect(panel._chart.coverage.has(Vector2i(s.pos)), "survey chamber spawn")
	var key := panel.find_children("*", "GridContainer", true, false).front() as GridContainer
	_mouse((key.get_child(2) as Control).get_global_rect().get_center())
	_expect(panel._selected.id == "stairs","legend locates stairs independently of exit")
	_button(KEY_M)
	s.floor_no = 5
	world.configure(s)
	s.pos = world.spawn()
	_open("dungeon0")
	var spirit_idx := panel._sites.find_custom(func(a: Dictionary) -> bool: return a.id == "spirit")
	_expect(spirit_idx == -1, "secret remains hidden on first visit")
	_button(KEY_M)
	s.flags.ritual = true
	world.configure(s)
	_open("dungeon0")
	_expect(world.lookup("spirit") in panel._sites, "ritual reveals a new chamber")
	_button(KEY_M)
	s.place = "strata"
	for depth: int in [6, 25, 55, 81, 120]:
		s.floor_no = depth
		s.region = World.strata_region(depth)
		world.configure(s)
		s.pos = world.spawn()
		_open("strata", 1.25)
		var complete := true
		for point: Vector2i in world.interior.cells:
			if world.interior.cells[point].ground != "wall" and panel._chart.strength_at(point) <= 0:
				complete = false
				break
		_expect(complete, "all side chambers surveyed at depth %d" % depth)
		_expect(world.lookup("ledger") in panel._sites, "ledger at depth %d" % depth)
		if depth == 120:
			await _shot("strata")
		_button(KEY_M)
	s.mode = "field"
	s.place = ""
	s.unlocked = 6
	s.region = 2
	s.pos = Vector2(81,-3)
	world.configure(s)
	for i: int in range(0,60):
		for j: int in range(-2,3):
			s.visited[Vector2i(i, j)] = true
	for a: Dictionary in world.anchors:
		if a.kind == "town":
			s.visited[a.id] = true
	_open("dungeon2")
	panel._zoom(0.075)
	await _shot("route")
	var glyph := panel._symbol(panel._selected,panel._matrix())
	_expect(glyph.distance_to(panel._matrix() * s.pos) >= 40, "close icons spare the player")
	_expect(panel._hit(glyph) == panel._selected, "shifted icon remains clickable")
	if capture:
		for n: int in 36:
			var start := Time.get_ticks_usec()
			panel._pan(Vector2(4,2))
			await RenderingServer.frame_post_draw
			pan_us.append(Time.get_ticks_usec() - start)
		pan_us.sort()
		print("cartography: warm route pan wait-to-post-draw vsync inclusive p50 %d us, p95 %d us, n=%d" % [pan_us[18],pan_us[34],pan_us.size()])
	_expect(panel._chart.strength_at(Vector2i(233,2)) == 1.0, "far survey chunk retained")
	_button(KEY_M)
	print("cartography: %d checks, %d failures, max open (not draw) %d us" % [checks, failures, opening])
	panel.queue_free()
	await process_frame
	quit(1 if failures else 0)
