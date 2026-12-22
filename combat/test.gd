extends SceneTree

const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Combat = preload("res://combat/combat.gd")
const Catalog = preload("res://combat/catalog.gd")
const Encounters = preload("res://combat/encounters.gd")
const Space = preload("res://combat/space.gd")
const World = preload("res://world/world.gd")
const DT := 1.0/60.0
var failures := 0
var checks := 0
var walls: Dictionary = {}
var game := Combat.new()
var empty: Array[Vector2i] = []

func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Failed: " + desc)

func _fixture(weapon: String = "sword") -> State:
	var s := State.new()
	s.trade_fn = Stock.trade
	s.award_fn = func(t: State, skill: String, amount: int) -> void:
		if skill == "combat":
			t.xp += amount
	walls.clear()
	s.block_fn = func(p: Vector2i) -> bool: return walls.has(p)
	s.mode = "dungeon"
	s.place = "dungeon0"
	game.start(s)
	s.bag[weapon] = 1
	s.weapon = weapon
	return s

func _mob(s: State, pos: Vector2, species: String = "Green Slime") -> Dictionary:
	var mob := Encounters.create(s,Encounters.spawn_id(s,Vector2i(pos.round())),pos,0,species)
	s.battle.mobs.append(mob)
	return mob

func _frames(s: State, count: int, input: Dictionary = {}) -> void:
	for j in count:
		game.tick(s,DT,empty,input)

func _geometry() -> void:
	var s := _fixture()
	walls[Vector2i.RIGHT] = true
	walls[Vector2i.DOWN] = true
	check(not Space.visible(s,Vector2.ZERO,Vector2(2,0)), "wall blocks line of sight")
	check(not Space.visible(s,Vector2.ZERO,Vector2(3,3)), "corner blocks diagonal ray")
	check(not Space.visible(s,Vector2(3,3),Vector2.ZERO), "diagonal ray reversed")
	check(Space.visible(s,Vector2.ZERO,Vector2(-5,-6)), "clear path")
	for step in [0.22,1.0,4.0,20.0]:
		var near := game.move_safe(s,Vector2.ZERO,Vector2.ONE * step)
		check(near.x < 0.28 and near.y < 0.28, "swept corners")
	_frames(s,1,{"move":Vector2.ONE, "dodge":true})
	_frames(s,15)
	check(s.pos.x < 0.28 and s.pos.y < 0.28, "rolled into corner")
	check(s.stamina == 90, "one roll consumes stamina once")
	var plain := _fixture()
	_frames(plain,1,{"move":Vector2.RIGHT,"dodge":true})
	_frames(plain,13)
	check(absf(plain.pos.x-2.05) < 0.02, "roll distance %s" % plain.pos)

func _attacks() -> void:
	var s := _fixture()
	var mob := _mob(s,Vector2.RIGHT)
	_frames(s,1,{"attack":true})
	check(s.stamina == 95 and mob.hp == 15 and s.battle.swing > 0,"swing first frame")
	_frames(s,4)
	check(mob.hp == 15, "windup")
	var snapshot := var_to_bytes(s.battle)
	game.tick(s,0.0,empty,{"attack":true})
	check(snapshot == var_to_bytes(s.battle),"paused tick")
	s.battle = bytes_to_var(snapshot)
	_frames(s,4)
	check(s.battle.kills == 1 and s.xp == 10 and s.battle.mobs.is_empty(),"contact after hydration")
	check(s.gold == 92 and s.count("herb") == 1,"loot paid")
	check(game.cleared(s),"stairs ready")
	var points: Array[Vector2i] = [Vector2i.RIGHT]
	game.enter(s)
	for i in 90:
		game.tick(s,DT,points,{"attack":true})
	check(s.battle.mobs.is_empty() and s.battle.kills == 1 and s.xp == 10,"no duplicate on re-entry")
	s.floor_no += 1
	game.enter(s)
	game.tick(s,DT,points,{})
	check(not game.cleared(s) and s.battle.mobs.size() == 1,"another floor has its own records")
	for id: String in Catalog.WEAPONS:
		var user := _fixture(id)
		var spec: Dictionary = Catalog.WEAPONS[id]
		var target := _mob(user,Vector2.RIGHT * (spec.reach + 0.1),"Architect Construct")
		target.stun = 4.0
		_frames(user,1,{"attack":true})
		_frames(user,55)
		check(target.hp == target.max_hp,id + " misses beyond reach")
		target.p = user.pos + Vector2.RIGHT * (spec.reach - 0.05)
		_frames(user,1,{"attack":true})
		_frames(user,55)
		check(target.hp < target.max_hp,id + " connects within reach")
		check(game.panel(user,"gear").rows.size() >= 4,id + " in equipment")
	var arc := _fixture()
	_mob(arc,Vector2(1,0.58))
	_mob(arc,Vector2(1,-0.58))
	_frames(arc,1,{"attack":true,"aim":Vector2.RIGHT})
	_frames(arc,12)
	check(arc.battle.kills == 2,"two target arc")
	var archer := _fixture("bow")
	walls[Vector2i.RIGHT] = true
	var far := _mob(archer,Vector2(3,0))
	_frames(archer,120,{"attack":true})
	check(far.hp == far.max_hp and archer.hp == archer.max_hp,"wall occludes both directions")
	var hammer := _fixture("hammer")
	_frames(hammer,1,{"attack":true})
	game.act(hammer,"equip:sword")
	check(hammer.weapon == "hammer","no equipment swap during swing")

