extends SceneTree
## Disposable visual/input fixture. Raid state, resources and damage are staged
## in memory. Victory is not injected, and this is not a combat playthrough.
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
		printerr("RAID VISUAL FAIL ",message)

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

func find_row(fragment: String) -> int:
	for i: int in app.folio.rows.size():
		if str(app.folio.rows[i].get_meta("id")).contains(fragment):
			return i
	return -1

func focus_row(target: int) -> void:
	if target < 0:
		return
	for n in 8:
		var focused := root.gui_get_focus_owner()
		if focused == null or not app.folio.scroll.is_ancestor_of(focused) or app.folio.scroll.get_global_rect().has_point(focused.get_global_rect().get_center()):
			break
		await tap(KEY_ENTER)
	for i in target:
		await tap(KEY_DOWN)
	check(root.gui_get_focus_owner() == app.folio.rows[target],"keyboard reaches target row")
	check(app.folio.scroll.get_global_rect().has_point(app.folio.rows[target].get_global_rect().get_center()),"target row scrolled into view")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		printerr("RAID VISUAL requires a renderer and dummy audio")
		app.free()
		quit(2)
		return
	output = "res://evidence/raid-timed-visual-%s-%s/" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		app.free()
		quit(2)
		return
	print("RAID VISUAL evidence=",ProjectSettings.globalize_path(output))
	app.testing = true
	root.add_child(app)
	await idle()
	app.session.begin(2,123456,1)
	app._activate()
	var s = app.s
	var at := Vector2i(40,12)
	s.pos = Vector2(at)
	s.block_fn = func(_p: Vector2i) -> bool: return false
	s.tile_fn = func(_p: Vector2i) -> Dictionary: return {"region":0,"solid":false,"object":"","protected":false,"ground":"grass"}
	s.day = 7
	s.social.day = 7
	s.blocks[at] = ["flag"]
	s.blocks[at + Vector2i(1,0)] = ["wall"]
	s.social.sites[at] = Refuges._site()
	var site: Dictionary = s.social.sites[at]
	site.raid = 8
	site["raid_waves"] = 3
	# Place ample supplies in the isolated pack to make the repair row available.
	s.bag["wood"] = 12
	s.bag["stone"] = 12
	s.bag["iron"] = 12
	app.controls.text_scale = 2.0
	app._open("social:site:0")
	await capture("warning-200")
	var panel: Dictionary = app.session.social.panel(s,"site:0")
	check(str(panel.body).contains("Wave 1 / 3"),"three-wave warning visible in panel data")
	check(str(panel.body).contains("12 seconds") and str(panel.body).contains("midnight"),"timing and cutoff visible in panel data")
	var intercept := find_row(":intercept:")
	check(intercept >= 0,"intercept row rendered")
	if intercept >= 0:
		await focus_row(intercept)
		await capture("intercept-200")
		await tap(KEY_ENTER)
		var count := 0
		for mob: Dictionary in s.battle.mobs:
			if str(mob.id).begins_with("field/raid/"):
				count += 1
		check(count == 3,"keyboard starts first wave of three raiders")
		await capture("wave-started")
	# Stage infrastructure damage to inspect repair without simulating combat.
	site["damage"] = 1
	app._resume()
	app._open("social:site:0")
	await capture("damaged-200")
	var repair := find_row(":repair")
	check(repair >= 0,"repair row rendered")
	if repair >= 0:
		await focus_row(repair)
		await capture("repair-200")
		var wood_before := int(s.bag.get("wood",0))
		var stone_before := int(s.bag.get("stone",0))
		await tap(KEY_ENTER)
		check(int(site.get("damage",0)) == 0,"keyboard repairs staged damage")
		check(int(s.bag.get("wood",0)) == wood_before - 2 and int(s.bag.get("stone",0)) == stone_before - 2,"repair spends two wood and two stone")
	app.music.mix(0,0,0,0)
	app.queue_free()
	await process_frame
	OS.delay_msec(350)
	print("RAID VISUAL checks=",checks," failures=",failures," rendered=true")
	quit(int(failures != 0))
