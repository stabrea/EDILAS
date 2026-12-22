extends SceneTree

const Arena = preload("res://arena/arena.gd")
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Fighter = preload("res://arena/fighter.gd")
const Catalog = preload("res://combat/catalog.gd")
const DT := 1.0 / 60.0
const LEVELS := {"slime":2,"harvest":4,"blight":8,"stone":12,"kraken":17,"wyrm":21,"sovereign":25,"source":31,"marcus":1,"grimm":12,"steel":21,"wanderer":25,"herald":30}
var arena := Arena.new()
var errors: Array[String] = []
var count := 0

func _init() -> void:
	cases()
	physics()
	counters()
	finale()
	weapons()
	routes()
	print("Arena checks ", count, " failures ", errors.size())
	for msg: String in errors:
		push_error(msg)
	quit(0 if errors.is_empty() else 1)

func check(condition: bool, msg: String) -> void:
	count += 1
	if not condition and not errors.has(msg):
		errors.append(msg)

func fresh(id: String, difficulty: int = 1, weapon: String = "sword") -> State:
	var s := State.new()
	s.weapon = weapon
	s.level = LEVELS[id]
	s.bag = {weapon:1}
	s.mode = "arena"
	s.place = id
	s.difficulty = difficulty
	arena.enter(s, id)
	return s

func cases() -> void:
	var s := fresh("harvest")
	var a: Dictionary = s.arena
	var life: float = a.life
	arena.tick(s, DT, {"attack":true})
	check(s.stamina < 100 and a.life == life, "Startup damage or no cost")
	for i: int in 32:
		arena.tick(s, DT, {})
	check(a.life == life, "Sword damaged out of range")
	a.x = a.bx - 47.0
	arena.tick(s, DT, {"attack":true})
	for i: int in 7:
		arena.tick(s, DT, {})
	check(a.life < life, "Sword failed at correct range")
	life = a.life
	for i: int in 8:
		arena.tick(s, DT, {})
	check(a.life == life, "Hit counted twice")
	arena.tick(s, 0.0, {"jump":true})
	check(a.grounded, "Moved during pause")
	for id: String in Patterns.FOES:
		s = fresh(id)
		for phase: int in range(1, 1 + Patterns.SCORES[id].size()):
			var score: Array = Patterns.SCORES[id][phase-1]
			check(not score.is_empty(), id + " missing score")
			for move: String in score:
				a = s.arena
				a.phase = phase
				a.move = move
				var times := Patterns.timing(a, 1)
				check(times.x >= 0.59 and times.z >= 1.0, move + " too fast")
				Patterns.aim(a)
				check(not a.zones.is_empty(), move + " no geometry")
				for rect: Rect2 in a.zones:
					check(rect.has_area(), move + " invalid rectangle")
	s = fresh("harvest")
	for i: int in 180:
		if s.arena.state == "tell" and s.arena.until < 0.08:
			break
		arena.tick(s, DT, {})
	check(s.arena.state == "tell", "Missing tell")
	var saved := var_to_bytes([s.arena, s.hp, s.stamina, s.battle])
	for i: int in 12:
		arena.tick(s, DT, {"guard":true})
	check(s.hp == 100 and s.arena.counter > 0, "Timed parry")
	var loaded: Array = bytes_to_var(saved)
	s.arena = loaded[0]
	s.hp = loaded[1]
	s.stamina = loaded[2]
	s.battle = loaded[3]
	for i: int in 60:
		arena.tick(s, DT, {})
	check(s.hp == 85, "Restoring active hit window should hit once")
	s = fresh("slime")
	for i: int in 600:
		arena.tick(s, DT, {"attack":true,"move":Vector2.RIGHT})
	var prev := s.arena.duplicate(true)
	var other := fresh("slime")
	other.arena = bytes_to_var(var_to_bytes(prev))
	other.battle = s.battle.duplicate(true)
	other.stamina = s.stamina
	other.hp = s.hp
	for i: int in 120:
		arena.tick(s, DT, {"jump":i==30,"move":Vector2.LEFT})
		arena.tick(other, DT, {"jump":i==30,"move":Vector2.LEFT})
	check(other.arena == s.arena and other.hp == s.hp, "Replay after restoration")

