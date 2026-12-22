extends SceneTree
## Tests the real session floor transition and transient HUD queue in isolation.
const Game = preload("res://main.gd")
const HINT := "The seal opens. Find the stairs."
var g := Game.new()
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL stale hint: ",label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	g.testing = true
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.session.begin(1,1927,0)
	g._activate()
	g.session.move_to("dungeon","dungeon0",0,1)
	g._render(0.0)
	var s = g.s
	var p = g.session.puzzle
	var shrine: Dictionary = g.session.world.lookup("shrine")
	check(not shrine.is_empty(),"floor has shrine")
	s.pos = Vector2(shrine.p)
	for i: int in 12:
		if p.solved(s):
			break
		p.act(s,"guide")
	check(p.solved(s) and s.messages.has(HINT),"actual puzzle completion emits hint")
	g._render(0.0)
	check(g.hud._text.text == HINT and g.hud._text.visible,"success message visible on floor one")
	g.hud.toast("Unrelated notice")
	s.notify("Pending unrelated notice")
	g.session.stairs()
	g._render(0.0)
	check(s.floor_no == 2,"actual stairs entered floor two")
	check(not g.hud._text.visible or g.hud._text.text != HINT,"old visible hint cleared")
	check(HINT not in g.hud._queue and HINT not in s.messages,"old pending hint cleared")
	check(g.hud._queue.has("Unrelated notice") or g.hud._text.text == "Unrelated notice","unrelated HUD notice preserved")
	check(g.hud._queue.has("Pending unrelated notice") or g.hud._text.text == "Pending unrelated notice","unrelated pending notice preserved")
	# A denied stair interaction must not clear the active floor's hint.
	g.hud._queue.clear()
	g.hud._toast_left = 0.0
	s.notify(HINT)
	g._render(0.0)
	g.session.stairs()
	g._render(0.0)
	check(s.floor_no == 2 and g.hud._text.visible and g.hud._text.text == HINT,"denied stairs preserve current hint")
	g._render(6.0)
	check(not g.hud._text.visible or g.hud._text.text != HINT,"hint expires naturally")
	# A queued hint must also be dropped on exit, without removing others.
	g.hud._toast_left = 4.0
	g.hud._text.text = "Other active notice"
	g.hud.toast(HINT)
	g.session.leave()
	g._render(0.0)
	check(HINT not in g.hud._queue,"queued floor hint cleared on exit")
	check(g.hud._text.text == "Other active notice" and g.hud._text.visible,"other active notice preserved")
	var folder: String = g.archive._directory
	g.music.shutdown()
	await create_timer(0.3).timeout
	g.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	if DirAccess.dir_exists_absolute(folder):
		for f: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(f))
		DirAccess.remove_absolute(folder)
	print("STALE HINT ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
