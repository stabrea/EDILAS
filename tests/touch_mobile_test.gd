extends SceneTree

const Touch = preload("res://ui/touch.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error("touch test: " + message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func tap(t: Touch, id: String) -> void:
	var r := t.button_rect(id)
	check(r.has_area(), "missing touch control " + id)
	if not r.has_area():return
	var event := InputEventScreenTouch.new()
	event.index = 37
	event.position = r.get_center()
	for down in [true,false]:
		event.pressed = down
		t._input(event)
		Input.flush_buffered_events()

func check_layout(t: Touch, bounds: Rect2) -> void:
	check(t._reach > 0.0,"stick has a positive travel radius")
	for id: String in ["up","down","left","right"]:
		var direction:Vector2={"up":Vector2.UP,"down":Vector2.DOWN,"left":Vector2.LEFT,"right":Vector2.RIGHT}[id]
		var offset:=t.button_rect(id).get_center()-t._stick
		check(offset.normalized().dot(direction)>.999 and absf(offset.length()-t._reach)<.1,"physical steering direction "+id)
	var all := t.visible_ids()
	for i: int in all.size():
		var r := t.button_rect(all[i])
		check(r.size.x >= 108 and r.size.y >= 108,"touch target under 48 px on 640x320 landscape " + all[i])
		check(bounds.encloses(r),"touch target outside viewport " + all[i])
		for j: int in range(i + 1,all.size()):
			check(not r.intersects(t.button_rect(all[j])),"overlapping controls " + all[i] + " / " + all[j])

func run() -> void:
	for id: String in ["up","down","left","right","attack","heavy","guard","dodge","switch","imprint","interact","next","pause"]:
		if not InputMap.has_action("ed_" + id):
			InputMap.add_action("ed_" + id)
	var t := Touch.new()
	root.add_child(t)
	t.set_active(true)
	var requests:Array[String]=[]
	t.hearth_request.connect(func(id:String)->void:requests.append(id))
	t.hearth_focus("Draw water",true,true)
	for dimensions: Vector2 in [Vector2(1280,720),Vector2(1600,720),Vector2(1280,960),Vector2(1280,1280)]:
		var bounds := Rect2(Vector2.ZERO,dimensions)
		t.layout_for(bounds)
		check_layout(t,bounds)
		check("interact" in t.visible_ids() and "attack" not in t.visible_ids(),"exploration defaults to interacting")
		tap(t,"draw")
		check_layout(t,bounds)
		check("attack" in t.visible_ids() and "guard" in t.visible_ids(),"combat actions exposed")
		tap(t,"page")
		tap(t,"sheathe")
		check(not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_heavy"),"changing stance never attacks")
	# An inset models a display cutout and keeps every control within the safe region.
	var inset := Rect2(75,30,1130,660)
	t.layout_for(inset)
	for id: String in t.visible_ids():
		check(inset.encloses(t.button_rect(id)),"touch target outside inset safe area " + id)
	for left_hand: bool in [false,true]:
		for size: int in [95,120]:
			t.set_hearth(left_hand,size,55)
			check_layout(t,inset)
			check((t._stick.x>inset.get_center().x)==left_hand,"stick stays opposite action hand")
			var thumb:=InputEventScreenTouch.new()
			thumb.pressed=true
			thumb.index=77
			thumb.position=t._stick+Vector2.RIGHT*t._reach*.62
			t._input(thumb)
			Input.flush_buffered_events()
			var axis:=t.travel_axis(Vector2.ZERO)
			check(axis.x>.45 and axis.x<.55 and absf(axis.y)<.0001,"analog half-speed on either side")
			tap(t,"draw")
			check_layout(t,inset)
			check((t.button_rect("attack").get_center().x<inset.get_center().x)==left_hand,"draw swaps to attack on configured hand")
			check(t.travel_axis(Vector2.ZERO).is_equal_approx(axis),"drawing preserves steering finger")
			tap(t,"page")
			tap(t,"sheathe")
			thumb.pressed=false
			t._input(thumb)
			Input.flush_buffered_events()
			check(not Input.is_action_pressed("ed_right"),"mirrored stick releases")
	t.set_hearth(false,100,100)
	# Distinct fingers can move and strike simultaneously.
	t.layout_for(Rect2(Vector2.ZERO,Vector2(1280,720)))
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = t.button_rect("right").get_center()
	touch.pressed = true
	t._input(touch)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_right"),"movement press")
	tap(t,"draw")
	check(Input.is_action_pressed("ed_right") and not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_heavy"),"drawing while moving cannot start an attack or interrupt movement")
	var other := InputEventScreenTouch.new()
	other.index = 7
	other.position = t.button_rect("attack").get_center()
	other.pressed = true
	t._input(other)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_attack"),"simultaneous attack")
	touch.pressed = false
	t._input(touch)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_attack"),"independent release")
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = t.button_rect("attack").end + Vector2(2,2)
	t._input(drag)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_attack"),"drag into gap releases attack")
	drag.position = t.button_rect("guard").get_center()
	t._input(drag)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_guard"),"drag through gap cannot engage a different action")
	t.set_active(false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_guard"),"deactivate leaves guarded action clear")
	check(not Input.is_action_pressed("ed_attack"),"deactivate clears held actions")
	t.set_active(true)
	var first := InputEventScreenTouch.new()
	first.index = 10
	first.position = t.button_rect("left").get_center()
	first.pressed = true
	t._input(first)
	var second := InputEventScreenTouch.new()
	second.index = 11
	second.position = first.position
	second.pressed = true
	t._input(second)
	Input.flush_buffered_events()
	first.pressed = false
	t._input(first)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_left"),"second finger keeps same action held")
	second.pressed = false
	t._input(second)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_left"),"last finger releases shared action")
	# Build mode remaps only Next, and switching modes cannot strand its old action.
	if "page" in t.visible_ids():
		tap(t,"page")
		tap(t,"sheathe")
	t.set_build_mode(false)
	t.set_target_count(2)
	var mover := InputEventScreenTouch.new()
	mover.index = 21
	mover.position = t.button_rect("right").get_center()
	mover.pressed = true
	t._input(mover)
	var selector := InputEventScreenTouch.new()
	selector.index = 22
	selector.position = t.button_rect("next").get_center()
	selector.pressed = true
	t._input(selector)
	Input.flush_buffered_events()
	check(requests==["nearby"] and not Input.is_action_pressed("ed_next"), "Next opens one nearby picker without cycling behind it")
	t.set_build_mode(true)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_next") and Input.is_action_pressed("ed_right"), "build remaps next while preserving held movement")
	selector.index = 23
	selector.position = t.button_rect("next").get_center()
	t._input(selector)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_touch_undo"), "undo held in build")
	t.set_build_mode(false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_touch_undo") and Input.is_action_pressed("ed_right"), "leaving build releases undo and preserves movement")
	mover.pressed = false
	t._input(mover)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_right"), "movement releases normally after mode changes")
	# Steer through a diagonal, guard with another finger and return to rest.
	tap(t,"draw")
	mover.position = t._stick
	mover.pressed = true
	t._input(mover)
	drag.index = mover.index
	drag.position = t._stick + Vector2(72,-72)
	t._input(drag)
	selector.index = 25
	selector.position = t.button_rect("guard").get_center()
	t._input(selector)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_up") and Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_guard"),"diagonal plus guard")
	drag.position = t._stick+Vector2(-82,-82)
	t._input(drag)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_up") and Input.is_action_pressed("ed_left") and not Input.is_action_pressed("ed_right"),"turn across sectors")
	drag.position = t._stick
	t._input(drag)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_up") and not Input.is_action_pressed("ed_left") and Input.is_action_pressed("ed_guard"),"neutral does not release guard")
	drag.position = t.button_rect("attack").get_center()
	t._input(drag)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_attack") and Input.is_action_pressed("ed_right"),"overshoot cannot attack")
	mover.canceled = true
	t._input(mover)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_right") and Input.is_action_pressed("ed_guard"),"cancel movement")
	t.set_active(false)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_guard") and t._second.is_empty(),"stop all axes on menu")
	print("touch mobile: %d checks" % checks)
	t.queue_free()
	quit(1 if failures else 0)