func routes() -> void:
	for id: String in Patterns.FOES:
		var s := fresh(id, 0)
		var duration := run(s, false)
		check(s.arena.outcome == "won", "Story assist stalled " + id)
		var normal := fresh(id)
		var other := run(normal, true)
		check(normal.arena.outcome == "won", "Normal failed " + id)
		check(normal.hp == normal.max_hp and normal.arena.posture == 100.0, "No-hit failed " + id)
		print(id, " assist ", duration, "s, normal ", other, "s, ", normal.arena.outcome,
			" HP ", normal.hp, " posture ", normal.arena.posture)
	for weapon: String in Catalog.WEAPONS:
		for difficulty: int in range(3):
			var s := fresh("harvest", difficulty, weapon)
			run(s, difficulty > 0)
			check(s.arena.outcome == "won", "Build failed %s %d" % [weapon, difficulty])

func run(s: State, manual: bool) -> float:
	var a: Dictionary = s.arena
	for frame: int in 60 * 105:
		var input := {"attack":true}
		if manual:
			var distance: float = a.bx - a.x
			if absf(distance) > 35.0:
				input.move = Vector2(signf(distance), 0)
			if a.state == "tell" and a.until <= 0.071:
				if s.weapon == "dual" or Patterns.MOVES[a.move][1] in ["low", "cry", "blow", "flood", "mirror"]:
					input.dodge = true
				else:
					input.guard = true
			if a.state == "strike" and not a.connected:
				input.move = Vector2.ZERO
		if s.weapon=="dual" and manual and s.stamina <= 22.0:
			input.attack = false
		var result := arena.tick(s, DT, input)
		if result:
			check(arena.tick(s, DT, {}) == result, "Terminal result changed " + a.id)
			break
	return snappedf(a.time, 0.01)

func physics() -> void:
	for hz: int in [30,60,120]:
		var dt := 1.0 / hz
		var s := fresh("slime")
		var a := s.arena
		var apex := Patterns.GROUND
		for i: int in hz:
			arena.tick(s, dt, {"jump": i == 0})
			apex = minf(a.y,apex)
		check(absf(apex - 195.0) < 5.0, "Jump height %d" % hz)
		check(a.grounded and a.y == Patterns.GROUND, "Ground after jump %d" % hz)
		s = fresh("harvest")
		a = s.arena
		var safe := Patterns.ledges(a)[0]
		a.x = safe.get_center().x
		for i: int in hz:
			arena.tick(s, dt, {"jump": i == 0})
		check(a.y == safe.position.y and a.grounded, "Land on platform %d" % hz)
		for i: int in hz:
			arena.tick(s, dt, {"move":Vector2.DOWN})
		check(a.grounded and a.duck and a.y == Patterns.GROUND, "Drop and crouch %d" % hz)
		var tired := fresh("slime")
		tired.stamina = 0.0
		arena.tick(tired, dt, {"attack":true,"dodge":true})
		check(tired.arena.dash == 0.0 and tired.arena.action == "", "Action without stamina")
		s = fresh("steel")
		a = s.arena
		var left := Patterns.bounds(a).x
		var right := Patterns.bounds(a).y
		for i: int in 5 * hz:
			var drift := Vector2.LEFT if i < 2 * hz else Vector2.RIGHT
			arena.tick(s, dt, {"move":drift, "dodge":i % hz == 0})
			if a.x < left or a.x > right or a.camera > 156.0 or a.camera < 0.0:
				check(false, "Bounds crossed %d" % hz)
				break
	var s := fresh("wyrm")
	for i: int in 28:
		arena.tick(s, DT, {"jump":i == 0 or i == 26})
	check(s.arena.jumps == 2 and s.arena.vy < 0.0, "C-rank second jump")
	arena.tick(s, DT, {"move":Vector2.DOWN, "attack":true})
	check(s.arena.plunge and s.arena.vy >= 500, "Air plunge start")
	for i: int in 25:
		arena.tick(s, DT, {})
	check(s.arena.grounded and s.arena.struck, "Air plunge resolves")
	s = fresh("stone")
	arena.tick(s, DT, {"jump":true})
	for i: int in 8:
		arena.tick(s, DT, {})
	arena.tick(s, DT, {"jump":true})
	check(s.arena.jumps == 1, "Pre-C rank extra jump")
	s.arena.x = Patterns.bounds(s.arena).x
	arena.tick(s, DT, {"jump":true})
	check(s.arena.vx > 0.0 and s.arena.jumps == 2, "Wall jump")
	arena.tick(s, DT, {"dodge":true,"move":Vector2.RIGHT})
	check(s.arena.dash > 0.0 and not s.arena.air_dodge, "Aerial roll")

