extends SceneTree
## ./godot --headless --path . --script res://tests/archive_test.gd
## Each run creates new disposable slots. Never opens the player's saves.

const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const Workshop = preload("res://craft/workshop.gd")
const World = preload("res://world/world.gd")
const Patterns = preload("res://arena/patterns.gd")
const Stock = preload("res://craft/stock.gd")
const Glyphs = preload("res://mark/glyphs.gd")
const Kitchen = preload("res://kitchen/kitchen.gd")

var db: Archive
var folder: String
var assertions := 0
var failures := 0

func _initialize() -> void:
	# Fail closed on script errors before all phases finish.
	quit(1)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--probe":
		_probe(args[1])
		return
	folder = "archive_" + Crypto.new().generate_random_bytes(12).hex_encode()
	db = Archive.new(folder)
	if DirAccess.dir_exists_absolute(db._directory):
		return
	_slots()
	_reopen_process()
	_stale()
	_reject_invalid()
	_recovery()
	_compatibility()
	_benchmark()
	if "--integrated" in args:
		_check(_integration(), "integrated session checks completed")
	if "--integrated" in args or "--phases" in args:
		_check(_phases(), "all authored arena phases resumed")
		_check(_kits(), "arsenal, glyphs and stove resumed")
	if "--depth" in args:
		_check(_depth(), "long-running strata checks completed")
	if "--stress" in args:
		_check(_stress(), "large map snapshot retained")
	if failures == 0:
		_cleanup()
	print("Archive checks: %d, failures: %d" % [assertions, failures])
	quit(0 if failures == 0 else 1)

func _check(test: bool, label: String) -> void:
	assertions += 1
	if not test:
		failures += 1
		push_error("Failed: %s | %s" % [label, db.error])

func _fixture(slot: int) -> State:
	var s := State.new()
	s.slot = slot
	s.seed_value = -91 * slot
	s.day = 12
	s.minute = 1381
	s.elapsed = 321.123456
	s.clock = 0.3
	s.weather = "rain"
	s.pos = Vector2(-13.625, 18.25)
	s.facing = Vector2(-1, 0)
	s.region = 2
	s.chapter = 3
	s.unlocked = 2
	s.hp = 81.75
	s.stamina = 59.5
	s.exposure = 13.0
	s.gold = 685
	s.level = 4
	s.xp = 3
	s.bag = {"seed": 16, "sword": 1, "stew@1": 1}
	s.blocks = {Vector2i(-1, 0): ["floor", "wall", "iron_beam", "roof"]}
	s.flags = {"betrayal": "trial"}
	s.story = {"journal": [1, 2], "cutscene": {"page": 2}}
	s.social = {"martha": {"talk": 12, "hearts": 5, "stock": {"seed": 3}}}
	s.craft = {"jobs": {Vector2i(-2, 1): {"due": 411.1, "ready": 0}}, "buffs": ["stew@1"]}
	s.mark = {"daily": {"id": "gather", "day": 12}, "board": [0, 3, 7]}
	s.battle = {"mobs": [{"p": Vector2(1, -7), "hp": 14.5, "dir": Vector2.LEFT}]}
	s.battle.fx = [{"hue": Color("ffe496"), "life": 0.42}]
	var shapes: Array[Rect2] = [Rect2(2, 2, 4, 8)]
	s.arena = {"turn": 5, "boss_hp": 77, "zones": shapes, "attack": Vector3(1, 2, 3)}
	s.travel = {"outside": Vector2(-12, -4), "origin": 2, "floor:dungeon2": 2}
	s.visited = {Vector2i(-20, 5): true}
	s.depleted = {"0:10": 2}
	s.claimed = {"harvest": true}
	s.modifiers = {"damage": 1.25}
	s.notify("Transient")
	s.sound("coin")
	s.mod_fn = func(_s: State, _key: String) -> float: return 91.0
	return s

