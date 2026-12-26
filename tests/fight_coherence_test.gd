extends SceneTree
## Use the live strike, companion and orbit paths. No user data is read.
const State = preload("res://core/state.gd")
const Game = preload("res://main.gd")
const Combat = preload("res://combat/combat.gd")
const Monsters = preload("res://combat/encounters.gd")
const Catalog = preload("res://combat/catalog.gd")
const Ward = preload("res://combat/sanctuary.gd")
const DT := 1.0/60.
var combat := Combat.new()
var empty: Array[Vector2i] = []
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL encounter ",label)

func fixture(weapon: String="sword", mode: String="field") -> State:
	var s := State.new()
	s.mode=mode
	s.pos=Vector2(12,0)
	combat.start(s)
	s.weapon=weapon
	s.bag[weapon]=1
	return s

func foe(s: State, id: String, pos: Vector2) -> Dictionary:
	var mob:=Monsters.create(s,id,pos,0,"Wild Wolf")
	mob.hp=400.
	mob.max_hp=400.
	mob.root=1.
	mob.cd=2.
	s.battle.mobs.append(mob)
	return mob

func attack(s: State, aim: Vector2=Vector2.ZERO) -> void:
	combat.tick(s,DT,empty,{"attack":true,"aim":aim})
	for tick in 30:
		if s.battle.windup<=0.:break
		combat.tick(s,DT,empty,{})

func strikes() -> void:
	for weapon: String in Catalog.WEAPONS:
		var s:=fixture(weapon)
		var fleeing:=foe(s,"fleeing",Vector2(11.5,0))
		fleeing.fleeing=true
		var threat:=foe(s,"threat",s.pos+Vector2.RIGHT)
		attack(s)
		check(s.battle.direction.dot(Vector2.RIGHT)>.999 and threat.hp<threat.max_hp,weapon+" auto-aim ignores nearer retreat")
		check(fleeing.hp==fleeing.max_hp and not fleeing.active,weapon+" respects retreat even on arc and staff chain")
		s=fixture(weapon,"dungeon")
		var reach: float=Catalog.WEAPONS[weapon].reach
		var edge:=foe(s,"edge",s.pos+Vector2.RIGHT*(reach-.002))
		attack(s)
		check(edge.hp<edge.max_hp,weapon+" lands just inside weapon reach")
		s=fixture(weapon,"dungeon")
		edge=foe(s,"edge",s.pos+Vector2.RIGHT*(reach+.002))
		attack(s)
		check(edge.hp==edge.max_hp,weapon+" cannot reach beyond its stated limit")
	var safe:=fixture("bow")
	safe.pos=Vector2(9,0)
	var outside:=foe(safe,"outside",Vector2(12,0))
	attack(safe,Vector2.RIGHT)
	check(outside.hp==outside.max_hp,"no shooting through Haven from safety")
	var chain:=fixture("staff")
	var lead:=foe(chain,"first",Vector2(13,0))
	var runner:=foe(chain,"runner",Vector2(11.72,0))
	runner.fleeing=true
	var last:=foe(chain,"last",Vector2(13,1.8))
	attack(chain,Vector2.RIGHT)
	check(lead.hp<lead.max_hp and runner.hp==runner.max_hp and last.hp<last.max_hp,"chain skips fleeing target without wasting the bounce")

