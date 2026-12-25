extends SceneTree
## Synthetic fingers on the touch overlay only. No game, save or device needed.
const Touch = preload("res://ui/touch.gd")
const PointerWatcher = preload("res://tests/fixtures/pointer_watcher.gd")
var pad := Touch.new()
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL touch layout ",message)

func finger(id: String, index: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pad.button_rect(id).get_center()
	event.pressed = down
	pad._input(event)
	Input.flush_buffered_events()

func drag(id: String, index: int) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = pad.button_rect(id).get_center()
	pad._input(event)
	Input.flush_buffered_events()

func page() -> void:
	finger("page",9,true)
	finger("page",9,false)

func validate(safe: Rect2, side: float) -> void:
	var seen := pad.visible_ids()
	for id: String in seen:
		var box := pad.button_rect(id)
		check(safe.encloses(box) and box.size.x >= side and box.size.y >= side,"size and inset "+id)
		check(pad._at(box.get_center()) == id and pad._mouse_blocks[id].visible,"hit and mouse routing "+id)
		for other: String in seen:
			if id < other:
				check(not box.grow(7.9).intersects(pad.button_rect(other)),"clear gap "+id+" and "+other)

func pointer(point: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.device = InputEvent.DEVICE_ID_EMULATION
		event.pressed = down
		root.push_input(event,true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for id: String in pad.action_ids():
		if not InputMap.has_action("ed_"+id):
			InputMap.add_action("ed_"+id)
	root.add_child(pad)
	pad.set_active(true)
	var watcher := PointerWatcher.new()
	root.add_child(watcher)
	pad.layout_for(Rect2(0,0,1280,720))
	pointer(pad._stick)
	pointer(pad._stick+Vector2(58,58))
	pointer(pad.button_rect("attack").get_center())
	check(watcher.presses == 0,"stick center, diagonal and action block emulated pointer")
	pointer(Vector2(640,360))
	check(watcher.presses == 1,"free terrain still receives pointer")
	watcher.queue_free()
	for safe: Rect2 in [Rect2(0,0,1280,720),Rect2(70,16,1420,680),Rect2(0,0,1280,960)]:
		var compact := safe.size.y == 960
		var side := 192.0 if compact else 108.0
		pad.layout_for(safe,compact)
		pad.set_target_count(0)
		validate(safe,side)
		check(pad.visible_ids().size() == 10 and pad._label("page") == "More","stick and six actions")
		check(pad._has_point(pad._stick) and pad._has_point(pad._stick+Vector2(55,55)),"pointer blocked across inner stick")
		check(not pad._has_point(safe.get_center()),"playfield pointer remains available")
		for id: String in ["next","switch","imprint","heavy"]:
			check(not pad.button_rect(id).has_area() and not pad._mouse_blocks[id].visible,"no invisible button "+id)
		var original := pad._rects.duplicate()
		pad.set_target_count(1)
		check(pad._rects == original,"one candidate needs no selector")
		pad.set_target_count(2)
		validate(safe,side)
		finger("right",1,true)
		finger("next",2,true)
		check(Input.is_action_pressed("ed_next"),"multiple candidates enable Next")
		pad.set_target_count(1)
		Input.flush_buffered_events()
		check(not Input.is_action_pressed("ed_next") and Input.is_action_pressed("ed_right"),"losing Next preserves movement")
		drag("attack",2)
		check(not Input.is_action_pressed("ed_attack"),"removed button cannot become a strike")
		finger("next",2,false)
		page()
		validate(safe,side)
		check(pad._label("page") == "Back","More offers Back")
		for id: String in original:
			check(original[id] == pad.button_rect(id),"stable position for "+id)
		for id: String in ["switch","imprint","heavy"]:
			finger(id,3,true)
			check(Input.is_action_pressed("ed_"+id),"More exposes "+id)
			finger(id,3,false)
		finger("heavy",3,true)
		page()
		check(not Input.is_action_pressed("ed_heavy") and Input.is_action_pressed("ed_right"),"Back releases hidden action")
		finger("heavy",3,false)
		finger("right",1,false)
		finger("guard",4,true)
		for id: String in ["pause","interact","attack","dodge","up","page","guard"]:
			drag(id,4)
			check((id == "page" or not Input.is_action_pressed("ed_"+id)) and pad._label("page") == "More","drag cannot press "+id)
		finger("guard",4,false)
		page()
		pad.set_build_mode(true)
		validate(safe,side)
		check(pad._label("next") == "Undo" and "imprint" in pad.visible_ids(),"build Undo and rotate are direct")
		pad.set_build_mode(false)
		pad.set_arena_mode(true)
		validate(safe,side)
		for id: String in ["guard","attack","dodge","heavy","switch","imprint","pause"]:
			check(id in pad.visible_ids(),"arena one-touch "+id)
		pad.set_arena_mode(false)
		page()
		pad.set_active(false)
		pad.set_active(true)
		check(pad._rects == original,"returning to the field restores the primary layout")
	pad.queue_free()
	await process_frame
	print("Touch priority layout ",checks," checks, ",failures," failures")
	quit(int(failures != 0))