func _windup(s: State, id: String, move: String) -> Dictionary:
	var a := s.arena
	check(a.id == id, "Wrong fixture setup")
	a.move = move
	a.times = Patterns.timing(a, s.difficulty)
	Patterns.aim(a)
	a.span = a.times.x
	a.until = 0.07
	a.state = "tell"
	return a

func counters() -> void:
	for k: String in ["whip","scream","snare","thread","trident","erasure","breach","edict"]:
		var s := fresh("harvest")
		var a := _windup(s, "harvest", "geyser" if k == "trident" else k)
		for frame: int in 32:
			arena.tick(s, DT, {"dodge":frame == 3,"move":Vector2.ZERO})
		check(s.hp == s.max_hp, "Roll " + k)
	var low := fresh("harvest")
	_windup(low, "harvest", "whip")
	low.arena.until = 0.33
	for i: int in 55:
		arena.tick(low, DT, {"jump":i==0})
	check(low.hp == 100.0, "Jump did not clear vine whip")
	var high := fresh("kraken")
	_windup(high, "kraken", "eye")
	for i: int in 45:
		arena.tick(high, DT, {"move":Vector2.DOWN})
	check(high.hp == 100.0, "Crouch did not clear eye beam")
	var s := fresh("blight")
	_windup(s, "blight", "scream")
	s.hp = 1.0
	for i: int in 10:
		arena.tick(s, DT, {})
	check(s.hp == 0.0 and s.arena.outcome == "lost", "Lethal strike not latched")
	s = fresh("blight")
	s.mark.imprint = "shield"
	_windup(s, "blight", "scream")
	for i: int in 12:
		arena.tick(s, DT, {"imprint":true})
	check(s.hp == 100.0 and s.battle.shield == 2, "Repeated Earth Shield")
	check(s.battle.imprint_cd > 58.0, "Cooldown did not persist")
	s = fresh("marcus")
	s.mark.imprint = "shield"
	arena.tick(s, DT, {"imprint":true})
	check(not s.battle.has("shield"), "Powers in duel")
	s = fresh("marcus")
	var starting_hp := s.hp
	for i: int in 4800:
		if arena.tick(s, DT, {}) == "lost":
			break
	check(s.hp == starting_hp and s.arena.foe_rounds == 2 and s.arena.outcome == "lost", "Duel is nonlethal")
	# A wind-up that finishes on the boss's lethal frame must interrupt it.
	s = fresh("harvest")
	var a := _windup(s, "harvest", "whip")
	s.hp = 1.0
	a.phase = 3
	a.life = 1.0
	a.x = a.bx - 34.0
	a.ward = false
	a.until = 0.010
	a.action = "attack"
	a.t_action = 0.09
	a.duration = 0.3
	a.windup = 0.1
	a.range = 46.0
	arena.tick(s, DT, {})
	check(a.state == "death" and s.hp == 1.0, "Simultaneous death priority")
	for i: int in 92:
		arena.tick(s, DT, {"attack":true})
	check(a.outcome == "won" and s.sounds.count("kill")==1, "Victory vignette repeated")

func finale() -> void:
	for weapon: String in Catalog.WEAPONS:
		var test := fresh("source",1,weapon)
		for frame: int in 111:
			arena.tick(test,DT,{})
		check(test.arena.move == Patterns.MIRROR[weapon], "Incorrect mimic " + weapon)
	var s := fresh("source")
	var a := s.arena
	a.ward = false
	Fighter.damage_boss(a, 1000000.0,"")
	arena.tick(s, DT, {})
	check(a.phase == 2 and a.life > 0.0, "Overkill bypassed source phase")
	a.phase = 4
	a.state = "rest"
	a.ward = false
	a.seals = 0
	Fighter.damage_boss(a, 1000000.0,"")
	check(a.life > 0.0 and a.seals == 0, "Poison bypassed chord")
	arena.tick(s,DT,{"imprint":true})
	check(a.seals == 5 and a.iframes > 1.0 and a.confluence > 0.0, "Artifact call during Silence")
	s = fresh("sovereign")
	a = s.arena
	a.x = Patterns.ledges(a)[0].get_center().x
	_windup(s, "sovereign", "tear")
	for i: int in 10:
		arena.tick(s, DT, {})
	check(Patterns.ledges(a).size() == 1, "Erased platform remained")
	a.phase = 3
	a.bx = 225.0
	a.state = "rest"
	a.until = 0.01
	arena.tick(s, DT, {})
	check(a.bx > Patterns.WIDTH/2.0 and Patterns.reflected(a), "Reflection did not exchange")
	for id: String in ["stone","kraken","wyrm"]:
		var ground := _strike(id,false)
		var targeted := _strike(id,true)
		check(targeted > 1.9 * ground, "Weak point " + id)

