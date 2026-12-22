extends SceneTree
## Runs on a fresh Game.testing namespace. No production slots are read or written.
const Game = preload("res://main.gd")
var g := Game.new()
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TOUCH BUILD UNDO FAIL ",label)
func frames(n: int = 4) -> void:
	for i: int in n:
		await process_frame
func tap(id: String, index: int = 15) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = g.touch.button_rect(id).get_center()
	event.pressed = true
	root.push_input(event,true)
	Input.flush_buffered_events()
	await frames(2)
	event.pressed = false
	root.push_input(event,true)
	Input.flush_buffered_events()
	await frames(2)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	g.testing = true
	g.touch_platform = true
	root.add_child(g)
	await frames()
	g.session.begin(1,1927,0)
	g._activate()
	await frames()
	check(g.touch.has_method("set_build_mode"),"build-specific control API")
	if not g.touch.has_method("set_build_mode"):
		await g.music.shutdown()
		g.queue_free()
		await frames()
		quit(1)
		return
	check(g.s.trade({}, {"wood":10}),"fixture obtains building materials through inventory")
	var before: int = g.s.count("wood")
	var site := Vector2i.MAX
	for x: int in range(-6,7):
		for y: int in range(-6,7):
			var pos := Vector2i(x,y)
			if g.session.craft.can_place(g.s,pos,"floor") == "":
				site = pos
				break
		if site != Vector2i.MAX:
			break
	check(site != Vector2i.MAX,"legal floor placement exists")
	if site != Vector2i.MAX:
		check(g.session.craft.place_block(g.s,site,"floor"),"place through actual crafting logic")
		check(g.s.count("wood") == before - 1 and g.s.blocks.has(site),"floor costs wood")
		# Outside build mode, the original Next control must not undo the floor.
		await tap("next")
		check(g.s.blocks.has(site) and g.s.count("wood") == before - 1,"Next outside build does not undo")
		g.build = "floor"
		await frames(3)
		check(g.touch.button_rect("next").has_area(),"Undo is available without changing targets")
		await tap("next")
		check(not g.s.blocks.has(site),"touch Undo removes latest actual placement")
		check(g.s.count("wood") == before,"touch Undo returns materials")
		check(g.s.craft.history.is_empty(),"undo history consumed once")
		# Hold a synthetic compact viewport steady while the actual scene routes touch.
		g.set_process(false)
		g.touch.set_process(false)
		g.touch.layout_for(Rect2(0,0,1280,720),true)
		check(g.touch.visible_ids().has("next") and g.touch.button_rect("next").has_area(),"Undo reachable on compact first page")
		check(g.session.craft.place_block(g.s,site,"floor"),"place a second real floor for compact input")
		await tap("next",16)
		check(not g.s.blocks.has(site) and g.s.count("wood") == before,"compact touch Undo removes floor and refunds wood")
		check(g.session.craft.place_block(g.s,site,"floor"),"place actual floor for gamepad")
		g.build = ""
		var pad := InputEventJoypadButton.new()
		pad.device = 0
		pad.button_index = JOY_BUTTON_DPAD_LEFT
		pad.pressed = true
		root.push_input(pad,true)
		Input.flush_buffered_events()
		await frames(2)
		pad.pressed = false
		root.push_input(pad,true)
		Input.flush_buffered_events()
		await frames(2)
		check(g.s.blocks.has(site) and g.s.count("wood") == before - 1,"D-pad left outside build cannot undo")
		g.build = "floor"
		pad.pressed = true
		root.push_input(pad,true)
		Input.flush_buffered_events()
		await frames(2)
		pad.pressed = false
		root.push_input(pad,true)
		Input.flush_buffered_events()
		await frames(2)
		check(not g.s.blocks.has(site) and g.s.count("wood") == before,"gamepad D-pad left undoes build and refunds")
	var dir: String = g.archive._directory
	var config_path: String = g.controls.path
	await g.music.shutdown()
	g.queue_free()
	await frames()
	OS.delay_msec(250)
	if config_path.begins_with("user://test_") and FileAccess.file_exists(config_path):
		DirAccess.remove_absolute(config_path)
	if dir.contains("/test_") and DirAccess.dir_exists_absolute(dir):
		for file: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)
	print("Touch build Undo: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