func dawn() -> void:
	var s:=fixture()
	s.minute=359
	s.story={"arrivals":{0:true},"clears":{}}
	s.day=4
	var runner:=foe(s,"dawn",Vector2(10.5,0))
	check(Ward.breached(s),"outer lamps breached at night")
	combat.tick(s,DT,empty,{"attack":true,"aim":Vector2.LEFT})
	check(s.battle.windup>0. and s.stamina==95.,"intentional swing pays once at windup")
	while s.battle.windup>DT:
		combat.tick(s,DT,empty,{})
	s.minute=360
	runner.active=true
	s.battle.aggro=true
	s.companion="marcus"
	s.battle.assist=0.
	combat.tick(s,DT,empty,{})
	check(runner.hp==runner.max_hp and runner.get("fleeing",false),"sunrise protects before player or companion impact")
	check(s.battle.assist<.2,"escort retains assist for a real opponent")
	check(s.stamina==95. and s.battle.windup==0.,"a cancelled impact is never charged twice")
	for ailment: String in ["poison","bleed","totem"]:
		s=fixture("totem")
		runner=foe(s,"runner",Vector2(10.5,0))
		runner.hp=1.
		runner.root=0.
		match ailment:
			"poison":
				runner.poison=2.
			"bleed":
				runner.merge({"bleed":2.,"drip":0.,"bleed_power":2.,"wounds":1},true)
			"totem":
				runner.merge({"spirit_count":1,"spirit_wait":0.,"spirit_power":4.,"spirit_from":s.pos},true)
		for tick in 90:combat.tick(s,DT,empty,{})
		check(runner.hp==1. and Ward.outside(s,runner.p) and s.battle.kills==0 and s.battle.cleared.is_empty(),ailment+" cannot kill or pay out during or after repulsion")

func boundaries() -> void:
	var s:=fixture("totem")
	var threat:=foe(s,"marked",Vector2(12.5,0))
	attack(s,Vector2.RIGHT)
	var hp: float=threat.hp
	check(hp<threat.max_hp and threat.spirit_count>0,"totem hit queued a second strike")
	s.pos=Vector2(10,0)
	for tick in 30:combat.tick(s,DT,empty,{})
	check(threat.hp==hp and threat.spirit_count==0,"totem cannot follow a pilgrim who has taken shelter")
	s=fixture()
	s.companion="marcus"
	threat=foe(s,"hunter",s.pos+Vector2.RIGHT)
	threat.active=true
	s.battle.aggro=true
	s.battle.assist=0.
	s.battle.companion=Vector2(10,0)
	combat.tick(s,DT,empty,{})
	check(threat.hp==threat.max_hp,"escort cannot strike from sanctuary")
	s.battle.companion=s.pos
	s.battle.assist=0.
	combat.tick(s,DT,empty,{})
	check(threat.hp<threat.max_hp,"escort in danger can strike normally")
	s=fixture("staff")
	threat=foe(s,"clear",Vector2(13,0))
	var hidden:=foe(s,"hidden",Vector2(14.9,0))
	s.block_fn=func(cell: Vector2i)->bool:return cell==Vector2i(14,0)
	attack(s)
	check(threat.hp<threat.max_hp and hidden.hp==hidden.max_hp,"staff arc cannot chain through cover")
	s=fixture()
	var weak:=foe(s,"intruder",Vector2(10.5,0))
	s.minute=359
	s.story={"arrivals":{0:true},"clears":{}}
	s.day=4
	attack(s)
	check(weak.get("warded",false) and weak.hp<weak.max_hp,"an intruder can still be fought inside a breached ward")

