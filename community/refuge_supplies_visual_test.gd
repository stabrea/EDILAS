extends SceneTree
## Rendered isolated fixture with a crowded refuge menu, large type and keys.
const Game = preload("res://main.gd")
const Refuges = preload("res://community/refuges.gd")
var app := Game.new()
var checks := 0
var failures := 0
var output := ""

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("REFUGE VISUAL FAIL ", message)

func idle(frames: int = 5) -> void:
	for i in frames:
		await process_frame

func capture(name: String) -> void:
	await idle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output + name + ".png") == OK,"capture " + name)

func tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await idle(2)
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await idle(2)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		printerr("REFUGE VISUAL requires a renderer and dummy audio")
		app.free()
		quit(2)
		return
	output = "res://evidence/refuge-visual-%s-%s/" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		app.free()
		quit(2)
		return
	print("REFUGE VISUAL evidence=",ProjectSettings.globalize_path(output))
	app.testing = true
	root.add_child(app)
	await idle()
	app.session.begin(2,123456,1)
	app._activate()
	var s = app.s
	var at := Vector2i(40,12)
	s.pos = Vector2(at)
	s.blocks[at] = ["flag"]
	s.blocks[at + Vector2i(1,0)] = ["bed","bed","stove","workbench","wall","floor","floor","floor","floor","floor"]
	s.social.sites[at] = Refuges._site()
	s.social.sites[at].workers = {"Rowan":"wood", "Dara":""}
	s.social.sites[at].wounded = s.day + 2
	s.social.sites[at].goods = {"wood":1}
	s.bag["wood"] = 5
	s.bag["ore"] = 5
	s.bag["carrot"] = 5
	s.bag["herb"] = 2
	s.bag["tonic"] = 1
	app.controls.text_scale = 2.0
	app._open("social:site:0")
	await capture("initial-200")
	check(app.folio.visible and app.folio.rows.size() > 9,"crowded menu created")
	var deposit := -1
	for i: int in app.folio.rows.size():
		if str(app.folio.rows[i].get_meta("id")).contains(":deposit:wood:5"):
			deposit = i
	check(deposit >= 0,"five wood deposit rendered")
	if deposit >= 0:
		for i in deposit:
			await tap(KEY_DOWN)
		await tap(KEY_ENTER)
		check(s.social.sites[at].goods.get("wood",0) == 6 and not s.bag.has("wood"),"keyboard deposits exactly five wood")
	app._resume()
	app._open("social:site:0")
	await idle()
	var target := -1
	for i: int in app.folio.rows.size():
		if str(app.folio.rows[i].get_meta("id")).contains(":treat:"):
			target = i
	check(target >= 0,"treatment rendered as a button")
	if target >= 0:
		for i in target:
			await tap(KEY_DOWN)
		await capture("treatment-200")
		check(root.gui_get_focus_owner() == app.folio.rows[target],"keyboard reaches treatment")
		check(app.folio.scroll.get_global_rect().has_point(app.folio.rows[target].get_global_rect().get_center()),"treatment scrolled into view")
		await tap(KEY_ENTER)
		check(s.social.sites[at].wounded == s.day + 1 and not s.bag.has("tonic") and not s.bag.has("herb"),"keyboard pays exact remedy")
	app.music.mix(0,0,0,0)
	app.queue_free()
	await process_frame
	OS.delay_msec(350)
	print("REFUGE VISUAL checks=",checks," failures=",failures," rendered=true")
	quit(int(failures != 0))