func _strike(id: String, target: bool) -> float:
	var s := fresh(id)
	var a := s.arena
	a.phase = 3
	a.state = "rest"
	a.ward = false
	a.x = a.bx - 31.0
	a.range = 53.0
	a.action = "attack"
	if target:
		a.y = Patterns.weak_point(a).y + 20.0
	Fighter._connect(s)
	return a.maximum - a.life

func weapons() -> void:
	check(Catalog.WEAPONS.size() == 18, "D09 equipment count")
	for weapon: String in Catalog.WEAPONS:
		for mastery: int in [1,5]:
			var s := fresh("source",1,weapon)
			s.mark = {"mastery":{weapon:mastery}}
			s.hp = 60.0
			s.stamina = 62.0
			var a := s.arena
			a.ward = false
			a.bx = 520.0
			a.x = a.bx - 28.0
			a.facing = 1
			# Verify reach from the catalog with a real start-up, then put
			# the boss just beyond that reach for a no-contact test.
			Fighter._attack(s,false,false)
			var edge: float = a.bx - float(a.range) - Fighter.boss_box(a).size.x * 0.5
			a.x = edge - 1.0
			Fighter._connect(s)
			check(a.life == a.maximum and a.attack_count == 0, "Miss outside reach " + weapon)
			a.x = edge + 0.5
			Fighter._connect(s)
			check(a.life < a.maximum and a.attack_count == 1, "Miss inside reach " + weapon)
			a.x = a.bx - 29.0
			var old: float = a.life
			a.combo = 2
			a.combo_time = 0.72
			Fighter._connect(s)
			check(a.life < old, "Follow-up " + weapon)
			match weapon:
				"axe":
					a.phase = 4
					a.seals = 5
					a.life = floorf(a.maximum * 0.22)
					old = a.life
					Fighter._connect(s)
					check(old-a.life >= floorf(Catalog.damage(s)*1.49), "Execution")
				"crossbow":
					check(a.snared > 0.0 and (a.expose > 0.0) == (mastery == 5), "Pin and mastery")
				"wand":
					check(a.echoes.size()==1 and a.echoes[0].kind=="Spark", "Twin spark")
				"throwing":
					check(old-a.life >= floorf(Catalog.damage(s)*1.38), "Knife fan")
				"shield":
					arena.tick(s, DT, {"guard":true})
					check(a.guard and a.parry > 0.12, "Shield parry window")
				"whip":
					check(a.bx < 520, "Whip draw")
				"claws":
					check(a.bleeding > 2.9 and a.wounds == 2,"Claw wound stack")
					Fighter._connect(s)
					check(a.wounds == (3 if mastery == 5 else 2),"Mastered claws")
					old = a.life
					Fighter._lingering(a,0.76)
					check(a.life < old,"Bleed tick")
				"scythe":
					check(s.hp == (70.0 if mastery == 5 else 66.0), "Harvest drain")
				"gun":
					check((a.move_lock > 0.0) == (mastery < 5), "Flintlock recoil")
				"fists":
					check(a.stunned > 0.0,"Fist stagger")
				"totem":
					check(a.echoes.size() == (4 if mastery == 5 else 2),"Spirit count")
					old = a.life
					Fighter._lingering(a,0.6)
					check(a.echoes.is_empty() and a.life < old,"Spirit ownership")
				"dual":
					arena.tick(s, DT, {"guard":true})
					check(not a.guard,"Dual guard unavailable")
					arena.tick(s, DT, {"dodge":true})
					check(a.iframes >= 0.30 and a.dash_cd <= 0.30,"Dual dodge")
		# Challenge the finale with every class on normal without changing
		# weapon or injecting character positions, state or damage.
		var final_battle := fresh("source",1,weapon)
		run(final_battle,true)
		check(final_battle.arena.outcome == "won" and final_battle.arena.seals == 5,"Finale " + weapon)
