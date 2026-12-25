extends SceneTree
## Physical 320x240 at 160 dpi, mapped to a 1280x960 logical viewport.
const Touch = preload("res://ui/touch.gd")
var failures := 0
var checks := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL compact touch: ",what)
func finger(t: Control, id: String, down: bool, index: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = t.button_rect(id).get_center()
	t._input(e)
	Input.flush_buffered_events()
func validate_page(t: Control, safe: Rect2) -> void:
	var visible: Array = t.visible_ids()
	check("page" in visible,"page switch visible")
	for id: String in visible:
		var rect: Rect2 = t.button_rect(id)
		check(safe.encloses(rect),id + " must be within safe area")
		check(rect.size.x * 0.25 >= 48 and rect.size.y * 0.25 >= 48,id + " needs at least 48 physical pixels")
	for i: int in visible.size():
		for j: int in range(i+1,visible.size()):
			check(not t.button_rect(visible[i]).intersects(t.button_rect(visible[j])),"buttons must not overlap")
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
	t.set_target_count(2)
	var safe := Rect2(Vector2.ZERO,Vector2(1280,960))
	t.layout_for(safe,true)
	validate_page(t,safe)
	var first: Array = t.visible_ids()
	for id: String in first:
		if id == "page": continue
		finger(t,id,true,8)
		check(Input.is_action_pressed("ed_" + id),id + " is pressable on first page")
		finger(t,id,false,8)
		check(not Input.is_action_pressed("ed_" + id),id + " releases on first page")
	check("right" in first and "attack" in first,"primary movement and attack visible")
	finger(t,"right",true,1)
	finger(t,"attack",true,2)
	check(Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_attack"),"movement and attack can be held together")
	finger(t,"right",false,1)
	finger(t,"page",true,3)
	check(Input.is_action_pressed("ed_attack"),"opening More preserves a visible held attack")
	finger(t,"attack",false,2)
	finger(t,"page",false,3)
	validate_page(t,safe)
	var second: Array = t.visible_ids()
	for id: String in second:
		if id == "page": continue
		finger(t,id,true,8)
		check(Input.is_action_pressed("ed_" + id),id + " is pressable on second page")
		finger(t,id,false,8)
		check(not Input.is_action_pressed("ed_" + id),id + " releases on second page")
	for id: String in t.action_ids():
		check(id in first or id in second,id + " must be reachable on a page")
	check(first != second,"page changes visible actions")
	check(not Input.is_action_pressed("ed_right") and not Input.is_action_pressed("ed_attack"),"page change leaves no stuck controls")
	finger(t,"right",true,4)
	finger(t,"heavy",true,5)
	check(Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_heavy"),"held actions before resize")
	t.layout_for(Rect2(Vector2.ZERO,Vector2(1440,720)),false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_right") and not Input.is_action_pressed("ed_heavy"),"resize releases held actions")
	check("page" in t.visible_ids() and "heavy" not in t.visible_ids(),"normal landscape returns to primary field controls")
	for id: String in t.visible_ids():
		check(t.button_rect(id).size.x >= 108,"normal landscape retains full-size controls")
	t.layout_for(safe,true)
	check("attack" in t.visible_ids(),"re-entering compact resets to first page")
	print("Compact touch ",checks," checks, ",failures," failures")
	t.queue_free()
	await process_frame
	quit(1 if failures else 0)
