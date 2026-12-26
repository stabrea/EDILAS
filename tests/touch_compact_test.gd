extends SceneTree
## Physical 320x240 at 160 dpi, mapped to a 1280x960 logical viewport.
const Touch = preload("res://ui/touch.gd")
var failures := 0
var checks := 0
var contacts := {}
var requests: Array[String] = []

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL compact touch: ",what)

func finger(t: Touch, id: String, down: bool, index: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	if down:
		var rect := t.button_rect(id)
		check(rect.has_area(),"missing "+id)
		if not rect.has_area():return
		contacts[index] = rect.get_center()
	if not contacts.has(index):return
	# Use the original screen point even when tapping changes the page.
	e.position = contacts[index]
	if not down:contacts.erase(index)
	t._input(e)
	Input.flush_buffered_events()

func tap(t: Touch,id:String) -> void:
	finger(t,id,true,8)
	finger(t,id,false,8)

func validate_page(t: Touch, safe: Rect2) -> void:
	var visible: Array = t.visible_ids()
	for id: String in visible:
		var rect := t.button_rect(id)
		check(safe.encloses(rect),id + " must be within safe area")
		check(rect.size.x * 0.25 >= 48 and rect.size.y * 0.25 >= 48,id + " needs at least 48 physical pixels")
	for i: int in visible.size():
		for j: int in range(i+1,visible.size()):
			check(not t.button_rect(visible[i]).intersects(t.button_rect(visible[j])),"overlapping touch targets "+visible[i]+"/"+visible[j])

func test_action(t: Touch, id: String)->void:
	finger(t,id,true,8)
	check(Input.is_action_pressed("ed_" + id),id + " is pressable")
	finger(t,id,false,8)
	check(not Input.is_action_pressed("ed_" + id),id + " releases")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for id: String in ["up","down","left","right","attack","heavy","guard","dodge","switch","imprint","interact","next","pause"]:
		if not InputMap.has_action("ed_" + id):
			InputMap.add_action("ed_" + id)
	check(Touch.compact_window_for(Vector2(320,240)),"320x240 chooses compact")
	check(not Touch.compact_window_for(Vector2(640,320)),"640x320 keeps standard")
	check(not Touch.compact_window_for(Vector2.ZERO),"unknown display size avoids compact assumptions")
	var t := Touch.new()
	root.add_child(t)
	await process_frame
	t.set_active(true)
	t.hearth_request.connect(func(id:String)->void:requests.append(id))
	t.hearth_focus("Draw water",true,true)
	var safe := Rect2(Vector2.ZERO,Vector2(1280,960))
	t.layout_for(safe,true)
	validate_page(t,safe)
	var exploration := t.visible_ids()
	check("draw" in exploration and "attack" not in exploration,"exploration has a draw action, not a swing")
	for id: String in ["up","left","down","right","interact"]:
		test_action(t,id)
	tap(t,"next")
	check(requests==["nearby"] and not Input.is_action_pressed("ed_next"),"choose nearby once without blind cycling")
	t.hearth_focus("Draw water",true,false)
	check("next" not in t.visible_ids(),"single target requires no picker")
	tap(t,"draw")
	validate_page(t,safe)
	var combat := t.visible_ids()
	check("page" in combat and "attack" in combat,"Strike and More available")
	for id: String in ["attack","heavy","guard","dodge"]:
		test_action(t,id)
	# Opening the sheet retires held combat buttons without cancelling the stick.
	finger(t,"right",true,1)
	finger(t,"attack",true,2)
	finger(t,"guard",true,4)
	check(Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_attack") and Input.is_action_pressed("ed_guard"),"movement and combat held together")
	tap(t,"page")
	check(Input.is_action_pressed("ed_right"),"skills preserve the steering finger")
	check(not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_guard"),"skills retire hidden combat actions")
	validate_page(t,safe)
	var skills := t.visible_ids()
	check("switch" in skills and "imprint" in skills and "attack" not in skills,"skills sheet replaces combat targets")
	test_action(t,"switch")
	check(t.visible_ids()==combat,"swap returns to combat")
	check(not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_guard"),"old fingers cannot rearm combat")
	finger(t,"attack",false,2)
	finger(t,"guard",false,4)
	finger(t,"right",false,1)
	check(not Input.is_action_pressed("ed_right"),"movement releases after skills")
	tap(t,"page")
	test_action(t,"imprint")
	check(t.visible_ids()==combat,"Mark returns to combat")
	tap(t,"page")
	tap(t,"close")
	check(t.visible_ids()==combat,"close returns to combat")
	tap(t,"page")
	tap(t,"sheathe")
	check("draw" in t.visible_ids() and "attack" not in t.visible_ids(),"sheathe returns to exploration")
	for id: String in t.action_ids():
		# Pause moved to the persistent HUD in field mode.
		if id!="pause":check(id in exploration or id in combat or id in skills,id + " must be reachable")
	tap(t,"draw")
	finger(t,"right",true,4)
	finger(t,"heavy",true,5)
	check(Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_heavy"),"held actions before resize")
	t.layout_for(Rect2(Vector2.ZERO,Vector2(1440,720)),false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_right") and not Input.is_action_pressed("ed_heavy"),"resize releases held actions")
	check("page" in t.visible_ids() and "heavy" in t.visible_ids(),"normal landscape retains primary combat controls")
	for id: String in t.visible_ids():
		check(t.button_rect(id).size.x >= 108,"normal landscape retains full-size controls")
	t.layout_for(safe,true)
	check("attack" in t.visible_ids(),"re-entering compact retains combat")
	print("Compact touch ",checks," checks, ",failures," failures")
	t.queue_free()
	await process_frame
	quit(1 if failures else 0)
