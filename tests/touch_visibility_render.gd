extends SceneTree
## Staged view-only fixture; no real user saves or combat claims.
const Game = preload("res://main.gd")
const Encounters = preload("res://combat/encounters.gd")
var app := Game.new()
var out := ""
var failures := 0
func _initialize() -> void:
	_run.call_deferred()
func settle() -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
func snap(name: String) -> void:
	await settle()
	if root.get_texture().get_image().save_png(out + name + ".png") != OK:
		failures += 1
func _run() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() != "Dummy":
		printerr("Requires display and Dummy audio")
		app.free()
		quit(1)
		return
	out = "res://evidence/touch-visibility-render-%s-%s/" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(out)
	app.testing = true
	app.touch_platform = true
	root.add_child(app)
	await settle()
	app.session.begin(1, 1927, 0)
	app._activate()
	app.set_physics_process(false)
	app.touch.set_process(false)
	app.s.pos = Vector2(15,12)
	for spec: Array in [["phone",Vector2i(640,320),false],["compact",Vector2i(320,240),true]]:
		DisplayServer.window_set_size(spec[1])
		await settle()
		app.touch.layout_for(Rect2(Vector2.ZERO,app.touch.size),spec[2])
		app.touch.set_active(true)
		app.field.refresh(app.s,{},"",Vector2i.ZERO,false,false)
		if app.touch.button_rect("draw").has_area():
			await snap(spec[0] + "-explore")
			var draw:=InputEventScreenTouch.new()
			draw.position=app.touch.button_rect("draw").get_center()
			draw.index=43
			for drawing in [true,false]:
				draw.pressed=drawing
				app.touch._input(draw)
				Input.flush_buffered_events()
		if not app.touch.button_rect("attack").has_area():
			failures+=1
			printerr("FAIL Strike hidden on ",spec[0])
			continue
		var target: Vector2 = app.touch.button_rect("attack").get_center()
		var world_pos: Vector2 = app.field.unproject(target)
		app.s.battle.mobs.clear()
		app.s.battle.mobs.append(Encounters.create(app.s,"fixture_enemy",world_pos,0,"Green Slime"))
		app.field.queue_redraw()
		print("FIXTURE ",spec[0]," attack=",target," enemy=",world_pos," projected=",app.field.project(world_pos))
		app.touch._update_fade(3.2)
		await snap(spec[0] + "-idle")
		app.touch.set_high_contrast(true)
		await snap(spec[0] + "-contrast")
		app.touch.set_high_contrast(false)
		var down := InputEventScreenTouch.new()
		down.index = 44
		down.position = app.touch.button_rect("attack").get_center()
		down.pressed = true
		app.touch._input(down)
		await snap(spec[0] + "-held")
		down.pressed = false
		app.touch._input(down)
		for id in ["page","sheathe"]:
			var menu:=InputEventScreenTouch.new()
			menu.position=app.touch.button_rect(id).get_center()
			menu.index=45
			for pressed in [true,false]:
				menu.pressed=pressed
				app.touch._input(menu)
				Input.flush_buffered_events()
			if id=="page":await snap(spec[0] + "-skills")
	app.music.mix(0,0,0,0)
	app.queue_free()
	await process_frame
	OS.delay_msec(350)
	print("TOUCH_VISUAL evidence ", ProjectSettings.globalize_path(out), " failures ",failures)
	quit(int(failures != 0))
