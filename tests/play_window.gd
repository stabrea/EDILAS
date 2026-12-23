extends SceneTree
## Native, isolated, rendered integration. Events target the viewport, never the OS.
## ./godot --audio-driver Dummy --position -4500,-4000 --fixed-fps 60 --script res://tests/play_window.gd
const Game = preload("res://main.gd")
var g := Game.new()
var folder := ""
var tests := 0
var failures := 0
var snapshots := false
var hud_scale := 1.0
var base := "res://evidence/"

func _initialize() -> void:
	snapshots = DisplayServer.get_name() != "headless"
	_journey.call_deferred()

func _check(ok: bool, detail: String) -> bool:
	tests += 1
	if not ok:
		failures += 1
		printerr("FAIL ",detail," pane=",g.stack," loc=",g.s.pos if g.s else "title")
	return ok

func idle(n: int = 4) -> void:
	for i in n:
		await process_frame

func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: int) -> void:
	key(code,true)
	await idle(2)
	key(code,false)
	await idle()

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	await idle(1)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await idle()

func snap(id: String) -> void:
	await idle()
	if snapshots:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(base+id+".png") == OK,"capture " + id)

func _click_id(id: String) -> bool:
	for b: Button in g.folio.rows:
		if b.get_meta("id") == id:
			g.folio.scroll.ensure_control_visible(b)
			await idle(3)
			_check(g.folio.scroll.get_global_rect().has_point(b.get_global_rect().get_center()),"hit rect "+id)
			await click(b.get_global_rect().get_center())
			return true
	return _check(false,"No "+id)

func _journey() -> void:
	g.testing = true
	root.add_child(g)
	await idle(8)
	folder = g.archive._directory
	if not _check(folder.begins_with("user://test_") and not DirAccess.dir_exists_absolute(folder),"isolated storage"):
		quit(1)
		return
	await snap("title")
	await click(g.hud._menu.get_child(0).get_global_rect().get_center())
	if not _check(g.stack == ["root:new"],"pointer on title"):
		await _end()
		return
	await _click_id("slot:2")
	if not _check(is_instance_valid(g.creator) and g.creator.visible,"3D pilgrim creator"):
		await _end()
		return
	await snap("creator")
	for button: Button in g.creator.get("rows"):
		if button.get_meta("id") == "begin:1":
			await click(button.get_global_rect().get_center())
			break
	if not _check(g.s and g.s.slot==2,"second record"):
		await _end()
		return
	await snap("rescue")
	var restored := g.archive.read_slot(2)
	_check(restored != null and restored.flags.get("resume_story","")=="intro","resumable opening")
	await tap(KEY_1)
	await snap("haven")
	_check(g.s.level==1 and g.s.xp==0 and not g.paused(),"no automatic XP")
	await click(g.field.project(Vector2(g.session.world.lookup("marcus").p))-Vector2(0,30))
	_check(g.stack == ["social:npc:marcus"],"pointer conversation")
	await snap("marcus")
	await tap(KEY_ESCAPE)
	await tap(KEY_M)
	await snap("map")
	_check(g.atlas.visible and not g.hud.visible,"map owns screen")
	await tap(KEY_M)
	await tap(KEY_B)
	await _click_id("do:build:floor")
	_check(g.build == "floor","build cursor")
	var good := Vector2i.MAX
	for y: int in range(-5,6):
		for x: int in range(-5,6):
			var p := Vector2i(x,y)
			if g.session.craft.can_place(g.s,p,"floor")=="" and g.field.project(Vector2(p)).y < 500 and g.field.project(Vector2(p)).y > 200 and absf(g.field.project(Vector2(p)).x - 640) > 96:
				good = p
				break
		if good != Vector2i.MAX:
			break
	if _check(good!=Vector2i.MAX,"reachable legal site"):
		await click(g.field.project(Vector2(good)))
		_check(g.s.blocks.get(good,[])==["floor"],"actual pointer placement")
		await snap("construction")
	await tap(KEY_ESCAPE)
	await tap(KEY_I)
	_check(g.stack==["craft:bag"],"inventory")
	await snap("pack")
	await tap(KEY_ESCAPE)
	var start := g.s.pos
	key(KEY_D,true)
	await idle(25)
	await tap(KEY_ESCAPE)
	var place := g.s.pos
	var stamp := g.s.elapsed
	await idle(40)
	_check(g.s.pos==place and g.s.elapsed==stamp and place.distance_to(start)>0.4,"movement pauses with held key")
	await _click_id("close")
	await idle(16)
	_check(g.s.pos==place,"held movement cannot leak")
	key(KEY_D,false)
	await idle()
	await tap(KEY_ESCAPE)
	await _click_id("save")
	_check(g.folio.footer.text.contains("saved and checked"),"verified save receipt")
	await snap("save")
	_check(not g.archive.occupied(1) and not g.archive.occupied(3),"neighbor slots")
	restored = g.archive.read_slot(2)
	_check(restored and restored.pos==place and restored.blocks==g.s.blocks,"readback position and construction")
	await _click_id("page:settings")
	for n in 3:
		await tap(KEY_RIGHT)
	_check(g.controls.text_scale==2.0,"double text")
	await snap("text-200")
	await tap(KEY_ESCAPE)
	await _click_id("page:quit")
	await _click_id("save_quit")
	if _check(g.s==null and g.hud._title,"back at title"):
		await tap(KEY_ENTER)
		_check(g.s and g.s.pos==place and g.s.blocks==restored.blocks and not g.paused(),"Continue at held position")
	if g.s:
		await snap("resumed")
		await tap(KEY_P)
		await snap("mark-200")
		await tap(KEY_ESCAPE)
		await tap(KEY_J)
		await snap("journal-200")
	await _end()

func _end() -> void:
	g.music.mix(0,0,0,0)
	g.queue_free()
	await process_frame
	for suffix: String in ["/2.0.edilas","/2.1.edilas",".cfg"]:
		if FileAccess.file_exists(folder + suffix):
			DirAccess.remove_absolute(folder + suffix)
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	var stop := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<stop:
		OS.delay_msec(8)
		await process_frame
	print("Native window event journey   ",tests," checks   ",failures," failures   rendered=",snapshots)
	quit(1 if failures else 0)
