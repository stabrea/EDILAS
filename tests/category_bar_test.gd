extends SceneTree
const CategoryBar = preload("res://ui/category_bar.gd")
var checks := 0
var failures := 0
var selected: Array[String] = []
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL category bar ",label)
func _initialize() -> void:
	_run.call_deferred()
func _capture(value: String) -> void:
	selected.append(value)
func _run() -> void:
	var bar := CategoryBar.new()
	root.add_child(bar)
	bar.selected.connect(_capture)
	bar.setup(["All","Food","Gear","Materials"],"All",1.5,4.0)
	await process_frame
	check(bar.value == "All","initial selection")
	check(bar.buttons.size() == 4,"all four filters available")
	for b: Button in bar.buttons:
		check(b.custom_minimum_size.y >= 192,"compact 48 physical pixel height")
		check(b.focus_mode == Control.FOCUS_ALL,"keyboard focus")
		check(not b.accessibility_name.is_empty(),"accessible name")
	bar.buttons[2].pressed.emit()
	check(bar.value == "Gear" and selected == ["Gear"],"activation selects gear exactly once")
	bar.buttons[2].pressed.emit()
	check(selected.size() == 1,"reselect does not emit again")
	bar.size = Vector2(800,200)
	bar.buttons[1].grab_focus()
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	root.push_input(key,true)
	await process_frame
	key = InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = false
	root.push_input(key,true)
	await process_frame
	check(bar.value == "Food" and selected.back() == "Food","keyboard Enter selects focused filter")
	bar.setup(["All","Food","Food","","Gear"],"missing",1.0,0.0)
	check(bar.value == "All" and bar.buttons.size() == 3,"deduplicates and falls back")
	bar.queue_free()
	await process_frame
	print("Category bar %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
