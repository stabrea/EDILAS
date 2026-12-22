extends SceneTree

const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Puzzles = preload("res://world/puzzles.gd")
const Body = preload("res://combat/space.gd")
const DIR := [Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT]
var failures := 0
var layouts := 0
var edges := 0
var checks := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			printerr(reason)

func _initialize() -> void:
	var s := State.new()
	var w := World.new()
	var start := Time.get_ticks_msec()
	_test_puzzles()
	_special_chambers()
	var hashes: Dictionary = {}
	var n := 100
	if OS.get_cmdline_user_args().has("--quick"):
		n = 3
	_check_strata(1 if n == 3 else 100)
	for i: int in n:
		s.seed_value = [0, -1, 1927, 1, 2147483647, -2147483647][i] if i < 6 else i * 4903 - 51597
		s.mode = "field"
		s.region = 0
		s.place = ""
		s.minute = 480
		s.flags["ritual"] = i % 2 == 0
		w.configure(s)
		check(w.spawn() == Vector2.ZERO and not w.tile(Vector2i.ZERO).solid, "unsafe origin")
		var by_id: Dictionary = {}
		for a: Dictionary in w.anchors:
			check(not by_id.has(a.id), "duplicate field id " + a.id)
			by_id[a.id] = true
			check(w.lookup(a.id) == a, "lookup " + a.id)
			check(w.region_at(a.p) == a.region, "wrong region at %s seed %s" % [a.id,s.seed_value])
		_field(w,s)
		if i == 0:
			_body(w,s)
		var fingerprint: Array = []
		for x: int in [-33,-32,-17,-16,-15,-1,0,15,16,17,33]:
			var p := Vector2i(x,-45)
			check(w.tile(p) == w.terrain(p), "negative corner %s" % p)
			fingerprint.append(w.tile(p))
		hashes[hash(fingerprint)] = true
		var hostiles := w.combat_spawns(Vector2i(0,0))
		for p: Vector2i in hostiles:
			check(p.length() > 12 and not w.tile(p).solid and not w.tile(p).protected,"spawn guard")
		for m: int in [359,360,361,362,363,1079,1080,1081,1082,1083]:
			s.minute = m
			w.schedule(s)
			var occupied: Dictionary = {}
			for a: Dictionary in w.atlas.residents:
				check(not w.tile(a.p).solid and w.tile(a.p).protected, "blocked NPC %s @ %s minute %s" % [a.id,a.p,m])
				check(not occupied.has(a.p), "NPC collision %s @ %s minute %s" % [a.id,a.p,m])
				occupied[a.p] = true
		for a: Dictionary in w.sites():
			if not a.kind in ["room","dungeon","shadow","rift"]:
				continue
			s.region = a.region
			s.mode = "room" if a.kind == "room" else "dungeon"
			s.place = a.id
			for floor_no: int in range(1,w.floors(s.place) + 1):
				s.floor_no = floor_no
				w.configure(s)
				_interior(w,s)
			s.mode = "field"
			w.configure(s)
		check(w.combat_spawns(Vector2i.ZERO) == hostiles, "transition changed field spawns")
		if i == 0:
			_profile(w)
			check(w.atlas.chunks.size() <= 100, "unbounded cache")
			for x: int in [-33,-32,-17,-16,-15,-1,0,15,16,17,33]:
				check(w.tile(Vector2i(x,-45)) == w.terrain(Vector2i(x,-45)), "chunk reload")
	print("WORLD seeds=",n," field_access_checks=",edges," pocket_layouts=",layouts,
		" distinct_fingerprints=",hashes.size()," assertions=",checks," failures=",failures,
		" elapsed_ms=",Time.get_ticks_msec() - start)
	quit(int(failures > 0))

