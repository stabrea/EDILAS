extends SceneTree
## Focused mechanics with seeded attack inputs and disposable battle state.
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const Catalog = preload("res://combat/catalog.gd")
const Techniques = preload("res://combat/techniques.gd")
const Stock = preload("res://craft/stock.gd")
const World = preload("res://world/world.gd")
const DT := 1.0 / 60.0
var empty: Array[Vector2i] = []
var game := Combat.new()
var checks := 0
var failures := 0

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 10:
			printerr(message)

func _new() -> State:
	var s := State.new()
	s.mode = "dungeon"
	s.place = "rift"
	s.region = 3
	game.start(s)
	s.trade_fn = Stock.trade
	return s

func _frames(s: State, n: int, command: Dictionary = {}) -> void:
	for i in n:
		game.tick(s,DT,empty,command)

func _echo() -> void:
	var s := _new()
	for p: Vector2 in [Vector2(1,-1),Vector2.RIGHT,Vector2.ONE]:
		s.battle.mobs.append(Encounters.create(s,Encounters.spawn_id(s,Vector2i(p)),p,0,"Green Slime"))
	_frames(s,1,{"aim":Vector2.RIGHT,"attack":true})
	_frames(s,26)
	_check(s.battle.echo == 3 and s.battle.kills == 3,"Three kills fill Echo")
	var saved := var_to_bytes(s.battle)
	_frames(s,720)
	_check(s.battle.echo == 0, "Charge decay")
	s.battle = bytes_to_var(saved)
	_check(s.battle.echo == 3, "Echo persistence")
	s.bag.bow = 1
	_frames(s,1,{"switch":true})
	_check(s.battle.echo == 0 and s.weapon != "sword","Switch clears Echo")
	s.battle = bytes_to_var(saved)
	s.weapon = "sword"
	var before := s.stamina
	_frames(s,1,{"heavy":true})
	_check(s.battle.echo == 0 and s.battle.echo_spent and s.stamina == before - 5.0,"Charged heavy")
	game.enter(s)
	_check(not s.battle.echo_spent,"Transition clears temporary power")
	var duel := _new()
	duel.battle.mobs.append(Encounters.create(duel,"id",Vector2.RIGHT,0,"Green Slime"))
	_frames(duel,75)
	_frames(duel,5,{"guard":true})
	_check(duel.hp == 100 and duel.battle.echo == 1,"Parry grants Echo")

func _tiers() -> void:
	var s := _new()
	var globe := World.new()
	s.tile_fn = globe.tile
	s.block_fn = func(p: Vector2i) -> bool: return globe.tile(p).solid
	var all_ids: Dictionary = {}
	var grouped: Dictionary = {}
	for tier in range(1,202):
		s.flags.rift_tier = tier
		for floor_no in range(1,4):
			s.floor_no = floor_no
			globe.configure(s)
			s.pos = globe.spawn()
			game.enter(s)
			var points := globe.combat_spawns(Vector2i(s.pos))
			game.tick(s,DT,points,{})
			_check(s.battle.mobs.size() == points.size(),"Rift spawn count")
			_check(game.cleared(s) == (tier==200 and floor_no==3),"Final rift seal")
			for mob: Dictionary in s.battle.mobs:
				_check(not all_ids.has(mob.id),"Rift ID repeated")
				all_ids[mob.id] = true
				grouped[mob.name] = true
	_check(grouped.size() >= 20,"Rift roster variety")
	print("Rifts   spawns=",all_ids.size()," unique enemies=",grouped.size())

func _strata() -> void:
	var s := _new()
	s.place = "strata"
	var globe := World.new()
	s.tile_fn = globe.tile
	s.block_fn = func(p: Vector2i) -> bool: return globe.tile(p).solid
	for floor_no in range(6,121):
		s.floor_no = floor_no
		s.region = World.strata_region(floor_no)
		globe.configure(s)
		s.pos = globe.spawn()
		game.enter(s)
		var points := globe.combat_spawns(Vector2i(s.pos))
		game.tick(s,DT,points,{})
		var marked := 0
		for mob: Dictionary in s.battle.mobs:
			if mob.sentinel:
				marked += 1
				_check(mob.name == Techniques.SENTINELS[s.region][0],"Sentinel class")
				if floor_no % 5 == 0:
					_check(mob.elite == Techniques.SENTINELS[s.region][1],"Sentinel affix")
		_check(marked == 1,"Sentinel on floor %d" % floor_no)

