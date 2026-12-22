extends SceneTree
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Catalog = preload("res://combat/catalog.gd")
const Encounters = preload("res://combat/encounters.gd")
const Actors = preload("res://actors/atlas.gd")
const Mark = preload("res://mark/catalog.gd")
const Stock = preload("res://craft/stock.gd")
const Recipes = preload("res://craft/book.gd")
const DT := 1.0/60.0
var game := Combat.new()
var checks := 0
var failures := 0
var empty: Array[Vector2i] = []

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(message)

func _step(s: State, n: int, command: Dictionary = {}) -> void:
	for i in n:
		game.tick(s,DT,empty,command)

func _setup(id: String, level: int) -> State:
	var s := State.new()
	game.start(s)
	s.mode = "dungeon"
	s.place = "dungeon0"
	s.hp = 70
	s.weapon = id
	s.bag[id] = 1
	s.mark.mastery = {id:level}
	s.modifiers.crit = -1.0
	s.trade_fn = Stock.trade
	return s

func _trial(id: String, level: int) -> Dictionary:
	var s := _setup(id,level)
	var point := Vector2(1.0,0)
	var count := 1
	var stat: Dictionary = Catalog.WEAPONS[id]
	var mob := Encounters.create(s,id,point,0,"Architect Construct")
	mob.stun = 4.0
	mob.dir = Vector2.LEFT
	s.battle.mobs.append(mob)
	match id:
		"axe":
			mob.hp = 28
		"throwing":
			mob.p = Vector2(2,0)
		"shield":
			mob.expose = 1.0
		"whip":
			mob.p = Vector2(3,0)
			mob.tell = 0.7
			mob.tell_total = 0.7
			mob.active = true
			mob.stun = 0
		"wand","fists":
			s.battle.chain = 2
			s.battle.chain_time = 0.45
		"claws":
			count = 4
		"dual":
			mob.p = Vector2(3.1,0)
			_step(s,1,{"move":Vector2.RIGHT, "dodge":true})
			_check(is_equal_approx(s.battle.roll_cd,0.3) and s.battle.immune>0.22,"Paired roll")
			_step(s,12)
	var before: float = mob.hp
	for i in count:
		_step(s,1,{"attack":true,"aim":Vector2.RIGHT})
		_step(s,ceili(stat.windup / DT)+1)
		if i < count-1:
			_step(s,ceili(stat.recovery/DT))
	var hit: float = before - mob.hp
	var cost := 100-s.stamina
	var exposed: float = mob.expose
	var stun: float = mob.stun
	var wound: int = mob.get("wounds",0)
	var timer: int = mob.get("spirit_count",0)
	var enemy_x: float = mob.p.x
	var kick: float = s.pos.x
	var heal := s.hp-70
	s.battle = bytes_to_var(var_to_bytes(s.battle))
	_step(s,90)
	var follow := 0.0
	if not s.battle.mobs.is_empty():
		follow = before - float(s.battle.mobs[0].hp) - hit
	return {"hit":hit, "heal":heal, "follow":follow, "cost":cost, "expose":exposed, "stun":stun,
		"wounds":wound, "spirits":timer, "enemy_x":enemy_x, "kick":kick}

func _initialize() -> void:
	for id: String in Catalog.WEAPONS:
		_check(id in Actors.WEAPONS,id+" sprite")
		_check(id in Mark.WEAPONS,id+" Mark")
		_check(id in Stock.WEAPONS,id+" inventory")
		_check(id in Recipes.RECIPES,id+" craft source")
		if id in ["sword","bow","hammer","staff","spear","dagger"]:
			continue # advanced_test.gd covers the original six.
		var a := _trial(id,1)
		var b := _trial(id,5)
		_check(a.hit > 0.0 and b.hit > 0.0,id+" contact")
		match id:
			"axe":
				_check(a.hit >= 28 and b.cost == a.cost-8.0,"Axe finisher refund")
			"crossbow":
				_check(a.expose == 0 and b.expose > 1.0,"Crossbow exposure")
			"wand":
				_check(b.cost == a.cost-3.0 and b.hit>10.0,"Twin spark refund")
			"shield":
				var guard := _setup(id,1)
				_step(guard,1,{"guard":true})
				_check(is_equal_approx(guard.battle.parry,0.18) and b.hit > a.hit,"Buckler parry and riposte")
			"throwing":
				_check(b.hit > a.hit*1.3,"Knives range")
			"whip":
				_check(a.enemy_x == 3 and b.enemy_x == 2 and b.stun>0,"Whip interrupts and pulls")
			"claws":
				_check(a.wounds == 2 and b.wounds == 4 and b.follow>a.follow, "Claw wounds")
			"scythe":
				_check(a.heal == 3 and b.heal == 4,"Scythe harvest")
			"gun":
				_check(a.kick< -0.3 and b.kick == 0 and b.expose > 0, "Flintlock bracing")
			"fists":
				_check(a.stun > 0.0 and b.cost==a.cost-3.0,"Gauntlet refund")
			"totem":
				_check(a.spirits==1 and b.spirits==2 and b.follow==a.follow*2 and b.follow>0,"Spirit follow-up after hydration")
			"dual":
				var paired := _setup(id,1)
				_step(paired,1,{"guard":true})
				_check(not paired.battle.guard and b.hit > a.hit,"Paired weapons trade guard for mobility")
	print("Arsenal checks=",checks," failures=",failures)
	quit(int(failures>0))