func _slots() -> void:
	_check(db.summary(1) == "Empty" and not db.occupied(2), "fresh slots")
	_check(not Archive.new("../slots").write(_fixture(1)), "no directory traversal")
	_check(not db.write(_fixture(13)) and db.read_slot(0) == null, "invalid slot")
	for n: int in range(1, 4):
		_check(db.write(_fixture(n)), "initial write %d" % n)
		_check(db.occupied(n), "slot occupied %d" % n)
	for n: int in range(4, Archive.SLOT_COUNT + 1):
		_check(db.write(_fixture(n)) and db.read_slot(n).slot == n, "extra branch %d" % n)
	var before1 := FileAccess.get_file_as_bytes(db._path(1, 0))
	var before3 := FileAccess.get_file_as_bytes(db._path(3, 0))
	var s := _fixture(2)
	var modes := ["field", "room", "dungeon", "arena"]
	for i: int in 4:
		s.mode = modes[i]
		s.place = ["", "home", "dungeon2", "stone"][i]
		if s.mode == "arena":
			s.travel.encounter = {"mode": "dungeon", "place": "dungeon2", "region": 2, "floor": 2,
				"pos": s.pos, "boss": "stone", "again": false, "hp": s.hp, "energy": s.stamina}
		s.minute += 1
		s.craft.jobs[Vector2i(-2, 1)].ready = [0, 5, 3, 0][i]
		_check(db.write(s), "save %s" % s.mode)
		var other := Archive.new(folder)
		var restored := other.read_slot(2)
		_check(restored != null, "independent reopen %s" % s.mode)
		if restored == null:
			continue
		for prop: Dictionary in s.get_property_list():
			if prop.name == "messages":
				break
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_check(s.get(prop.name) == restored.get(prop.name), "%s · %s" % [s.mode, prop.name])
		_check(restored.messages.is_empty() and restored.sounds.is_empty() and not restored.mod_fn.is_valid(), "no transient state")
		restored.social.martha.hearts = 0
		_check(s.social.martha.hearts == 5, "unaliased hydration")
	_check(db.summary(2).contains("Day 12"), "summary")
	_check(FileAccess.get_file_as_bytes(db._path(1, 0)) == before1 and not FileAccess.file_exists(db._path(1, 1)), "slot one byte identity")
	_check(FileAccess.get_file_as_bytes(db._path(3, 0)) == before3 and not FileAccess.file_exists(db._path(3, 1)), "slot three byte identity")

func _probe(name: String) -> void:
	# This branch is read-only and restricted to this test's disposable names.
	if name.length() != 32 or not name.begins_with("archive_") or not name.substr(8).is_valid_hex_number():
		return
	var copy := Archive.new(name).read_slot(2)
	if copy == null or copy.slot != 2 or copy.gold != 685 or copy.minute != 1385:
		return
	if copy.mode != "arena" or copy.bag.seed != 16 or copy.travel.encounter.boss != "stone":
		return
	print("Reopened slot 2 in a new Godot process")
	quit(0)

func _reopen_process() -> void:
	var output: Array = []
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/archive_test.gd", "--", "--probe", folder])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	_check(code == 0 and "Reopened slot 2" in str(output), "new Godot process reopened slot 2")

func _stale() -> void:
	var session_a := db.read_slot(12)
	var session_b := Archive.new(folder).read_slot(12)
	session_a.day += 1
	_check(db.write(session_a), "advance loaded branch")
	session_b.day += 20
	_check(not db.write(session_b) and db.read_slot(12).day == 13, "stale state cannot roll back newer save")
	session_a.slot = 11
	_check(not db.write(session_a) and db.read_slot(11).day == 12, "slot reassignment rejected")

