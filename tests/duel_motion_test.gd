extends SceneTree
## Sample the joints in Commander Steel's stage without loading a save.
const Arena = preload("res://arena/arena.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Stage = preload("res://pilgrimage3d/arena_view.gd")
const Patterns = preload("res://arena/patterns.gd")
const DT := 1.0/60.0
var arena := Arena.new()
var canvas := Node2D.new()
var s := preload("res://core/state.gd").new()
var room: Stage
var rival: Hero
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<12: printerr("FAIL duel motion ",why," ",s.arena.time)

func sample(reduced := false) -> void:
	var before := s.arena.duplicate(true)
	arena.present_3d(canvas,s,Vector2(1280,720),reduced)
	room = arena._volume as Stage
	rival = room.foe as Hero
	check(before==s.arena,"no simulation mutation")
	for actor: Hero in [room.hero,rival]:
		check(actor._weapon.global_transform.is_finite(),"weapon transform")
		for i in 2:
			var sole := foot(actor,i)
			check(sole.y>=-0.001,"no boot clipping "+str(sole))

func foot(actor: Hero, i: int) -> Vector3:
	return actor.to_local(actor._feet[i].global_transform*Vector3(0,-0.111,0))

func tip(actor: Hero) -> Vector3:
	return actor.to_local(actor._weapon.global_transform*Vector3(0,-0.076,0.93))

func play(move: String) -> Vector3:
	var a := s.arena
	a.move = move
	Patterns.aim(a)
	a.state = "tell"
	a.span = 1.0
	var rear := Vector3.ZERO
	var ready := Vector3.ZERO
	for i in 61:
		a.time += DT
		a.until = 1.0-i/60.0
		sample()
		if i==0:
			ready = tip(rival)
			rear = foot(rival,1)
		check(foot(rival,1).distance_to(rear)<0.001,"rear boot stays put")
		if i==42:
			check(tip(rival).distance_to(ready)>0.3,"distinct load "+move)
			check(rival._root.position.z< -0.06,"weight back before release")
	var final := tip(rival)
	var lead := foot(rival,0)
	a.state = "strike"
	var contact := Vector3.ZERO
	for i in 13:
		a.time += DT
		a.until = 1.0-i/12.0
		sample()
		if i==0:
			contact = tip(rival)
			check(is_equal_approx(room._rival_phase,0.55),"contact on first active frame")
			check(final.distance_to(contact)<0.01,"continuous tell to strike")
		check(foot(rival,0).distance_to(lead)<0.001,"front sole holds")
		check(foot(rival,1).distance_to(rear)<0.001,"rear sole holds")
	a.state = "rest"
	for i in 23:
		a.time += DT
		a.until = 1.0-i*DT
		sample()
	check(tip(rival).distance_to(ready)<0.16,"recover weapon "+move)
	check(room._rival_phase==0 and foot(rival,0).z<0.25,"recover stance")
	return contact

func exchange(parry: bool) -> void:
	arena.enter(s,"steel")
	var a := s.arena
	a.x = 458.0
	s.stamina = 100
	sample()
	var hit := false
	var compressed := false
	for i in 250:
		var block: bool = (a.state=="tell" and (not parry or a.until<0.05)) or hit
		arena.tick(s,DT,{"guard":block})
		sample()
		if a.connected and not hit:
			hit = true
			check((a.counter>0)==parry and a.hurt==0,"paid guard or timed parry")
		if hit and room.hero._root.position.z< -0.08:
			compressed = true
	check(hit and compressed,"brace absorbs contact")
	check(room.hero._root.position.z> -0.05,"guard springs back")
	check(rival.basis.z.x*(a.x-a.bx)>0.0,"turn back after passing the player")

func travel() -> void:
	arena.enter(s,"steel")
	var a := s.arena
	a.x = 300.0
	sample()
	for direction: float in [1.0,-1.0]:
		var lift := 0.0
		for i in 35:
			arena.tick(s,DT,{"move":Vector2(direction,0)})
			sample()
			lift = maxf(lift,maxf(foot(room.hero,0).y,foot(room.hero,1).y))
		check(lift>0.06,"boots clear on advance and retreat")
		check(room._lead_motion._backward==(direction<0),"step follows actual displacement")

func guardian() -> void:
	var model := Stage.Creature.new()
	root.add_child(model)
	model.configure("stone")
	model.pose(0.0,"ready",0,1,1.0,false)
	check(model._response.length()>0 and model._body.position.z==0.0,"flash precedes movement")
	model.pose(0.0,"ready",0,1,0.81,false)
	var pushed := model._body.position.z
	check(pushed< -0.08,"stone recoils")
	model.pose(0.0,"tell",0.7,1,0.81,false)
	check(model._body.position.z>pushed*0.5,"tell remains visible")
	model.pose(0.0,"ready",0,1,0.81,true)
	check(model._body.position.z>pushed*0.5,"quiet recoil")
	model.pose(0.0,"ready",0,1,0.0,false)
	check(model._body.position==Vector3.ZERO and model._body.rotation.is_zero_approx(),"stone settles")
	model.free()

func run() -> void:
	root.add_child(canvas)
	s.mode = "arena"
	s.place = "steel"
	s.weapon = "sword"
	s.bag = {"sword":1}
	s.mark = {"mastery":{"sword":1}}
	s.battle = {"imprint_cd":0.0}
	arena.enter(s,"steel")
	var a := s.arena
	a.x = 457.0
	var point := play("thrust")
	var high := play("highcut")
	var rush := play("brace")
	print("Steel contact in rig space, thrust ",point,", high ",high,", brace ",rush)
	check(point.z>1.57 and absf(point.x)<0.30,"thrust reaches straight ahead")
	check(high.y>1.24 and high.y>point.y+0.18,"high cut clears crouch")
	check(rush.z<point.z-0.38,"sword tucked during rush")
	var head := rival.to_local(rival._head.global_position)
	a.hit = 0.275
	a.time += DT
	sample()
	var recoil := rival.to_local(rival._head.global_position)
	check(head.z-recoil.z>0.22,"full recoil after contact")
	sample(true)
	check(rival.to_local(rival._head.global_position).z>recoil.z+0.09,"quieter recoil")
	a.state = "tell"
	a.until = 0.15
	a.time += DT
	sample()
	check(room._rival_phase>0.3,"damage preserves committed tell")
	exchange(false)
	exchange(true)
	travel()
	guardian()
	canvas.free()
	print("DUEL MOTION ",checks," checks, ",failures," failures")
	quit(int(failures>0))