func _shapes() -> void:
	for burden: String in ["teeth","tide","stone","pack","blood","wane"]:
		var s := _new()
		s.flags.beyond = {"run":{"risk":burden}}
		s.stamina = 0
		s.hp = 45
		s.battle.recover = 3.0
		var mob := Encounters.create(s,"foe",Vector2.RIGHT,3,"Siren Singer")
		s.battle.mobs.append(mob)
		_frames(s,35)
		var extra: int = mob.get("zones",[]).size()
		match burden:
			"teeth","tide":
				_check(extra > 0,burden+" adds marks")
			"blood":
				_check(extra==1,"blood adds mark at low health")
			"stone","wane":
				_check(mob.radius>1,burden+" widens circles")
			"pack":
				_check(extra==0,"pack preserves geometry")
		if extra > 0:
			s.pos = mob.zones[0][0]
			_frames(s,60)
			_check(s.hp < 45,burden+" preview agrees with contact")
	for region in range(1,6):
		var s := _new()
		s.place = "dungeon%d" % region
		var mob := Encounters.create(s,"foe",Vector2.RIGHT,region,Catalog.TITANS[region])
		s.battle.mobs.append(mob)
		_frames(s,36)
		_check(mob.tell_total>=1.1 and mob.zones.size() > 0,"Titan warnings")
		var zone: Array = mob.zones[0]
		s.pos = zone[0]
		_frames(s,76)
		_check(s.hp < 100, "Titan marked strike")
		s.battle.by_kind[mob.name] = 1
		var entry := game.panel(s,"entry:"+mob.name)
		_check(entry.title == mob.name and entry.body.length() > 90, "Titan field guide")

func _mastery() -> void:
	for id: String in Catalog.WEAPONS:
		var s := _new()
		s.weapon = id
		s.bag[id] = 1
		s.mark.mastery = {id:5}
		var p := Vector2(2.3,0) if id=="spear" else Vector2.RIGHT
		for pos: Vector2 in [p,Vector2.RIGHT*2.9,Vector2.RIGHT*4.5,Vector2.LEFT]:
			var mob := Encounters.create(s,str(pos),pos,6,"Architect Construct")
			mob.stun = 3.0
			if id == "dagger":
				mob.combo = 3
			s.battle.mobs.append(mob)
		s.battle.chain = 2
		s.battle.chain_time = 0.5
		_frames(s,1,{"attack":true,"heavy":id=="bow","aim":Vector2.RIGHT})
		_frames(s,20)
		var first: Dictionary = s.battle.mobs[0]
		match id:
			"sword": _check(s.battle.mobs[3].hp < 500, "Sword sweep")
			"bow","staff": _check(s.battle.mobs[2].hp < 500,id+" hits third target")
			"hammer": _check(first.expose>0,"Hammer exposure")
			"spear": _check(s.stamina==100.0,"Spear gains 3 per tip target")
			"dagger": _check(first.combo==0,"Fourth knife rupture")

func _assist() -> void:
	for enabled in [false,true]:
		var s := _new()
		s.flags.assist = enabled
		_frames(s,1,{"guard":true})
		_check(is_equal_approx(s.battle.parry,0.24 if enabled else 0.12),"Assist parry")
		game.enter(s)
		s.companion = "garrett"
		_frames(s,1,{"guard":true})
		_check(is_equal_approx(s.battle.parry,0.288 if enabled else 0.144),"Garrett assist")
		game.enter(s)
		_frames(s,1,{"dodge":true})
		_check(is_equal_approx(s.battle.immune,0.26 if enabled else 0.16),"Assist roll")
		_check(s.stamina == 90,"Assist preserves cost")
		game.enter(s)
		s.companion = ""
		s.battle.mobs.append(Encounters.create(s,"id",Vector2.RIGHT,0,"Green Slime"))
		_frames(s,68)
		_frames(s,16,{"guard":true})
		_check((s.battle.echo == 1) == enabled,"Earlier parry succeeds only with assist")

func _fixed_replay(fps: int) -> PackedByteArray:
	var s := _new()
	s.battle.mobs.append(Encounters.create(s,"d",Vector2.RIGHT,5,"Reality Eater"))
	var credits := 0
	var n := 0
	for frame in 4*fps:
		credits += 60
		while credits >= fps:
			var input := {"attack":n%12 == 0, "heavy":n%69==0, "guard":n%79>=73}
			if n == 123:
				s.battle = bytes_to_var(var_to_bytes(s.battle))
			game.tick(s,DT,empty,input)
			n += 1
			credits -= fps
	return var_to_bytes([s.pos,s.hp,s.stamina,s.battle,s.bag,s.gold])

func _initialize() -> void:
	_echo()
	_assist()
	_tiers()
	_strata()
	_shapes()
	_mastery()
	var baseline := _fixed_replay(60)
	for fps in [30, 75, 120]:
		_check(_fixed_replay(fps) == baseline, "replay mismatch at %d" % fps)
	print("Combat advanced checks=",checks," failures=",failures)
	quit(int(failures>0))