func _reject_invalid() -> void:
	var s := _fixture(1)
	var path := db._path(1, 0)
	var original := FileAccess.get_file_as_bytes(path)
	for bad: Variant in [NAN, INF, -INF, Vector2(NAN, 0), Color(1, 1, 1, NAN), Rect2(1, 2, INF, 4), RefCounted.new(), Callable(self, "_cleanup")]:
		s.flags.bad = bad
		_check(not db.write(s) and not db.error.is_empty(), "unsafe variant %d" % typeof(bad))
	s.flags.bad = s.flags
	_check(not db.write(s), "cycle")
	s.flags.erase("bad")
	s.bag.wood = -1
	_check(not db.write(s), "negative stack")
	s.bag.erase("wood")
	s.mode = "arena"
	s.place = "stone"
	_check(not db.write(s), "arena must have a return frame")
	s.mode = "room"
	s.place = "missing"
	_check(not db.write(s), "unknown interior")
	s.mode = "field"
	s.place = ""
	s.travel["floor:dungeon2"] = 65536
	_check(not db.write(s), "invalid checkpoint")
	s.travel.erase("floor:dungeon2")
	s.flags.ready = true
	var held := s.battle
	s.battle = {}
	_check(not db.write(s), "partial initialization")
	s.flags.erase("ready")
	s.battle = held
	s.minute = 1440
	_check(not db.write(s), "clock beyond day")
	s.minute = 0
	s.gold = -1
	_check(not db.write(s), "negative wallet")
	s.gold = 900
	# Simulate a denied write even on hosts where chmod cannot deny the process.
	var obstacle := db._path(1, 1) + ".writing"
	_check(DirAccess.make_dir_absolute(obstacle) == OK, "place staging obstruction")
	_check(not db.write(s) and not db.error.is_empty(), "staging failure reported")
	_check(DirAccess.remove_absolute(obstacle) == OK, "clear obstruction")
	_check(FileAccess.get_file_as_bytes(path) == original and not FileAccess.file_exists(db._path(1, 1)), "prior generation unchanged")
	_check(db.read_slot(1).gold == 685, "prior generation readable")

func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	_check(f != null and f.store_buffer(bytes), "fixture write")
	f.close()

func _recovery() -> void:
	var s := _fixture(1)
	var a := db._path(1, 0)
	var b := db._path(1, 1)
	var bytes := FileAccess.get_file_as_bytes(a)
	var staged := db._encode(1, 2, bytes.slice(Archive.HEADER, -Archive.DIGEST))
	_put(b + ".writing", staged)
	_check(db.read_slot(1).gold == 685 and db.warning.is_empty(), "interrupted before rename")
	s.gold = 703
	_check(db.write(s) and db.read_slot(1).gold == 703, "stale stage replaced")
	var newest := FileAccess.get_file_as_bytes(b)
	newest[Archive.HEADER + 5] ^= 1
	_put(b, newest)
	s = db.read_slot(1)
	_check(s.gold == 685 and not db.warning.is_empty(), "payload corruption recovers earlier generation")
	s.gold = 703
	_check(db.write(s) and db.read_slot(1).gold == 703 and db.warning.is_empty(), "recover via new commit")
	_put(b, newest.slice(0, 13))
	_check(db.read_slot(1).gold == 685 and not db.warning.is_empty(), "truncation recovers")
	_put(a, bytes.slice(0, 17))
	_check(db.read_slot(1) == null and db.occupied(1) and not db.write(s), "both copies damaged, slot protected")
	_check(FileAccess.get_file_as_bytes(a) == bytes.slice(0, 17), "damaged data preserved")

func _compatibility() -> void:
	var slot3 := db._path(3, 0)
	var old := FileAccess.get_file_as_bytes(slot3)
	var s := _fixture(3)
	var other := db._path(3, 1)
	for field: int in [4, 6, 8]:
		for version: int in ([0, 3] if field == 4 else [0, 2]):
			var buf := old.slice(0, -Archive.DIGEST)
			buf.encode_u16(field, version)
			buf.append_array(db._sha(buf))
			_put(other, buf)
			_check(db.read_slot(3) == null and db.error.contains("version") and not db.write(s), "old or future version, even with intact fallback")
			_check(FileAccess.get_file_as_bytes(other) == buf, "unsupported bytes untouched")
	_put(other, FileAccess.get_file_as_bytes(db._path(2, 0)))
	_check(db.read_slot(3) == null and not db.write(s), "misdirected generation")
	var data: Dictionary = bytes_to_var(old.slice(Archive.HEADER, -Archive.DIGEST))
	data.bag.seed = 100
	data.erase("claimed")
	_put(other, db._encode(3, 2, var_to_bytes(data)))
	_check(db.read_slot(3).bag.seed == 16 and s.bag.seed == 16 and not db.warning.is_empty(), "missing late field cannot partially mutate live bag")
	data.claimed = {}
	data.flags.invalid = NAN
	_put(other, db._encode(3, 2, var_to_bytes(data)))
	_check(db.read_slot(3).bag.seed == 16 and not db.warning.is_empty(), "reject invalid nested number on read")
	_check(db.write(s), "rewrite invalid alternate with known good game")

