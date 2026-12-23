extends SceneTree
## All state in memory. Optional -- --capture writes a representative frame
## for each of five encounters into the isolated runner's evidence directory.
const Arena = preload("res://arena/arena.gd")
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Stage = preload("res://pilgrimage3d/arena_view.gd")
var _arena := Arena.new()
var _canvas := Node2D.new()
var _s := State.new()
var _checks := 0
var _failures := 0
var _capture := false
var _active := false

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL arena presentation ",label)

func _paint() -> void:
	if _active:
		_arena.draw(_canvas,_s,root.get_visible_rect().size,null,false)

func _present(quiet: bool = false) -> void:
	_arena.present_3d(_canvas,_s,root.get_visible_rect().size,quiet)
	_canvas.queue_redraw()

func _snap(id: String) -> void:
	if not _capture:
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	_expect(root.get_texture().get_image().save_png("res://evidence/arena-"+id+".png")==OK,"capture "+id)

func _spar() -> void:
	_s.place = "marcus"
	_arena.enter(_s,"marcus")
	_s.hp = 100
	_s.stamina = 100
	var hits := 0
	var parry := false
	var frames := 0
	for i: int in 235:
		var a := _s.arena
		var direction := Vector2.RIGHT if a.bx-a.x>37 else Vector2.ZERO
		var action := {"move":direction,"guard":a.state=="tell" and a.until<0.06,"attack":i>185}
		_arena.tick(_s,1.0/60,action)
		_present()
		var room := _arena._volume as Stage
		_expect(is_equal_approx(room.hero.position.x,a.x/Stage.UNIT),"stride and body agree")
		_expect(is_equal_approx(room.foe.position.x,a.bx/Stage.UNIT),"foe and body agree")
		_expect(room.hero.position.distance_to(room.foe.position)>0.7,"distinct silhouettes")
		if room.camera.is_inside_tree():
			for actor: Node3D in [room.hero,room.foe]:
				var fraction := room.camera.unproject_position(actor.position+Vector3.UP)/Vector2(room.size)
				_expect(Rect2(0.04,0.10,0.92,0.80).has_point(fraction),"framing "+str(fraction))
		if a.counter>0.0:
			parry = true
		hits = maxi(hits,a.attack_count)
		frames += 1
		if i%5==0:
			await process_frame
	_expect(hits>0 and parry,"real combat tick with parry and contact")
	print("Arena replay ",frames," ticks, ",hits," hits. Parry ",parry)

func _run() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	if _capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence"))
	root.add_child(_canvas)
	_canvas.draw.connect(_paint)
	_s.mode = "arena"
	_s.bag = {"sword":1,"axe":1,"bow":1}
	_s.weapon = "sword"
	_s.flags.appearance = {"hood":0,"cloak":0}
	_s.mark = {"mastery":{"sword":1}}
	_s.battle = {"imprint_cd":0.0}
	_expect(Stage.point(Vector2(22,283))==Vector3(1,0,0),"ground projection")
	_expect(Stage.point(Vector2(22,239))==Vector3(1,2,0),"jump projection")
	for id: String in Patterns.FOES:
		_s.place = id
		_arena.enter(_s,id)
		var a := _s.arena
		a.x = 342.0
		a.bx = 436.0 if a.duel else 453.0
		_active = true
		_present()
		var room := _arena._volume as Stage
		_expect(room and room.encounter==id,"correct encounter "+id)
		_expect(room.hero and room.foe and room.camera.is_current(),"actor rig and camera "+id)
		for step in Patterns.SCORES[id].size():
			a.phase = step+1
			for move: String in Patterns.SCORES[id][step]:
				a.move = move
				a.span = 1.0
				a.until = 0.25
				Patterns.aim(a)
				for mode: String in ["tell","strike"]:
					a.state = mode
					a.time += 0.04
					var before := a.duplicate(true)
					_present(step==1)
					_expect(before==a, "presentation has no gameplay mutation "+id+" "+move)
					if mode=="tell" and step==0 and move==Patterns.SCORES[id][step][0] and id in ["marcus","slime","harvest","source","kraken"]:
						await _snap(id)
		for action: String in ["attack","heavy","guard","dodge","hurt","jump","death"]:
			a.time += 0.05
			a.state = "death" if action=="death" else "rest"
			a.guard = action=="guard"
			a.dash = 0.13 if action=="dodge" else 0.0
			a.hurt = 0.11 if action=="hurt" else 0.0
			a.grounded = action!="jump"
			a.action = action if action in ["attack","heavy"] else ""
			a.t_action = 0.09
			a.windup = 0.09
			a.struck = true
			a.duration = 0.33
			a.range = 55.0
			a.x = 395.0
			a.bx = 435.0
			a.hit = 0.28 if a.action else 0.0
			a.hit_text = "13"
			_expect(is_equal_approx(Stage.attack_phase(a),0.55),"impact synchronization")
			_present()
			if id=="marcus" and action=="attack":
				await _snap("contact")
		await process_frame
	await _spar()
	_active = false
	_canvas.hide()
	await process_frame
	await process_frame
	_expect(not is_instance_valid(_arena._volume),"hidden arena frees render surface")
	_canvas.queue_free()
	await process_frame
	print("ARENA3D ",_checks," checks, ",_failures," failures")
	quit(1 if _failures else 0)