func _field(w: World,s: State) -> void:
	# Flood only the road and its reserved shoulders. This proves access on
	# every chapter cap without assuming a player can break natural obstacles.
	var q: Array[Vector2i] = [Vector2i.ZERO]
	var seen := {Vector2i.ZERO:0}
	var k := 0
	while k < q.size():
		var p := q[k]
		k += 1
		for d: Vector2i in DIR:
			var t := p+d
			if not (t in w.atlas._safe or t in w.atlas._clearing):
				continue
			var cost := maxi(seen[p],w.region_at(t))
			if int(seen.get(t,7)) <= cost or w.terrain(t).solid:
				continue
			seen[t] = cost
			q.append(t)
	for x: int in 235:
		check(not w.terrain(Vector2i(x,0)).solid, "blocked road at x %s" % x)
	for a: Dictionary in w.anchors:
		var reached := false
		var p: Vector2i = a.p
		if a.kind in ["room","town"]:
			check(int(seen.get(p+Vector2i(0,2),7)) <= a.region, "blocked front door " + a.id)
			for dx: int in range(-1,2):
				for dy: int in range(-1,2):
					check(w.terrain(p + Vector2i(dx,dy)).solid, "footprint hole " + a.id)
		else:
			check(not w.terrain(p).solid if a.kind == "npc" else w.terrain(p).solid, "wrong interaction collision " + a.id)
		for d: Vector2i in DIR:
			for dist: int in [1,2]:
				if int(seen.get(p + dist * d,7)) <= a.region:
					reached = true
		check(reached,"gate cap blocks %s at %s seed %s" % [a.id,a.p,s.seed_value])
		edges += 1
	var drops := {}
	for p: Vector2i in w.atlas._props:
		for d: Vector2i in DIR:
			if int(seen.get(p+d,7)) == 0:
				drops[w.terrain(p).object] = true
	for id: String in ["tree","ore","herb","fish","bush"]:
		check(drops.has(id),"missing %s" % id)

func _interior(w: World,s: State) -> void:
	layouts += 1
	var q: Array[Vector2i] = [Vector2i(w.spawn())]
	var seen := {q[0]:true}
	check(not w.tile(q[0]).solid, "spawn in wall")
	var k := 0
	while k < q.size():
		var p := q[k]
		k += 1
		for d: Vector2i in DIR:
			var t := p+d
			if t in seen or w.tile(t).solid:
				continue
			seen[t] = true
			q.append(t)
	for a: Dictionary in w.anchors:
		var reached := false
		for d: Vector2i in DIR:
			if a.p + d in seen:
				reached = true
		check(reached,"blocked %s %s @ %s" % [s.place,s.floor_no,a.id])
	check(not w.lookup("exit").is_empty(),"no exit")
	if s.mode == "dungeon":
		for id: String in ["stairs","treasure","shrine"]:
			check(not w.lookup(id).is_empty(),"missing %s" % id)
		var foes := w.combat_spawns(q[0])
		check(foes.size() >= 2 and foes.size() <= 5,"foe count")
		for foe: Vector2i in foes:
			check(foe.distance_squared_to(q[0]) >= 16.0 and foe in seen,"foe stuck")
		var digest := hash(w.interior.cells)
		w.configure(s)
		check(hash(w.interior.cells) == digest,"floor changed on reload")

func _profile(w: World) -> void:
	var samples: Array[int] = []
	var begin := Time.get_ticks_usec()
	for i: int in 140:
		var started := Time.get_ticks_usec()
		w.tile(Vector2i(i*16, -112))
		samples.append(Time.get_ticks_usec()-started)
	samples.sort()
	print("WORLD cold 16x16 us p50=",samples[70]," p95=",samples[133]," p99=",samples[138],
		" max=",samples[139]," total_us=",Time.get_ticks_usec()-begin)
	begin = Time.get_ticks_usec()
	for i: int in 100000:
		w.tile(Vector2i(2180 + (i & 15), -104))
	print("WORLD 100k warm reads us=",Time.get_ticks_usec() - begin)

func _special_chambers() -> void:
	var s := State.new()
	var w := World.new()
	s.mode = "dungeon"
	s.region = 0
	s.place = "dungeon0"
	s.floor_no = 5
	w.configure(s)
	check(w.lookup("spirit").is_empty(),"premature spirit")
	s.flags.ritual = true
	w.configure(s)
	check(not w.lookup("spirit").is_empty(),"missing spirit")
	s.region = 3
	s.floor_no = 3
	s.place = "rift"
	s.flags.rift_tier = 199
	w.configure(s)
	check(w.combat_spawns(Vector2i.ZERO).size() >= 2,"premature rift silence")
	s.flags.rift_tier = 200
	w.configure(s)
	check(w.combat_spawns(Vector2i.ZERO).is_empty(),"enemies in final chamber")