func _tells() -> void:
	for defense: String in ["miss","dodge","parry","block","stand"]:
		var s := _fixture()
		var mob := _mob(s,Vector2.RIGHT)
		for i in 90:
			game.tick(s,DT,empty,{})
			if mob.tell > 0:
				break
		check(mob.tell >= 0.5 and s.hp == 100.0,defense+" warning")
		while mob.tell > 0.05:
			_frames(s,1,{"move":Vector2.LEFT if defense=="miss" else Vector2.ZERO,"guard":defense=="block"})
		_frames(s,1,{"guard":defense in ["parry","block"],"dodge":defense=="dodge"})
		_frames(s,6,{"guard":defense in ["parry","block"]})
		if defense == "stand":
			check(s.hp == 92,"hit value")
		elif defense == "block":
			check(s.hp > 92 and s.hp < 100,"guarded hit")
		else:
			check(s.hp == 100,defense+" avoids damage")

func _overflow() -> void:
	var s := _fixture()
	s.bag.bow = Stock.CAPACITY - 1
	_mob(s,Vector2.RIGHT)
	_frames(s,20,{"attack":true})
	check(s.gold == 90 and s.battle.coins == 2 and s.battle.escrow.herb == 1,"loot held")
	game.enter(s)
	game.act(s,"claim:herb")
	check(s.battle.coins == 2,"cannot reclaim while full")
	s.bag.bow -= 1
	game.act(s,"claim:herb")
	game.act(s,"claim:herb")
	check(s.count("herb") == 1 and s.gold == 92 and s.battle.coins == 0,"once-only re-claim")

func _roster() -> void:
	for i in 7:
		for species: String in Catalog.HABITATS[i]:
			var s := _fixture()
			var mob := Encounters.create(s,"test",Vector2(1,0),i,species)
			s.battle.mobs.append(mob)
			_frames(s,210)
			check(mob.age > 3.4 and s.hp < 100,species + " pressure")
	for key: String in Catalog.IMPRINTS:
		var s := _fixture()
		s.mark.imprint = key
		var mob := _mob(s,Vector2.RIGHT,"Architect Construct")
		_frames(s,1,{"imprint":true})
		check(s.battle.imprint_cd == Catalog.IMPRINTS[key].cd, key+" cooldown")
		var applied: bool = mob.hp < mob.max_hp or s.battle.shield == 3 or s.battle.immune > 0
		check(applied,key+" effect")
		game.enter(s)
		_frames(s,1,{"imprint":true})
		check(s.battle.imprint_cd < Catalog.IMPRINTS[key].cd,key+" cooldown survives transitions")

func _field() -> void:
	var s := _fixture()
	s.mode = "field"
	s.place = ""
	s.ending = "ascension"
	s.unlocked = 6
	s.region = 1
	s.pos = Vector2(40,0)
	var pts: Array[Vector2i] = [Vector2i(46,0)]
	game.tick(s,DT,pts,{})
	check(s.battle.mobs[0].titan and s.battle.lairs.has(1),"titan approaches")
	var titan: Dictionary = s.battle.mobs.front()
	titan.hp = 0.0
	game.tick(s,DT,pts,{})
	check(s.battle.dormant[1] == 57 and s.battle.kills == 1,"titan dormant")
	s.day = 2
	game.enter(s)
	game.tick(s,DT,pts,{})
	check(not s.battle.mobs[0].titan,"no early titan respawn")
	s.day = 57
	game.enter(s)
	game.tick(s,DT,pts,{})
	check(s.battle.mobs[0].titan,"titan returns")

func _initialize() -> void:
	_geometry()
	_attacks()
	_tells()
	_overflow()
	_roster()
	_field()
	print("Field combat checks ",checks," / failures ", failures)
	quit(1 if failures > 0 else 0)
