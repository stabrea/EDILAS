extends SceneTree
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const Ward = preload("res://combat/sanctuary.gd")
const Space = preload("res://combat/space.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var walls := {}

func check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures < 10:
			printerr("FAIL Haven ward ",detail)

func _field() -> State:
	var s := State.new()
	Combat.new().start(s)
	s.mode = "field"
	s.minute = 1100
	s.day = 4
	s.story = {"arrivals":{0:true},"clears":{}}
	s.pos = Vector2(9,0)
	walls.clear()
	s.block_fn = func(p: Vector2i) -> bool: return walls.has(p)
	return s

func _wolf(s: State, p: Vector2) -> Dictionary:
	var mob := Encounters.create(s,"field/0/13/0",p,0,"Wild Wolf")
	mob.home = Vector2(13,0)
	s.battle.mobs.append(mob)
	return mob

func _nights() -> void:
	var s := _field()
	s.day = 3
	check(not Ward.breached(s),"three quiet opening nights")
	s.day = 4
	s.minute = 1079
	check(not Ward.breached(s),"sunlight")
	s.minute = 1080
	check(Ward.breached(s),"dusk after accepting Thomas's task")
	s.story.clears[0] = true
	check(not Ward.breached(s),"clearing Old Mines closes breach")
	s.unlocked = 1
	s.story.arrivals[1] = true
	check(not Ward.breached(s),"ordinary later night")
	s.day = 26
	check(Ward.breached(s),"uncleared high tide")
	s.ending = "paradise"
	check(not Ward.breached(s),"completed pilgrimage")

func _crossing() -> void:
	var s := _field()
	var wolf := _wolf(s,Vector2(13,0))
	for tick in 170:
		Encounters.tick(s,DT)
	check(wolf.warded and wolf.p.x < 11.0,"night attack enters outer ward")
	check(s.hp == 98,"night wolf damage reduced to two HP")
	s.pos = Vector2(5.8,0)
	s.hp = 100
	for tick in 180:
		Encounters.tick(s,DT)
	check(s.hp == 100 and not wolf.active and not s.battle.aggro,"heart of Haven remains safe")
	s = _field()
	wolf = _wolf(s,Vector2(10,0))
	s.minute = 359
	wolf.cd = 0.0
	Encounters.tick(s,DT)
	check(wolf.tell > 0,"enemy winds up before dawn")
	wolf.tell = 0.001
	wolf.zones = [[s.pos,1.2]]
	s.minute = 360
	Encounters.tick(s,DT)
	check(s.hp == 100 and wolf.tell == 0 and wolf.zones.is_empty() and not wolf.line,"dawn cancels attack and extra strikes")
	check(wolf.fleeing and wolf.moving and wolf.dir.x > 0.0 and not wolf.active,"active dawn retreat")
	for tick in 220:
		Encounters.tick(s,DT)
	check(wolf.p.x > 11.0 and not wolf.get("fleeing",false),"escaped and stayed outside")
	check(s.battle.cleared.is_empty() and s.battle.kills == 0 and s.gold == 90,"retreat gives no rewards or kill credit")
	s = _field()
	var caster := Encounters.create(s,"caster",Vector2(12,0),0,"Spore Sprite","Burning")
	caster.target = s.pos
	caster.radius = 0.75
	Encounters._resolve(s,caster)
	check(s.hp == 98 and s.stamina == 100,"fire from outside the ward is damped")
	s.minute = 360
	s.battle.immune = 0.0
	Encounters._resolve(s,caster)
	check(s.hp == 98,"daylight blocks distant attacks")

func _generated() -> void:
	# The original seed's northern deer now lives under a residential block.
	# Keep the exact generated encounter and retreat test on its legacy layout.
	# Separately verify the extended ward against a live creature in Northgate.
	var fresh := Session.new()
	fresh.begin(1,1927,1)
	var market := fresh.s
	market.day=4
	market.minute=1100
	market.story.arrivals[0]=true
	market.pos=Vector2(-6,-16)
	var beast:=_wolf(market,Vector2(-7,-16))
	Ward.retreat(market,beast,DT)
	check(beast.get("warded",false),"uncleared night weakens northern intruder")
	market.minute=360
	for tick in 420:
		Ward.retreat(market,beast,DT)
		if not beast.get("fleeing",false):break
	check(Ward.outside(market,beast.p) and not beast.get("fleeing",false) and market.hp==100,"dawn clears Northgate with no phantom damage")
	var game := Session.new()
	game.begin(1,1927,1)
	var s := game.s
	s.flags.erase("northgate")
	game.restore(s)
	s.day = 4
	s.minute = 1090
	s.story.arrivals[0] = true
	s.pos = Vector2(-3,-12).normalized()*9.0
	var intruder: Dictionary = {}
	for tick in 240:
		game.step(DT,{})
		for mob: Dictionary in s.battle.mobs:
			if mob.get("warded",false):
				intruder = mob
				break
		if intruder:
			break
	check(not intruder.is_empty(),"seeded northern approach sees a breach")
	if intruder.is_empty():
		return
	var before := s.hp
	s.minute = 359
	s.clock = 1.0-DT*0.5
	game.step(DT,{})
	check(s.minute == 360 and intruder.get("fleeing",false),"session clock breaks the pursuit at sunrise")
	for tick in 300:
		game.step(DT,{})
	check(not Ward.inside(intruder.p) and s.hp == before,"natural intruder flees without further harm")

func _paths() -> void:
	var s := _field()
	s.minute = 480
	var wolf := _wolf(s,Vector2(8,0))
	for y: int in range(-2,3):
		walls[Vector2i(9,y)] = true
	var walked := true
	for i: int in 220:
		var old: Vector2 = wolf.p
		Encounters.tick(s,DT)
		walked = walked and Space.fits(s,wolf.p) and old.distance_to(wolf.p) < 0.06
		if not Ward.inside(wolf.p):
			break
	check(walked and not Ward.inside(wolf.p),"walk around a wall without teleporting")
	s = _field()
	s.minute = 480
	wolf = _wolf(s,Vector2(8,0))
	for d: Vector2i in Ward.DIRECTIONS:
		walls[Vector2i(8,0)+d] = true
	for i in 90:
		Encounters.tick(s,DT)
	check(not wolf.active and not wolf.moving and s.hp == 100,"enclosed creature cannot attack")
	walls.clear()
	for i in 180:
		Encounters.tick(s,DT)
	check(not Ward.inside(wolf.p),"retreat retries after construction changes")
	for mode: String in ["dungeon","shadow_field"]:
		s = _field()
		s.minute = 360
		s.mode = mode
		s.pos = Vector2.ZERO
		wolf = _wolf(s,Vector2.RIGHT)
		wolf.home = wolf.p
		Encounters.tick(s,DT)
		check(wolf.active and not wolf.get("fleeing",false),mode+" independent of surface ward")

func _restore() -> void:
	var game := Session.new()
	game.begin(1,1927,1)
	var s := game.s
	s.pos = Vector2.ZERO
	var wolf := _wolf(s,Vector2(3,0))
	Encounters.tick(s,DT)
	var saved: Vector2 = wolf.p
	var db := Archive.new("ward_%s" % Time.get_ticks_usec(),true)
	check(db.write(s),"save in flight "+db.error)
	var copy := db.read_slot(1)
	if copy == null:
		check(false,"reload in flight "+db.error)
		return
	game.restore(copy)
	for i in 420:
		Encounters.tick(copy,DT)
	var runner: Dictionary = copy.battle.mobs.front()
	check(runner.p != saved and not Ward.inside(runner.p) and copy.hp == 100,"real terrain path survives reload")

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_nights()
	_crossing()
	_generated()
	_paths()
	_restore()
	print("Haven sanctuary ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
