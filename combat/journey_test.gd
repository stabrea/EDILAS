extends SceneTree
## Representative encounters from generated entries. No teleport or damage injection.
## This checks the combat module with isolated, disclosed level/gear assumptions.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Combat = preload("res://combat/combat.gd")
const Catalog = preload("res://combat/catalog.gd")
const Space = preload("res://combat/space.gd")
const Stock = preload("res://craft/stock.gd")
const DT := 1.0/60.0
var game := Combat.new()
var globe := World.new()
var failures := 0
var checks := 0
var costs: Array[int] = []
var hits_received := 0
var ticks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 10:
			printerr("Failure ",label)

func _travel(region: int, floor_no: int, weapon: String, difficulty: int) -> void:
	var s := State.new()
	s.seed_value = 1927
	s.mode = "dungeon"
	s.place = "dungeon%d" % region
	s.region = region
	s.floor_no = floor_no
	s.difficulty = difficulty
	s.level = 1 + region * 7
	s.block_fn = func(cell: Vector2i) -> bool: return globe.tile(cell).solid
	s.trade_fn = Stock.trade
	game.start(s)
	globe.configure(s)
	s.bag[weapon] = 1
	s.weapon = weapon
	s.pos = globe.spawn()
	game.enter(s)
	var points := globe.combat_spawns(Vector2i(s.pos))
	var start := s.pos
	var frames := 0
	var furthest := 0.0
	var label := "%s %d / %d %s" % [s.place,s.floor_no,difficulty,weapon]
	var kills := 0
	while frames < 1800 and s.hp > 0.0:
		var next := Vector2(points[0])
		var threat: Dictionary = Space.nearest(s, s.pos, 8.0)
		if threat:
			next = threat.p
		var near := s.pos.distance_to(next)
		var reach := 5.0 if weapon == "bow" else 1.25
		if weapon not in ["sword","hammer","bow"]:
			# Approach to five tiles even for very long range gear. Gun recoil
			# can otherwise slide the shooter back to the entry pad.
			reach = minf(5.0, 0.83 * float(Catalog.WEAPONS[weapon].reach))
		var command := {"attack":near <= reach,"move":s.pos.direction_to(next) if near > reach else Vector2.ZERO}
		# Paired blades trade guard for a dodge, so save energy for it.
		if weapon == "dual" and s.stamina < 18.0:
			command.attack = false
		if threat and float(threat.tell) > 0.0 and float(threat.tell) < 0.06:
			if weapon == "dual":
				command.attack = false
				command.dodge = true
				command.move = s.pos.direction_to(next).orthogonal()
			else:
				command.guard = true
		var before := Time.get_ticks_usec()
		game.tick(s,DT,points,command)
		costs.append(Time.get_ticks_usec()-before)
		frames += 1
		furthest = maxf(furthest,s.pos.distance_to(start))
		if s.battle.hurt == 0.2:
			hits_received += 1
		if s.battle.kills > 0:
			kills = s.battle.kills
			break
	ticks += frames
	check(kills >= 1 and game.cleared(s) and furthest > 1.0,
		label + " at %s HP=%.1f steps=%d" % [s.pos,s.hp,frames])
	check(s.hp > 0 and s.gold > 90,label + " reward or defeat")
	# Check the same bodies after a view transition using real cleared IDs.
	game.enter(s)
	game.tick(s,DT,points,{})
	check(s.battle.mobs.size() == points.size()-kills,label+" incorrect return count")

func _initialize() -> void:
	var roster: Array = Catalog.WEAPONS.keys() if "--all" in OS.get_cmdline_user_args() else ["sword","hammer","bow"]
	for weapon: String in roster:
		for difficulty: int in 3:
			for region: int in 7:
				for floor_no: int in range(1,globe.floor_count(region)+1):
					_travel(region,floor_no,weapon,difficulty)
	costs.sort()
	var n := costs.size()
	print("Combat journeys checks=",checks," failures=",failures," ticks=",ticks,
		" hits taken=",hits_received," CPU tick us median=",costs[n>>1],
		" p95=",costs[floori(n*0.95)]," p99=",costs[floori(n*0.99)]," max=",costs.back())
	quit(int(failures>0))
