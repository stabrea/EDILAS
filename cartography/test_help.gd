extends SceneTree
const Map = preload("res://cartography/map.gd")
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
var errors := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("MAP HELP FAIL ",message)
func text_of(c: Node) -> String:
	var text := ""
	if c is Label or c is Button:
		text += str(c.text) + "\n"
	for child: Node in c.get_children():
		text += text_of(child)
	return text
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var state := State.new()
	var world := World.new()
	world.configure(state)
	var map := Map.new()
	root.add_child(map)
	await process_frame
	map.open_map(state,world,"home","Find the hearth",2.0)
	await process_frame
	check(not map._help_open,"help starts collapsed")
	check(text_of(map._columns).contains("Map help"),"help is discoverable")
	check(not text_of(map._columns).contains("mouse wheel"),"long directions collapsed")
	var touch_event := InputEventScreenTouch.new()
	touch_event.pressed = true
	map._input(touch_event)
	check(map._input_mode == "touch", "screen touch selects touch guidance")
	var help_button := map._columns.find_child("MapHelp", true, false) as Button
	check(help_button != null, "help button exists")
	map._side.ensure_control_visible(help_button)
	for i: int in 6: await process_frame
	var tap_position := help_button.get_global_rect().get_center()
	for down: bool in [true,false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 0
		tap.position = tap_position
		tap.pressed = down
		root.push_input(tap,true)
		var mouse := InputEventMouseButton.new()
		mouse.device = -1 # Godot's mouse-from-touch emulation.
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = tap_position
		mouse.global_position = tap_position
		mouse.pressed = down
		root.push_input(mouse,true)
		await process_frame
	await process_frame
	await process_frame
	if not map._help_open:
		printerr("MAP HELP FAIL touch disclosure did not open")
		quit(1)
		return
	check(map._help_open, "screen touch and emulated mouse tap expand help")
	check(map._side.scroll_vertical > 0, "expanded help scrolls into view")
	check(map._side.get_global_rect().intersects(map._help_label.get_global_rect()), "help appears in sidebar")
	var touch := text_of(map._columns).to_lower()
	check(touch.contains("tap") and touch.contains("drag") and touch.contains("swipe"),"touch guidance present")
	check(not touch.contains("keyboard") and not touch.contains("mouse") and not touch.contains("wheel"),"touch excludes desktop instructions")
	check(touch.contains("find the hearth"),"objective retained")
	var old_help_label: Label = map._help_label
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = false
	map._input(pad)
	check(text_of(map._columns).contains("Bumpers"),"controller switches guidance")
	check(map._help_label == old_help_label,"input mode switch preserves existing controls")
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	map._input(key)
	check(text_of(map._columns).contains("Page Up"),"keyboard switches guidance")
	var hide_key := InputEventKey.new()
	hide_key.keycode = KEY_H
	hide_key.pressed = true
	map._input(hide_key)
	check(not map._help_open and not text_of(map._columns).contains("Page Up"),"keyboard H closes help")
	var show_pad := InputEventJoypadButton.new()
	show_pad.button_index = JOY_BUTTON_START
	show_pad.pressed = true
	map._input(show_pad)
	check(map._help_open and text_of(map._columns).contains("Bumpers"),"gamepad Start opens help")
	# Sidebar rows must pass drags to the scrolling parent on touch devices.
	map._set_input_mode("touch")
	for child: Node in map._columns.get_children():
		if child is Button:
			check(child.mouse_filter == Control.MOUSE_FILTER_PASS, "sidebar buttons pass touch drag")
		if child is GridContainer:
			for legend: Node in child.get_children():
				check(legend.mouse_filter == Control.MOUSE_FILTER_PASS, "legend passes touch drag")
	map.queue_free()
	await process_frame
	print("Map help checks %d failures %d" % [checks,errors])
	quit(0 if errors == 0 else 1)
