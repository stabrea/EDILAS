extends SceneTree
## Isolated rendered fixture. Position, carrot, berry and one wild seasoning
## are provided to reach the real kitchen and regional table interactions.
## ./godot --audio-driver Dummy --position -4500,-4000 --fixed-fps 60 --script res://tests/regional_meals_visual_test.gd
const Game = preload("res://main.gd")
var app := Game.new()
var folder := ""
var output := ""
var checks := 0
var failures := 0

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		printerr("MEAL VISUAL FAIL ",label," stack=",app.stack)
	return value

func idle(n: int = 6) -> void:
	for i in n:
		await process_frame

func tap(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await idle(2)
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await idle()

func capture(name: String) -> void:
	await idle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output + name + ".png") == OK,"capture " + name)

func find(pattern: String) -> int:
	for i in app.folio.rows.size():
		if str(app.folio.rows[i].get_meta("id")).match(pattern):
			return i
	return -1

func pick(pattern: String) -> void:
	var i := find(pattern)
	if not check(i >= 0 and i < 9,"keyboard choice " + pattern):
		return
	await tap(KEY_1 + i)

func visible_row(i: int) -> void:
	app.folio.scroll.ensure_control_visible(app.folio.rows[i])
	await idle()
	check(app.folio.scroll.get_global_rect().has_point(app.folio.rows[i].get_global_rect().get_center()),"row scrolled into view")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		app.free()
		quit(2)
		return
	output = "res://evidence/regional-meals-visual-%s-%s/" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		app.free()
		quit(2)
		return
	print("MEAL VISUAL evidence=",ProjectSettings.globalize_path(output))
	app.testing = true
	root.add_child(app)
	await idle()
	folder = app.archive._directory
	if not check(folder.begins_with("user://test_") and not DirAccess.dir_exists_absolute(folder),"isolated save folder"):
		app.free()
		quit(2)
		return
	app.session.begin(2,123456,0)
	app._activate()
	app.session.enter("tavern")
	app.s.pos = Vector2(4,-2)
	check(app.s.trade({}, {"carrot":1,"berry":1}),"provision raw ingredients")
	app.session.modules.kitchen.forage(app.s,0)
	app._open("craft:recipes:stove")
	await idle()
	var table_index := find("go:kitchen:table")
	check(table_index >= 0,"tasting table on stove menu")
	if table_index >= 0:
		await visible_row(table_index)
		# The link may be beyond the nine numeric shortcuts.
		app.folio.rows[table_index].grab_focus()
		await tap(KEY_ENTER)
	check(app.stack.back()=="kitchen:table","open tasting table via focused Enter")
	await pick("begin:0:*")
	for move: int in [0,2,1]:
		await pick("move:%d:*" % move)
	await capture("cooking-before-plate")
	await pick("plate:*")
	check(app.s.count("root_glaze@2")==1,"cooked gold root glaze through menu")
	check(app.s.flags.kitchen.jars[0]==0,"seasoning consumed")
	app._resume()
	app.s.pos = Vector2.ZERO
	app._open("social:tavern")
	await idle()
	var entry := find("page:pennants")
	if check(entry >= 0,"signature dish entry in tavern"):
		check(app.folio.rows[entry].accessibility_description.contains("Regional table choices once per dish"),"entry advertises regional table")
		await visible_row(entry)
		await capture("tavern-entry")
		app.folio.rows[entry].grab_focus()
		await tap(KEY_ENTER)
	check(app.stack.back()=="social:pennants","entered signature dishes via Enter")
	await capture("standard-intro")
	var share := find("bar:*:supper:root_glaze@2")
	var pack := find("bar:*:travel:root_glaze@2")
	if check(share>=0 and pack>=0,"both choices offered"):
		check(app.folio.rows[share].accessibility_name == "Share Gold Root Glaze" and app.folio.rows[share].accessibility_description.contains("Give 1 Gold Root Glaze") and app.folio.rows[share].accessibility_description.contains("+5 renown"),"share name cost reward")
		check(app.folio.rows[pack].accessibility_name == "Pack Gold Root Glaze" and app.folio.rows[pack].accessibility_description.contains("Give 1 Gold Root Glaze") and app.folio.rows[pack].accessibility_description.contains("2 poultices"),"pack name cost reward")
		await visible_row(pack)
		await capture("standard-choices")
	app.controls.text_scale = 2.0
	app._show()
	await capture("large-intro")
	share = find("bar:*:supper:root_glaze@2")
	pack = find("bar:*:travel:root_glaze@2")
	if check(share>=0 and pack>=0,"large text choices offered"):
		await visible_row(share)
		await capture("large-share")
		app.folio.rows[share].grab_focus()
		await tap(KEY_DOWN)
		check(root.gui_get_focus_owner()==app.folio.rows[pack],"keyboard moves from share to pack")
		check(app.folio.scroll.get_global_rect().has_point(app.folio.rows[pack].get_global_rect().get_center()),"focused choice scrolls into view")
		await capture("large-pack")
		var prior := app.s.count("poultice")
		await tap(KEY_ENTER)
		check(app.s.count("root_glaze@2")==0 and app.s.count("poultice")==prior+2,"keyboard selects pack with exact exchange")
		check(app.s.social.inn.regional_meals.root_glaze.choice=="travel","regional choice recorded")
		await capture("large-selected")
	app.music.mix(0,0,0,0)
	app.queue_free()
	await process_frame
	for suffix: String in ["/2.0.edilas","/2.1.edilas",".cfg"]:
		if FileAccess.file_exists(folder + suffix):
			DirAccess.remove_absolute(folder + suffix)
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	OS.delay_msec(350)
	print("MEAL VISUAL checks=",checks," failures=",failures," rendered=true")
	quit(int(failures != 0))
