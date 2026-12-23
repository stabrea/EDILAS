extends SceneTree
## Exercises two local inputs and the actual combat and rendering paths, in memory.
const Couch = preload("res://multiplayer/couch.gd")
const State = preload("res://core/state.gd")
const Session = preload("res://core/session.gd")
const Controls = preload("res://ui/controls.gd")
const Field = preload("res://view/field.gd")
const Encounters = preload("res://combat/encounters.gd")
const Space = preload("res://combat/space.gd")
var lead := Controls.new()
var couch := Couch.new()
var game := Session.new()
var field := Field.new()
var checks := 0
var failures := 0
var s: State
var wall := false

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL lantern ",message)

func key(code: Key, down: bool, paused: bool = false) -> bool:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	return couch.input(e,paused)

func axis(which: JoyAxis, amount: float) -> bool:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = amount
	e.device = 0
	return couch.input(e,false)

func ticks(count: int) -> void:
	for i: int in count:
		s.elapsed += 1.0/60
		couch.step(s,field,1.0/60)

func click(code: Key) -> void:
	key(code,true)
	key(code,false)

func blocked(point: Vector2i) -> bool:
	return wall and point.x==1

func run() -> void:
	lead.bind()
	lead.keys.attack = KEY_COMMA
	game.begin(1,1927,1)
	s=game.s
	couch.toggle(s,lead)
	expect(not couch.enabled,"never intercept an occupied binding")
	lead.keys.attack = KEY_F
	lead.bind()
	root.add_child(field)
	field.use_3d=true
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.refresh(s,{},"",Vector2i.ZERO,true,false)
	var before := var_to_bytes([s.pos,s.hp,s.gold,s.elapsed,s.mark,s.battle,s.flags,s.bag,s.companion])
	couch.toggle(s,lead)
	couch.draw(s,field,false)
	await process_frame
	expect(couch.enabled and is_instance_valid(couch._avatar) and couch._avatar.visible,"ally equipped")
	expect(var_to_bytes([s.pos,s.hp,s.gold,s.elapsed,s.mark,s.battle,s.flags,s.bag,s.companion])==before,"toggling and drawing do not rewrite progression")
	expect(couch._avatar.find_children("*","MeshInstance3D",true,false).size()<=6,"small rig")
	if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://evidence/lantern.png")
	expect(key(KEY_RIGHT,true),"P2 captured")
	expect(lead.motion()==Vector2.ZERO,"P2 arrows do not move P1")
	var p := couch.pos
	ticks(6)
	expect(couch.pos.distance_to(p)>0.18 and s.pos==Vector2.ZERO,"independent movement")
	expect(not key(KEY_A,true) and lead.motion().x<0,"P1 can steer at the same time")
	key(KEY_A,false)
	key(KEY_RIGHT,false)
	expect(not axis(JOY_AXIS_LEFT_X,1.0),"P1 left stick")
	expect(axis(JOY_AXIS_RIGHT_X,0.9) and couch._axis.x>0.85,"P2 right stick")
	expect(axis(JOY_AXIS_TRIGGER_LEFT,1.0) and couch._heal,"trigger heal")
	expect(axis(JOY_AXIS_TRIGGER_RIGHT,1.0) and couch._tap,"trigger cast")
	couch.release()
	expect(couch._axis.is_zero_approx() and not couch._heal and not couch._tap,"release on focus loss")
	p=couch.pos
	expect(key(KEY_LEFT,true,true),"paused arrow captured")
	key(KEY_LEFT,false,true)
	ticks(10)
	expect(couch.pos.is_equal_approx(p),"menu consumes stale motion")
	lead.bind()
	couch.refresh()
	key(KEY_RIGHT,true)
	expect(lead.motion()==Vector2.ZERO,"settings cannot restore arrow bleed")
	ticks(120)
	expect(couch.pos.distance_to(s.pos)<=3.5 and Space.fits(s,couch.pos,true),"tether keeps the ally near")
	key(KEY_RIGHT,false)
	var deferred := game.world.lookup("well")
	expect(not deferred.is_empty(),"test world has landmarks")
	game.move_to("dungeon","dungeon0",0,1)
	ticks(1)
	expect(couch.pos.distance_to(s.pos)<=1.4 and Space.fits(s,couch.pos,true),"through a real doorway")
	# Controlled lane for deterministic support, impact and collision.
	s.pos=Vector2.ZERO
	s.block_fn=blocked
	couch.pos=Vector2.ZERO
	s.battle.mobs.clear()
	wall=true
	key(KEY_RIGHT,true)
	key(KEY_DOWN,true)
	ticks(55)
	expect(couch.pos.x<0.28 and Space.fits(s,couch.pos,true),"closed wall")
	key(KEY_RIGHT,false)
	key(KEY_DOWN,false)
	couch.pos=Vector2.ZERO
	var mob := Encounters.create(s,"dungeon0/1/0/0/2/0",Vector2(2,0),0,"Green Slime")
	s.battle.mobs.append(mob)
	mob.active=true
	var health := float(mob.hp)
	click(KEY_COMMA)
	ticks(20)
	expect(mob.hp==health and couch._wind==0,"no wall penetration")
	wall=false
	mob.active=false
	click(KEY_COMMA)
	ticks(20)
	expect(mob.hp==health and couch._wind==0,"no pulling hidden or idle targets")
	mob.active=true
	click(KEY_COMMA)
	ticks(10)
	expect(couch._wind>0 and mob.hp==health,"visible charge, no instant damage")
	wall=true
	ticks(10)
	expect(mob.hp==health,"cover breaks the cast")
	wall=false
	ticks(60)
	click(KEY_COMMA)
	ticks(20)
	expect(mob.hp==health-5 and mob.hurt>0,"one landed hit")
	click(KEY_COMMA)
	ticks(20)
	expect(mob.hp==health-5 and couch._wind==0,"no burst through cooldown")
	ticks(60)
	mob.hp=2.0
	var prior := int(s.battle.kills)
	click(KEY_COMMA)
	ticks(20)
	Encounters.tick(s,1.0/60)
	expect(s.battle.kills==prior+1 and s.battle.mobs.is_empty(),"normal combat awards the kill")
	var gold := s.gold
	Encounters.tick(s,1.0/60)
	expect(s.gold==gold,"no doubled reward")
	s.hp=50
	click(KEY_PERIOD)
	ticks(1)
	expect(s.hp==57,"mend")
	couch.stop()
	couch.toggle(s,lead)
	click(KEY_PERIOD)
	ticks(1)
	expect(s.hp==57,"toggle cannot reset cooldown")
	ticks(730)
	s.hp=s.max_hp-1.0
	click(KEY_PERIOD)
	ticks(1)
	expect(s.hp==s.max_hp,"mend respects cap")
	s.mode="arena"
	s.hp=25
	click(KEY_PERIOD)
	ticks(1)
	couch.draw(s,field,false)
	expect(s.hp==25 and (not is_instance_valid(couch._avatar) or not couch._avatar.visible),"disabled in duels")
	s.mode="field"
	game.begin(2,1927,1)
	couch.step(game.s,field,1.0/60)
	expect(not couch.enabled,"new record starts solo")
	key(KEY_RIGHT,true)
	expect(lead.motion().x>0.9,"P1 arrow restored")
	key(KEY_RIGHT,false)
	expect(lead.neutral(),"no stuck keys")
	couch.stop()
	field.queue_free()
	await process_frame
	await _integrated()
	print("Lantern co-op ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _integrated() -> void:
	var app := preload("res://main.gd").new()
	app.testing = true
	root.add_child(app)
	await process_frame
	if not app.archive._directory.begins_with("user://test_%d_"%OS.get_process_id()):
		printerr("FAIL expected disposable session")
		quit(1)
		return
	app.field.use_3d = true
	app.controls.master = 0.0
	app.session.begin(1,1927,1)
	app._activate()
	app.set_physics_process(false)
	app.set_process(false)
	app._open("root:pause")
	await process_frame
	var links: Array = app.folio.rows.filter(func(b: Button) -> bool: return b.get_meta("id","")=="local_ally")
	expect(links.size()==1,"pause offers one local player")
	if links.size()==1:
		links[0].pressed.emit()
		app._render(0.016)
		expect(app.stack.is_empty() and app.couch.enabled and app.couch._avatar.visible,"launch through pause row")
		var home := app.s.pos
		var companion := app.couch.pos
		key(KEY_RIGHT,true)
		for i in 8:
			app._physics_process(1.0/60)
		expect(app.s.pos.is_equal_approx(home) and app.couch.pos.distance_to(companion)>0.1,"P2 moves alone through input pipeline")
		key(KEY_RIGHT,false)
		app.s.hp=74
		click(KEY_PERIOD)
		app._physics_process(1.0/60)
		expect(app.s.hp==81.0,"P2 mend through input pipeline")
		key(KEY_LEFT,true)
		app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		expect(app.couch._keys.is_empty(),"focus loss releases P2")
		key(KEY_LEFT,false)
		app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		app._open("root:pause")
		await process_frame
		var focus := root.gui_get_focus_owner()
		click(KEY_DOWN)
		await process_frame
		expect(root.gui_get_focus_owner()==focus and app.stack==["root:pause"],"P2 cannot navigate menus")
		app._select("local_ally")
		expect(not app.couch.enabled and app.stack.is_empty() and not app.archive.occupied(1),"disable without autosaving")
		app._open("root:pause")
		app._select("local_ally")
		app._title()
		expect(not app.couch.enabled,"title releases controls")
	await app.music.shutdown()
	app.queue_free()
	await process_frame
