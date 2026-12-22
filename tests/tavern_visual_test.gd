extends SceneTree
## Rendered, disposable fixture. Food, gold and position are provisioned for
## coverage. Tavern actions use the production service implementation.
## ./godot --audio-driver Dummy --position -4500,-4000 --fixed-fps 60 --script res://tests/tavern_visual_test.gd
const Game = preload("res://main.gd")
const Tavern = preload("res://community/tavern.gd")
const Grid = preload("res://view/grid.gd")
var output := ""
var app := Game.new()
var checks := 0
var failures := 0
var folder := ""

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TAVERN VISUAL FAIL ", description)

func idle(frames: int = 6) -> void:
	for i in frames:
		await process_frame

func act(cmd: String, item: String = "") -> void:
	var id := "bar:%d:%s:%s" % [app.s.social.inn.rev,cmd,item]
	Tavern.act(app.s,PackedStringArray(id.split(":")))

func capture(name: String) -> void:
	await idle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output + name + ".png") == OK, "capture " + name)

func entries() -> Dictionary:
	var out := {}
	for entry: Grid.Entry in app.field._visible_rows:
		if entry.id.begins_with("patron"):
			out[entry.id] = entry.cell
	return out

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		printerr("TAVERN VISUAL requires a renderer and dummy audio")
		app.free()
		quit(2)
		return
	output = "res://evidence/tavern-visual-%s-%s/" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("TAVERN VISUAL cannot create a unique evidence directory")
		app.free()
		quit(2)
		return
	print("TAVERN VISUAL evidence=", ProjectSettings.globalize_path(output))
	app.testing = true
	root.add_child(app)
	await idle()
	folder = app.archive._directory
	if not folder.begins_with("user://test_") or DirAccess.dir_exists_absolute(folder):
		printerr("TAVERN VISUAL test folder is not isolated")
		app.free()
		quit(2)
		return
	app.session.begin(2,123456,0)
	app._activate()
	app.session.enter("tavern")
	app.s.pos = Vector2.ZERO
	app.s.gold = 100
	app.s.bag["stew"] = 4
	for i in 4:
		act("list","stew")
	act("seat")
	act("seat")
	await capture("two-guests")
	var seats := entries()
	check(seats.size() == 2 and seats.values().has(Vector2i(-3,2)) and seats.values().has(Vector2i(3,2)), "two unique visible table entries")
	app._open("social:tavern")
	await capture("two-service")
	check(app.folio.visible and app.folio.rows.size() > 0, "two guest service panel")
	app._resume()
	# Staff cannot be hired mid-order. Set up a fresh shift using the same
	# service actions so the third seat is present in a real populated inn.
	app.s.social.inn = Tavern.initial()
	app.s.bag["stew"] = 4
	act("server")
	for i in 4:
		act("list","stew")
	for i in 3:
		act("seat")
	await capture("three-guests")
	seats = entries()
	check(seats.size() == 3 and seats.values().has(Vector2i(-3,2)) and seats.values().has(Vector2i(3,2)) and seats.values().has(Vector2i(5,2)), "three unique visible table entries")
	app._open("social:tavern")
	await capture("three-service")
	check(app.folio.visible and app.folio.rows.size() > 1, "three guest service panel")
	app._resume()
	app.controls.text_scale = 2.0
	app._open("social:tavern")
	await capture("three-service-200")
	check(app.folio.visible and app.folio.rows.size() > 1, "service panel at 200 percent")
	var event := InputEventKey.new()
	event.keycode = KEY_DOWN
	event.physical_keycode = KEY_DOWN
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await idle()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await capture("three-service-200-scrolled")
	check(root.gui_get_focus_owner() == app.folio.rows[1], "keyboard moves to second guest at 200 percent")
	check(app.folio.scroll.get_global_rect().has_point(app.folio.rows[1].get_global_rect().get_center()), "second guest scrolls into view")
	app._resume()
	act("attend","1")
	await capture("three-switched")
	check(entries() == seats, "service selection keeps guests at the same positions")
	app.music.mix(0,0,0,0)
	app.queue_free()
	await process_frame
	for suffix: String in ["/2.0.edilas","/2.1.edilas",".cfg"]:
		if FileAccess.file_exists(folder + suffix):
			DirAccess.remove_absolute(folder + suffix)
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	OS.delay_msec(350)
	print("TAVERN VISUAL checks=",checks," failures=",failures, " rendered=true")
	quit(int(failures != 0))