func imprints() -> void:
	var wand:=fixture("wand","dungeon")
	wand.mod_fn=func(user:State, key:String)->float:return preload("res://mark/stances.gd").gain(user,"wand2",key)
	wand.mark.imprint="vine"
	var target:=foe(wand,"target",wand.pos+Vector2.RIGHT)
	var start:=Catalog.damage(wand)
	combat.tick(wand,DT,empty,{"imprint":true})
	check(Catalog.damage(wand)>start and is_equal_approx(target.max_hp-target.hp,Catalog.damage(wand)),"first imprint hit preserves the charged wand stance")
	var guarded:=fixture()
	guarded.mark.imprint="shield"
	guarded.battle.shield=3
	combat.tick(guarded,DT,empty,{"imprint":true})
	check(guarded.battle.imprint_cd==0. and guarded.battle.shield==3,"a full shield cannot consume a charge")
	guarded.battle.shield=1
	combat.tick(guarded,DT,empty,{"imprint":true})
	check(guarded.battle.imprint_cd>0. and guarded.battle.shield==3,"a damaged shield can still be restored")
	for id: String in ["vine","spore","slam"]:
		var s:=fixture()
		s.mark.imprint=id
		var runner:=foe(s,"runner",Vector2(11.5,0))
		runner.fleeing=true
		combat.tick(s,DT,empty,{"imprint":true})
		check(s.battle.imprint_cd==0. and not "cast" in s.sounds,id+" no cooldown for protected target")
		var real:=foe(s,"real",s.pos+Vector2(2,0))
		s.block_fn=func(cell: Vector2i)->bool:return cell==Vector2i(13,0)
		combat.tick(s,DT,empty,{"imprint":true})
		check(s.battle.imprint_cd==0. and real.hp==real.max_hp,id+" no cooldown through wall")
		s.block_fn=Callable()
		if id=="vine":
			combat.tick(s,DT,empty,{"imprint":true,"aim":Vector2.LEFT})
			check(s.battle.imprint_cd==0.,"vine checks selected lane")
		combat.tick(s,DT,empty,{"imprint":true})
		check(s.battle.imprint_cd==Catalog.IMPRINTS[id].cd and real.hp<real.max_hp,id+" ready to hit a visible opponent")
	for id: String in ["phase","shield","dive"]:
		var s:=fixture()
		s.mark.imprint=id
		combat.tick(s,DT,empty,{"imprint":true})
		check(s.battle.imprint_cd>0. and (s.battle.shield==3 or s.battle.immune>0.),id+" defensive use without an enemy")

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	strikes()
	dawn()
	boundaries()
	imprints()
	var game:=Game.new()
	game.testing=true
	game.touch_platform=true
	game.field.use_3d=true
	root.size=Vector2i(1280,720)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	game.session.begin(1,1927,1,null,false)
	game._activate()
	game.controls.reduced=true
	game.session.move_to("field","",0,1,Vector2(-24,-2))
	var s:=game.s
	var field:=game.field
	s.battle.stream=10.
	s.block_fn=func(_cell: Vector2i)->bool:return false
	var start:=field.direction(Vector2.RIGHT)
	for heading in 4:
		field.orbit.drag(Vector2(320,0),Vector2(1280,720))
		game._render(DT)
		var axis:=field.direction(Vector2.RIGHT)
		if heading==1:check(start.dot(axis)<-.99,"camera rotated through half a turn")
		for side in [-1,0,1]:
			s.battle.mobs.clear()
			var source:=s.pos+field.direction(Vector2(side,-1))*1.2
			var enemy:=foe(s,"warning",source)
			enemy.cd=0.
			enemy.root=0.
			s.sounds.clear()
			game._physics_process(DT)
			var cue: String=["warning:L","warning","warning:R"][side+1]
			var screen_delta: float=field.project(source).x-field.project(s.pos).x
			check(enemy.tell>0. and cue in s.sounds and (side==0 or screen_delta*side>0.),"orbit %d side %d heard %s, expected %s"%[heading,side,s.sounds,cue])
	# Three real telegraphs start together. Both flanks must be audible,
	# while a duplicate on the same side remains rate-limited.
	s.battle.mobs.clear()
	s.sounds.clear()
	for side: int in [-1,1,1]:
		var source:=s.pos+field.direction(Vector2(side,-1))*1.2
		var mob:=foe(s,"flank"+str(s.battle.mobs.size()),source)
		mob.cd=0.
	game._physics_process(DT)
	check(s.sounds.count("warning:L")==1 and s.sounds.count("warning:R")==2,"simultaneous left and right flank threats")
	game.music.mix(1.,0.,1.,0.)
	game.music.activate()
	game.music.update(s)
	var sides: Array[String]=[]
	for queued: Array in game.music._pending:
		if queued[4] in ["left","right"]:sides.append(queued[4])
	check(sides.count("left")==1 and sides.count("right")==1,"one warning routed to each occupied flank")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Fight coherence ",checks," checks, ",failures," failures")
	quit(int(failures>0))