func _benchmark() -> void:
	var s := _fixture(3)
	for i: int in 1000:
		s.visited[Vector2i(-i, i + 2)] = true
	for i: int in 100:
		s.blocks[Vector2i(i, -3)] = ["floor", "lantern"]
	var times: Array[int] = []
	for n: int in 20:
		s.minute = n
		var start := Time.get_ticks_usec()
		var success := db.write(s)
		times.append(Time.get_ticks_usec() - start)
		_check(success and db.read_slot(3).minute == n, "sequential write %d" % n)
	times.sort()
	print("20 synchronous native writes, 1000 survey deltas and 100 stacks. Median %d us, p95 %d us, %d bytes per generation." % [times[9], times[18], FileAccess.get_file_as_bytes(db._path(3, 0)).size()])

func _integration() -> bool:
	# Test composition without player saves. This deliberately drives the session
	# API directly. Scene routing here is not an input or navigation test.
	var game: GDScript = load("res://core/session.gd")
	if game == null or not game.can_instantiate():
		return false
	# Reuse only slots created by _slots() in this disposable directory.
	for index: int in [4, 5]:
		if DirAccess.remove_absolute(db._path(index, 0)) != OK:
			return false
	var live := Archive.new(folder, true)
	var session: RefCounted = game.new()
	session.begin(4, 18274, 0)
	var pristine: State = session.s
	if not pristine.flags.get("ready", false):
		return false
	_check(not live.write(_fixture(4)), "production refuses uninitialized character")
	_check(live.write(pristine), "production creates a complete game")
	var stray: RefCounted = game.new()
	stray.begin(4, 18275, 0)
	_check(not live.write(stray.s), "new game refuses an occupied record")
	var seed := pristine.seed_value
	var gold := pristine.gold
	var bag := pristine.bag.duplicate(true)
	var day := pristine.day
	var daily: Dictionary = pristine.mark.daily.duplicate(true)
	for place: String in ["home", "shop", "tavern", "dungeon0"]:
		for turn: int in 50:
			session.enter(place)
			var current: State = session.s
			_check(current.place == place and current.mode != "field", "enter " + place)
			if not live.write(current):
				printerr("Save rejected in ", place, ": ", live.error)
				return false
			var restored := Archive.new(folder, true).read_slot(4)
			if restored == null:
				return false
			session.restore(restored)
			_check(restored.trade_fn.is_valid() and restored.block_fn.is_valid(), "restored callbacks")
			session.leave()
			_check(restored.mode == "field" and restored.place.is_empty(), "return from " + place)
			_check(restored.slot == 4 and restored.seed_value == seed and restored.day == day and restored.mark.daily == daily, "identity, day and daily unchanged")
			_check(restored.bag == bag and restored.gold == gold, "no repeated grants")
	# Start a tavern batch and leave it running while entering the mine.
	session.enter("tavern")
	var guest: State = session.s
	guest.pos = Vector2(session.world.lookup("brew").p) + Vector2.DOWN
	_check(Workshop.make(guest, "ale", 1, false, guest.craft.serial), "physical brewing stand")
	session.craft.tick(guest, 4.0)
	_check(live.write(guest), "live job checkpoint")
	var brew := live.read_slot(4)
	if brew == null or not brew.craft.jobs.has(Workshop.BAR):
		return false
	session.restore(brew)
	_check(brew.craft.jobs[Workshop.BAR].seconds == 11.0, "eleven seconds left")
	session.leave()
	# Mid-attack scene hydration must preserve the warning geometry, time and exit.
	session.enter("dungeon0")
	session.fight("slime")
	for tick: int in 120:
		session.step(1.0 / 60.0, {})
	var boss: State = session.s
	_check(boss.arena.state == "tell" and not boss.arena.zones.is_empty(), "active warning geometry")
	if not live.write(boss):
		printerr("Arena checkpoint failed: ", live.error)
		return false
	var clone := Archive.new(folder, true).read_slot(4)
	if clone == null:
		return false
	_check(clone.arena == boss.arena and clone.travel == boss.travel, "arena checkpoint exact")
	var mirror: RefCounted = game.new()
	mirror.restore(clone)
	for tick: int in 30:
		var inputs := {"attack":true, "move":Vector2.RIGHT}
		session.step(1.0 / 60.0, inputs)
		mirror.step(1.0 / 60.0, inputs)
	_check(clone.arena == boss.arena and clone.hp == boss.hp and clone.stamina == boss.stamina, "same arena inputs after restart")
	# Seed a resolved story only to verify the separate-cycle retention contract.
	session._resolve_match("lost")
	session.leave()
	session.craft.tick(session.s, 12.0)
	var parent: State = session.s
	parent.ending = "sacrifice"
	parent.chapter = 7
	parent.unlocked = 6
	_check(parent.craft.jobs[Workshop.BAR].done and live.write(parent), "completed batch in original branch")
	var child: RefCounted = game.new()
	child.begin(5, 18275, 0, parent)
	_check(child.s.cycle == 1 and live.write(child.s), "branch created")
	var ancestor := live.read_slot(4)
	if ancestor == null or live.read_slot(5) == null:
		return false
	_check(ancestor.ending == "sacrifice" and ancestor.craft.jobs[Workshop.BAR].done and ancestor.cycle == 0, "original branch retained")
	_check(live.read_slot(5).craft.jobs.is_empty() and live.read_slot(5).cycle == 1, "branch starts with independent production")
	return true