func _test_puzzles() -> void:
	var puzzle := Puzzles.new()
	var states := 0
	for rule: int in 6:
		for n: int in 6:
			var goal := puzzle._goal(rule,n)
			var q: Array[int] = [puzzle._initial(rule,n)]
			var k := 0
			check(q[0] != goal,"pre-solved puzzle")
			while k < q.size() and k < 128:
				var at := q[k]
				k += 1
				if at == goal:
					continue
				var moves := puzzle._moves(rule,at,goal)
				var guide := puzzle._hint(rule,at,goal)
				check(guide in moves,"dead end %s %s %s" % [rule,n,at])
				check(not puzzle._reading(rule,at,goal).is_empty(),"empty reading")
				states += 1
				for dest: int in moves.values():
					if dest not in q:
						q.append(dest)
			check(goal in q and k < 128,"unreachable target")
	var s := State.new()
	s.mode = "dungeon"
	s.place = "rift"
	s.near_fn = func(id: String) -> bool: return id == "shrine"
	for tier: int in range(1,201):
		s.flags.rift_tier = tier
		for f: int in range(1,4):
			s.floor_no = f
			check(not puzzle.solved(s),"duplicate puzzle id")
			for i: int in 16:
				if puzzle.solved(s):
					break
				var panel := puzzle.panel(s,"shrine")
				check(not panel.rows.is_empty(),"no moves")
				puzzle.act(s,"guide")
			check(puzzle.solved(s),"broken automatic move")
			puzzle.act(s,"reset")
			check(puzzle.solved(s),"allowed reset after success")
	print("PUZZLE reachable_nonterminal_states=",states," distinct_rift_clears=",600)

func _body(w: World,s: State) -> void:
	s.block_fn = func(p: Vector2i) -> bool:
		return w.tile(p).solid or w.tile(p).region > s.unlocked
	for a: Dictionary in w.anchors:
		if a.kind in ["room","town"]:
			s.unlocked = a.region
			for d: Vector2i in DIR:
				var outside := Vector2(a.p + 2 * d)
				check(Body.fits(s,outside), "blocked entry " + a.id)
				var moved := Body.move_safe(s,outside,Vector2(-d) * 6.0)
				check(moved.distance_to(outside) < 0.4, "swept through " + a.id)
	for region: int in 7:
		s.unlocked = region
		var pos := Body.move_safe(s,Vector2.ZERO,Vector2(234,0))
		check(pos.x >= 24 + 34 * region, "road ends too early %s" % region)
		check(w.tile(Vector2i(pos.round())).region == region,"wrong cap")
		if region < 6:
			check(pos.x < 32 + region * 34, "bypassed region lock")
	s.block_fn = Callable()

func _check_strata(samples: int) -> void:
	var s := State.new()
	var w := World.new()
	var puz := Puzzles.new()
	s.mode = "dungeon"
	s.place = "strata"
	s.near_fn = func(id: String) -> bool: return id == "shrine"
	check(w.floors("strata") == 120 and w.floors("dungeon0") == 5,"mine boundaries")
	var seen_text := {}
	var unique_layouts := {}
	var times: Array[int] = []
	for seed_index: int in samples:
		s.seed_value = 1927 if seed_index == 0 else -31381 + seed_index * 877
		s.cycle = seed_index % 4
		s.flags.clear()
		for f: int in range(6,121):
			s.floor_no = f
			s.region = World.strata_region(f)
			s.unlocked = s.region
			var start := Time.get_ticks_usec()
			w.configure(s)
			times.append(Time.get_ticks_usec() - start)
			var stamp := "deep gallery %d/%d" % [s.seed_value,f]
			check(w.interior is World.Strata,stamp + " not a stratum")
			check(w.lookup("ledger").get("text","") == World.strata_text(f),stamp + " missing text")
			if seed_index == 0:
				check(not seen_text.has(World.strata_text(f)),stamp+" repeated ledger")
				seen_text[World.strata_text(f)] = true
				unique_layouts[hash(w.interior.cells)] = true
				check(not puz.solved(s),stamp + " cross-floor shrine")
				for i: int in 12:
					puz.act(s,"guide")
					if puz.solved(s): break
				check(puz.solved(s),stamp + " unsolvable")
			var sentries := 0
			for p: Vector2i in w.combat_spawns(Vector2i.ZERO):
				if w.tile(p).get("sentinel",false):
					sentries += 1
			check(sentries == 1,stamp + " sentinels")
			var deep := w.interior as World.Strata
			var rock := w.tile(deep.breach)
			check(rock.object == "ore" and rock.solid and rock.get("cave_in",false),stamp + " no breach")
			var sides := 0
			for d: Vector2i in DIR:
				if not w.tile(deep.breach+d).solid:
					sides += 1
			check(sides == 2,stamp+" shortcut has %d openings" % sides)
			_interior(w,s)
	times.sort()
	print("STRATA seeds=",samples," galleries=",times.size()," distinct_first_seed_layouts=",unique_layouts.size(),
		" ledgers=",seen_text.size()," generation_us_p50=",times[floori(times.size()*.50)],
		" p95=",times[floori(times.size()*.95)]," p99=",times[floori(times.size()*.99)])
	check(unique_layouts.size()==115 and seen_text.size()==115,"missing deep galleries")
