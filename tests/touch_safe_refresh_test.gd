extends SceneTree
const Touch = preload("res://tests/fixtures/touch_counted.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var touch := Touch.new()
	root.add_child(touch)
	await process_frame
	touch.size = Vector2(1280,720)
	touch.set_active(true)
	touch._relayout()
	# Enter combat using the actual exploration control so both layouts
	# are exercised before a simulated change of display safe area.
	var draw := touch.button_rect("draw")
	var finger := InputEventScreenTouch.new()
	finger.position = draw.get_center()
	for down in [true,false]:
		finger.pressed = down
		touch._input(finger)
		Input.flush_buffered_events()
	var expected := touch.button_rect("attack")
	var calls: int = touch.layout_calls
	for i: int in 20:
		touch._process(0.016)
	var unchanged: bool = touch.layout_calls == calls
	touch.layout_for(Rect2(0,0,400,400))
	var alternate := touch.button_rect("attack")
	touch._process(0.016)
	var ok := draw.has_area() and expected.has_area() and alternate.has_area() and unchanged and alternate != expected and touch.button_rect("attack") == expected and touch.layout_calls == calls + 2
	print("Touch safe-area refresh ", "PASS" if ok else "FAIL")
	touch.queue_free()
	await process_frame
	quit(0 if ok else 1)