func _fingerprints_except(skip: int) -> Dictionary:
	var hashes := {}
	for index: int in range(1, Archive.SLOT_COUNT + 1):
		if index == skip:
			continue
		for copy: int in 2:
			var path := db._path(index, copy)
			hashes[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return hashes

func _depth() -> bool:
	# A transport fixture, not proof of unlocking or playing all 115 floors.
	var game: GDScript = load("res://core/session.gd")
	if game == null or not game.can_instantiate():
		return false
	var fingerprints := _fingerprints_except(6)
	if DirAccess.remove_absolute(db._path(6, 0)) != OK:
		return false
	var live := Archive.new(folder, true)
	var session: RefCounted = game.new()
	session.begin(6, 20871, 1)
	var s: State = session.s
	s.unlocked = 5
	s.chapter = 6
	if not s.flags.has("depths"):
		return false
	s.travel.outside = s.pos
	s.travel.origin = s.region
	for invalid: int in [5, 121]:
		s.travel["floor:strata"] = invalid
		_check(not live.write(s), "reject invalid strata checkpoint")
	s.travel.erase("floor:strata")
	s.flags.resume_story = 7
	_check(not live.write(s), "resume page must be text")
	s.flags.erase("resume_story")
	s.craft.chests.home["ore"] = -1
	_check(not live.write(s), "negative chest contents")
	s.craft.chests.home.erase("ore")
	s.craft.turn = 4
	_check(not live.write(s), "invalid hopper direction")
	s.craft.turn = 0
	s.craft.pulse = -0.01
	_check(not live.write(s), "invalid automation time")
	s.craft.pulse = 0.75
	s.flags.depths.hauls[10] = "sealed"
	_check(not live.write(s), "cargo cannot precede a landing")
	s.flags.depths.hauls.erase(10)
	s.visited[Vector2i(3, 3)] = {"unexpected":true}
	_check(not live.write(s), "survey only stores flags")
	s.visited.erase(Vector2i(3, 3))
	var serial := 0
	var start := Time.get_ticks_usec()
	var seen: Dictionary = {}
	for number: int in range(6, 121):
		var region := World.strata_region(number)
		session.move_to("dungeon", "strata", region, number)
		session.advance(1440)
		s.travel["floor:strata"] = number
		s.flags.depths.found[number] = World.strata_text(number)
		if number % 5 == 0:
			s.flags.depths.highest = number
			s.flags.depths.hauls[number] = "sealed"
		seen[region] = true
		if number == 26:
			s.flags.resume_story = "after:2"
		# Force both generations through multiple rotations. Leave F119 intact.
		for mark: int in (1 if number == 120 else 4):
			session.step(1.0 / 60.0, {})
			if not live.write(s):
				printerr("F%d generation %d: %s" % [number, serial + 1, live.error])
				return false
			serial += 1
		var copy := Archive.new(folder, true).read_slot(6)
		if copy == null:
			return false
		_check(copy.mode == "dungeon" and copy.place == "strata" and copy.region == region and copy.floor_no == number, "depth identity")
		_check(copy.flags.depths == s.flags.depths and copy.battle == s.battle and copy.travel == s.travel, "depth ledgers and actors")
		_check(copy.day == number - 4 and copy.pos == s.pos and copy.mark.daily == s.mark.daily, "depth day and position")
		session.restore(copy)
		s = copy
		if number == 26:
			_check(s.flags.get("resume_story") == "after:2", "resume story survived")
			s.flags.erase("resume_story")
		elif number == 27:
			_check(not s.flags.has("resume_story"), "consumed resume stayed clear")
	_check(seen.size() == 5 and serial == 457, "all strata regimes")
	_check(live.summary(6).contains("F120"), "depth summary")
	var current := live._current(6)
	if current.get("serial") != serial:
		return false
	var path := live._path(6, current.copy)
	var bytes := FileAccess.get_file_as_bytes(path)
	print("Strata: %d writes, 115 loaded floors, %d bytes F120, %d ms including simulation and reads." % [serial, bytes.size(), (Time.get_ticks_usec() - start) / 1000])
	s.region = 1
	_check(not live.write(s), "wrong seam region rejected")
	s.region = 5
	s.floor_no = 121
	_check(not live.write(s), "no nonexistent F121")
	s.floor_no = 120
	bytes[Archive.HEADER + 3] ^= 1
	_put(path, bytes)
	var recovered := live.read_slot(6)
	if recovered == null:
		return false
	_check(not live.warning.is_empty() and recovered.floor_no == 119 and recovered.day == 115, "newest generation damaged, F119 recovered")
	_check(not recovered.flags.depths.found.has(120) and recovered.travel["floor:strata"] == 119, "no mixed depth state")
	_check(recovered.flags.depths.highest == 115 and not recovered.flags.depths.hauls.has(120), "no duplicated final freight")
	_check(not live.write(s), "old in-memory generation cannot silently overwrite recovery")
	session.restore(recovered)
	session.move_to("dungeon", "strata", World.strata_region(120), 120)
	recovered.travel["floor:strata"] = 120
	recovered.flags.depths.found[120] = World.strata_text(120)
	recovered.flags.depths.highest = 120
	recovered.flags.depths.hauls[120] = "sealed"
	_check(live.write(recovered) and live.read_slot(6).floor_no == 120 and live.warning.is_empty(), "recommit after fallback")
	session.fight("marcus", true)
	_check(live.write(recovered), "deep arena return frame")
	var arena := live.read_slot(6)
	if arena == null:
		return false
	session.restore(arena)
	session._resolve_match("lost")
	_check(arena.mode == "dungeon" and arena.place == "strata" and arena.floor_no == 120, "resumed arena returns to depth")
	session.leave()
	_check(arena.mode == "field" and live.write(arena), "leave with deepest checkpoint")
	_check(_fingerprints_except(6) == fingerprints, "every unrelated generation unchanged")
	return true

func _stress() -> bool:
	# Synthetic scaling measurement. Does not model the duration of an actual campaign.
	var s := db.read_slot(11)
	if s == null:
		return false
	for n: int in [10000, 50000, 90000]:
		for i: int in n:
			s.visited[Vector2i(i % 400 - 200, floori(i / 400.0) - 125)] = true
		var start := Time.get_ticks_usec()
		if not db.write(s):
			return false
		var commit := Time.get_ticks_usec()
		var loaded := Archive.new(folder).read_slot(11)
		var finish := Time.get_ticks_usec()
		if loaded == null or loaded.visited != s.visited:
			return false
		var entry := db._current(11)
		var size := FileAccess.get_file_as_bytes(db._path(11, entry.copy)).size()
		print("Survey stress: %d stamps, %d bytes, %d us write, %d us fresh read." % [n, size, commit - start, finish - commit])
		s = loaded
	return true

func _controls(a: Dictionary) -> Dictionary:
	var gap: float = a.bx - a.x
	var move := Vector2(signf(gap), 0.0) if absf(gap) > 35.0 else Vector2.ZERO
	# Let the first duel round go to the opponent, then win both later rounds.
	if a.duel and a.phase == 1:
		return {"move":move}
	var input := {"attack":true, "move":move}
	if a.state == "tell" and a.until <= 0.071:
		if Patterns.MOVES[a.move][1] in ["low", "cry", "blow", "flood", "mirror"]:
			input.dodge = true
		else:
			input.guard = true
	if a.state == "strike" and not a.connected:
		input.move = Vector2.ZERO
	return input

func _phases() -> bool:
	var game: GDScript = load("res://core/session.gd")
	if DirAccess.remove_absolute(db._path(7, 0)) != OK:
		return false
	var live := Archive.new(folder, true)
	var run: RefCounted = game.new()
	run.begin(7, 7713, 1)
	var s: State = run.s
	var levels := {"slime":2, "harvest":4, "blight":8, "stone":12, "kraken":17, "wyrm":21,
		"sovereign":25, "source":31, "marcus":1, "grimm":12, "steel":21, "wanderer":25, "herald":30}
	var total := 0
	for id: String in Patterns.SCORES:
		s.level = levels[id]
		s.hp = s.max_hp
		s.stamina = s.max_stamina
		run.fight(id, true)
		var mirror: RefCounted
		var seen := {}
		var seals := false
		var chord := false
		for tick: int in 60 * 150:
			if s.mode != "arena":
				break
			var a := s.arena
			var warning: bool = a.state == "tell" and not seen.has(a.phase)
			var split: bool = id == "source" and a.phase == 4 and not seals and a.seals in [1, 2, 3, 4]
			var united: bool = id == "source" and a.phase == 4 and not chord and a.seals == 5
			if warning or split or united:
				if warning:
					seen[a.phase] = true
					total += 1
				seals = seals or split
				chord = chord or united
				if not live.write(s):
					printerr("Rejected ",id," phase ",a.phase, " ",live.error)
					return false
				var copy := Archive.new(folder, true).read_slot(7)
				if copy == null:
					return false
				_check(copy.arena == s.arena and copy.travel == s.travel, "exact checkpoint " + id)
				# Only the rejected candidate is altered. The combat simulation
				# reaches each live phase using movement and combat input alone.
				var invalid := live.read_slot(7)
				invalid.arena.phase = Patterns.SCORES[id].size() + 1
				_check(not live.write(invalid), "reject nonexistent phase " + id)
				mirror = run
				run = game.new()
				run.restore(copy)
				s = copy
			var controls := _controls(s.arena)
			run.step(1.0 / 60.0, controls)
			if mirror != null:
				mirror.step(1.0 / 60.0, controls)
				var baseline: State = mirror.s
				if baseline.arena != s.arena or baseline.hp != s.hp or baseline.stamina != s.stamina or baseline.mode != s.mode:
					printerr("Encounter diverged after load ", id, " frame ", tick)
					return false
		_check(seen.size() == Patterns.SCORES[id].size(), "%s checkpoints %s" % [id,seen])
		_check(s.mode == "field" and s.claimed.has("duel:%s:%d" % [id,s.day]), "resume through victory " + id)
		if id == "source":
			_check(seals and chord and seen.has(4), "Source fourth phase, partial and complete seals")
		if s.mode != "field":
			return false
	print("Arena save and continue: ",total," phases in ",Patterns.SCORES.size()," encounters. Source seals reloaded before and after convergence.")
	return true

func _kits() -> bool:
	var game: GDScript = load("res://core/session.gd")
	if DirAccess.remove_absolute(db._path(8, 0)) != OK:
		return false
	var live := Archive.new(folder, true)
	var run: RefCounted = game.new()
	run.begin(8, 7124, 0)
	var s: State = run.s
	var kit := {"rune":Glyphs.GLYPHS.size()}
	for item: String in Stock.WEAPONS:
		if s.count(item) == 0:
			kit[item] = 1
	if not s.trade({}, kit):
		return false
	for weapon: String in Stock.WEAPONS:
		run.combat.act(s, "equip:" + weapon)
		run.step(1.0 / 60.0, {"attack":true})
		if not live.write(s):
			return false
		var copy := live.read_slot(8)
		_check(copy != null and copy.weapon == weapon and copy.battle.swing > 0.0 and copy.battle == s.battle, "mid-attack " + weapon)
		run.restore(copy)
		s = copy
		for tick: int in 95:
			run.step(1.0 / 60.0, {})
	s.level = 21
	s.mark.board["hearth"] = 1
	for glyph: String in Glyphs.GLYPHS:
		run.mark.act(s, "carve:hearth:" + glyph)
		if not live.write(s):
			return false
		var copy := live.read_slot(8)
		_check(copy != null and Glyphs.current(copy, "hearth") == glyph and Glyphs.power(copy, glyph) == 1, "glyph " + glyph)
		run.restore(copy)
		s = copy
	_check(s.count("rune") == 0 and s.mark.glyphs.size() == Glyphs.GLYPHS.size(), "all glyphs retained")
	var malformed := live.read_slot(8)
	malformed.mark.sockets["hearth"] = "missing"
	_check(not live.write(malformed), "unknown glyph must not overwrite the board")
	malformed = live.read_slot(8)
	malformed.mark.glyph_values["corruption"] = "many"
	_check(not live.write(malformed), "reject a malformed glyph bonus")
	malformed = live.read_slot(8)
	malformed.weapon = "unknown"
	_check(not live.write(malformed), "unknown weapon rejected")
	run.enter("home")
	s.pos = Vector2(run.world.lookup("stove").p) + Vector2.DOWN
	var kitchen: Kitchen = run.kitchen
	kitchen.start(s)
	kitchen.forage(s,0)
	for action: String in ["begin:0", "move:0", "move:2", "move:1", "plate"]:
		var token := action + ":%d" % s.flags.kitchen.serial
		_check(kitchen.act(s,token) == "page:table", "kitchen action " + token)
		if not live.write(s):
			return false
		var copy := live.read_slot(8)
		_check(copy != null and copy.flags.kitchen == s.flags.kitchen and copy.bag == s.bag, "kitchen reload " + action)
		run.restore(copy)
		s = copy
		var bag := s.bag.duplicate()
		kitchen.act(s,token)
		_check(s.bag == bag, "kitchen cannot duplicate " + action)
		if action == "move:0":
			malformed = live.read_slot(8)
			malformed.flags.kitchen.pot.goal = Vector2.ZERO
			_check(not live.write(malformed), "reject non-cell cooking target")
			malformed = live.read_slot(8)
			malformed.flags.kitchen.pot.steps = 4
			_check(not live.write(malformed), "reject impossible kitchen step")
	_check(s.count("root_glaze@2") == 1 and s.flags.kitchen.jars[0] == 0, "plated dish persisted")
	return true

func _cleanup() -> void:
	for slot: int in range(1, Archive.SLOT_COUNT + 1):
		for copy: int in 2:
			var path := db._path(slot, copy)
			if FileAccess.file_exists(path):
				_check(DirAccess.remove_absolute(path) == OK, "remove fixture")
	_check(DirAccess.remove_absolute(db._directory) == OK, "remove fixture folder")
