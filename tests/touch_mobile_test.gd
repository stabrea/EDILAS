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

func run() -> void:
	for id: String in ["up","down","left","right","attack","heavy","guard","dodge","switch","imprint","interact","next","pause"]:
		if not InputMap.has_action("ed_" + id):
			InputMap.add_action("ed_" + id)
	var t := Touch.new()
	root.add_child(t)
	t.set_active(true)
	for dimensions: Vector2 in [Vector2(1280,720),Vector2(1600,720),Vector2(1280,960),Vector2(1280,1280)]:
		t.layout_for(Rect2(Vector2.ZERO,dimensions))
		var bounds := Rect2(Vector2.ZERO,dimensions)
		for id: String in t.visible_ids():
			var r: Rect2 = t.button_rect(id)
			check(r.size.x >= 108 and r.size.y >= 108,"touch target under 48 px on 640x320 landscape " + id)
			check(bounds.encloses(r),"touch target outside viewport " + id)
		var all: Array = t.visible_ids()
		for i: int in all.size():
			for j: int in range(i + 1,all.size()):
				check(not t.button_rect(all[i]).intersects(t.button_rect(all[j])),"overlapping controls")
	# An inset models a display cutout and keeps every control within the safe region.
	var inset := Rect2(75,30,1130,660)
	t.layout_for(inset)
	for id: String in t.visible_ids():
		check(inset.encloses(t.button_rect(id)),"touch target outside inset safe area " + id)
	# Distinct fingers can move and strike simultaneously.
	t.layout_for(Rect2(Vector2.ZERO,Vector2(1280,720)))
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = t.button_rect("right").get_center()
	touch.pressed = true
	t._input(touch)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("ed_right"),"movement press")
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
	check(Input.is_action_pressed("ed_next"), "next held before build")
	t.set_build_mode(true)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_next") and Input.is_action_pressed("ed_right"), "build remaps next while preserving held movement")
	selector.index = 23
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
