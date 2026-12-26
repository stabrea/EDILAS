extends SceneTree
## Follow the opening east road with real movement, then sample the rigs
## on either side of the impact tick. No save or account is required.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const FX = preload("res://combat/effects.gd")
const View = preload("res://pilgrimage3d/combat_effects.gd")
const Ensemble = preload("res://pilgrimage3d/ensemble.gd")
const Figure = Ensemble.Figure
const DT := 1./60.
var checks := 0
var failures := 0
var actors := Ensemble.new()
var fx := View.new()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<12: printerr("FAIL field weight ",reason)

func _road() -> void:
	var game := Session.new()
	game.begin(1,1927,1)
	var s := game.s
	for frame in 330:
		game.step(DT,{"move":Vector2.RIGHT})
		if s.pos.x>=21.: break
	check(s.pos.x>=21. and absf(s.pos.y)<.1 and s.day==1,"walk east from Haven")
	var victim := {}
	for mob: Dictionary in s.battle.mobs:
		if mob.home==Vector2(21,-5): victim=mob
	check(not victim.is_empty(),"generated first-day encounter")
	if victim.is_empty(): return
	print("East road ",s.pos," at ",s.minute,". ",victim.name," from ",victim.home)
	for frame in 240:
		game.step(DT,{})
		if victim.tell>0: break
	check(victim.tell>0 and victim.target.distance_to(s.pos)<.1,"committed threat on road")
	if victim.tell<=0: return
	var locked: Vector2 = victim.target
	fx.sync(s,false)
	check(not fx._faces.is_empty(),"warning batch")
	for frame in 7:
		game.step(DT,{"attack":frame==0,"aim":s.pos.direction_to(victim.p)})
		check(locked==victim.target,"telegraph stays locked")
	var landed := false
	for event: Dictionary in s.battle.fx:
		if event.style=="spark" and event.has("axis"):
			check(event.species=="Green Slime","typed strike")
			landed=true
	check(landed and victim.hp<=0. and victim not in s.battle.mobs,"lethal contact still has an impact")
	check("hit" in s.sounds or "critical" in s.sounds,"confirmed hit sound")
	var before := var_to_bytes(s.battle)
	fx.sync(s,false)
	var n := fx._points.size()
	check(fx._batch.get_surface_count()==1,"single batch")
	fx.sync(s,true)
	check(fx._points.size()<n,"reduced mode drops spray")
	check(before==var_to_bytes(s.battle),"render is read only")

func _sample(s: State, m: Dictionary, quiet := false) -> Figure:
	var before := var_to_bytes(s.battle)
	actors._still=quiet
	actors._person(s,m.id,m.kind,m.p,"",0.,m)
	check(before==var_to_bytes(s.battle),"pose does not modify encounter")
	var rig: Figure = actors._bodies[m.id].actor
	check(rig.position==Vector3(m.p.x,0,m.p.y),"collision anchor held")
	return rig

func _duel() -> void:
	var game := Combat.new()
	var s := State.new()
	s.mode="field"
	s.pos=Vector2(-14,-13)
	game.start(s)
	var m := Encounters.create(s,"wolf",s.pos+Vector2.LEFT,0,"Wild Wolf")
	m.dir=Vector2.RIGHT
	s.battle.mobs.append(m)
	m.tell_total=.75
	m.tell=.15
	m.radius=.56
	m.target=s.pos
	m.line=true
	var rig := _sample(s,m)
	var loaded := rig._body.position.z
	m.tell=.001
	_sample(s,m)
	var reach := rig._body.position.z
	check(loaded<-.08 and reach>.18,"loaded stance and lunge before resolution")
	m.tell=0.
	_sample(s,m)
	check(absf(reach-rig._body.position.z)<.01,"contact remains continuous")
	actors.reset()
	m.line=false
	m.cd=1.
	game.tick(s,DT,[],{"attack":true,"aim":Vector2.RIGHT})
	for i in 8: game.tick(s,DT,[],{})
	check(not m.has("recoil") and "hit" not in s.sounds and "critical" not in s.sounds,"clean miss")
	# The creature turns after contact. The recoil must still travel west.
	m.dir=Vector2.RIGHT
	var from: Vector2 = m.p
	game._weapon_hit(s,m,1.)
	var event: Dictionary = s.battle.fx.back()
	check(m.hp>0 and event.p==from and event.axis==Vector2.LEFT,"nonlethal contact")
	m.age+=.045
	m.hurt-=.045
	m.dir=Vector2.UP
	rig=_sample(s,m)
	var full := rig._body.global_position.x-rig.position.x
	check(full<-.12,"fixed direction after target turns")
	_sample(s,m,true)
	var reduced := rig._body.global_position.x-rig.position.x
	check(reduced<0 and absf(reduced)<absf(full)*.35,"quiet recoil")
	m.age+=.20
	m.hurt=0.
	_sample(s,m)
	check(absf(rig._body.global_position.x-rig.position.x)<.001,"settled")
	m.target=s.pos
	m.radius=.82
	s.battle.immune=.3
	Encounters._resolve(s,m)
	check(not s.battle.has("injury"),"immune has no wound")
	s.battle.immune=0.
	s.battle.guard=true
	s.battle.parry=.1
	Encounters._resolve(s,m)
	check(not s.battle.has("injury") and "parry" in s.sounds,"parry has no wound")
	s.battle.guard=false
	Encounters._resolve(s,m)
	check(s.battle.hurt>0 and s.battle.injury.axis==Vector2.RIGHT,"incoming direction")
	s.facing=Vector2.UP
	s.pos+=Vector2.UP
	check(s.battle.injury.point!=s.pos and s.battle.injury.axis==Vector2.RIGHT,"wound fixed to contact")
	# A fresh deer can survive a heavy strike. The simulation knocks it
	# back at once, but the spark still starts at the original target.
	var deer := Encounters.create(s,"deer",s.pos+Vector2.DOWN,0,"Corrupted Deer")
	deer.dir=Vector2.UP
	s.battle.heavy=true
	game._weapon_hit(s,deer,1.)
	event=s.battle.fx.back()
	check(deer.p.y>deer.home.y and event.p==deer.home and event.force>1.,"heavy impact before shove")
	var model := _sample(s,deer)
	check(absf(model._body.global_position.z-deer.home.y)<.001,"shove starts at contact")
	deer.age+=.11
	deer.hurt=.05
	_sample(s,deer)
	check(model._body.global_position.z>deer.p.y,"follow through")
	FX.tick(s,1.)
	check(s.battle.fx.is_empty(),"all traces expire")

func _run() -> void:
	root.add_child(actors)
	root.add_child(fx)
	_road()
	_duel()
	actors.free()
	fx.free()
	print("Field weight ",checks," checks, ",failures," failures")
	quit(int(failures>0))
