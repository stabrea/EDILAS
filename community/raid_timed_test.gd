extends SceneTree
## Timed raid integration. Cleared IDs and transient mob removal are injected
## solely to isolate timing. Disk writes use a disposable archive folder.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
const DT := 1.0 / 60.0
var game := Session.new()
var at := Vector2i(40,12)
var folder := "raid_timed_" + Crypto.new().generate_random_bytes(12).hex_encode()
var archive := Archive.new(folder)
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TIMED RAID FAIL ",label)

func site() -> Dictionary:
	return game.s.social.sites[at]

func terrain() -> void:
	game.s.block_fn = func(_p: Vector2i) -> bool: return false
	game.s.tile_fn = func(_p: Vector2i) -> Dictionary: return {"region":0,"solid":false,"object":"","protected":false,"ground":"grass"}

func action() -> String:
	for row: Dictionary in game.social.panel(game.s,"site:0").rows:
		if row.label == "Intercept raiders":
			return row.id
	return ""

func ids() -> Array[String]:
	var result: Array[String] = []
	for mob: Dictionary in game.s.battle.mobs:
		if str(mob.id).begins_with("field/raid/"):
			result.append(mob.id)
	return result

func health_by_name() -> Dictionary:
	var result: Dictionary = {}
	for mob: Dictionary in game.s.battle.mobs:
		if str(mob.id).begins_with("field/raid/"):
			result[mob.name] = mob.max_hp
	return result

func clear_wave(wave: int) -> void:
	# Inject victory IDs and remove bodies. This is not a combat play test.
	for n: int in range(wave * 3, wave * 3 + 3):
		game.s.battle.cleared[Refuges._raid_id(game.s,at,site().raid,n)] = game.s.day
	for j: int in range(game.s.battle.mobs.size()-1,-1,-1):
		if str(game.s.battle.mobs[j].id).begins_with("field/raid/"):
			game.s.battle.mobs.remove_at(j)

func step_frames(frames: int) -> void:
	for i: int in frames:
		game.step(DT,{})

func arrange() -> void:
	game.begin(1,912,0)
	var s = game.s
	s.pos = Vector2(at)
	s.day = 7
	s.social.day = 7
	s.blocks[at] = ["flag"]
	s.blocks[at+Vector2i(1,0)] = ["wall"]
	s.social.sites[at] = Refuges._site()
	site().raid = 8
	site()["raid_waves"] = 3
	terrain()

func verify_wave(first: int, label: String) -> void:
	var actual := ids()
	var expected: Array[String] = []
	for n: int in range(first,first+3):
		expected.append(Refuges._raid_id(game.s,at,site().raid,n))
	actual.sort()
	expected.sort()
	check(actual == expected,label + " exact unique IDs")

func cleanup() -> void:
	var dir := DirAccess.open("user://" + folder)
	if dir:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while entry != "":
			if not dir.current_is_dir():
				dir.remove(entry)
			entry = dir.get_next()
		dir.list_dir_end()
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + folder))

func natural_warning(rank: int, difficulty: int, expected: int) -> void:
	game.begin(1,915,difficulty)
	var s = game.s
	s.pos = Vector2(at)
	s.day = 6
	s.social.day = 6
	s.blocks[at] = ["flag"]
	s.blocks[at+Vector2i(1,1)] = ["wall"]
	for n: int in 38 if rank == 4 else 18:
		var p := at + Vector2i(n % 12 - 6,n / 12 + 6)
		s.blocks[p] = ["floor","bed"] if n < (4 if rank == 4 else 3) else ["floor"]
	if rank == 4:
		s.blocks[at+Vector2i(2,0)] = ["stove"]
		s.blocks[at+Vector2i(3,0)] = ["brew"]
	s.social.sites[at] = Refuges._site()
	site().workers = {"Rowan":"wood","Dara":"wood","Tam":"wood"}
	if rank == 4:
		site().workers["Birch"] = "wood"
		site().rep = 25
	terrain()
	check(Refuges.tier(Refuges._counts(s,at),site()) == rank,"warning fixture tier %d" % rank)
	game.advance(1440)
	check(site().raid == 8 and site().get("raid_waves",0) == expected,"natural rank %d difficulty %d warns %d waves" % [rank,difficulty,expected])

func _initialize() -> void:
	quit(1)
	arrange()
	check(Refuges._raid_waves(site()) == 3,"three-wave warning remains three waves")
	check(not action().is_empty(),"intercept available")
	game.social.act(game.s,action())
	verify_wave(0,"first wave")
	var first_health := health_by_name()
	check(site().get("raid_auto",null) is Dictionary,"automatic siege state established")
	game.social.act(game.s,action())
	verify_wave(0,"repeat intercept cannot duplicate")
	clear_wave(0)
	step_frames(300)
	check(ids().is_empty(),"no second wave after five seconds")
	var before: Variant = site().get("raid_auto",null)
	before = before.duplicate(true) if before is Dictionary else before
	check(archive.write(game.s),"mid-break save " + archive.error)
	var restored = Archive.new(folder).read_slot(1)
	check(restored != null,"mid-break reload")
	if restored == null:
		cleanup()
		return
	game.restore(restored)
	terrain()
	check(site().get("raid_auto",null) == before,"mid-break state retained")
	# Simulating a paused game means not calling step at all.
	check(site().get("raid_auto",null) == before and ids().is_empty(),"no time passes without session steps")
	game.s.pos = Vector2(at + Vector2i(50,0))
	step_frames(300)
	check(site().get("raid_auto",null) == before and ids().is_empty(),"timer pauses offsite")
	game.s.pos = Vector2(at)
	game.s.mode = "room"
	step_frames(300)
	check(site().get("raid_auto",null) == before and ids().is_empty(),"timer pauses in room")
	game.s.mode = "field"
	step_frames(390)
	check(ids().is_empty(),"no wave before twelve active seconds")
	step_frames(45)
	verify_wave(3,"automatic second wave")
	var second_health := health_by_name()
	var second_stronger := true
	for name: String in first_health:
		if not second_health.has(name) or second_health[name] <= first_health[name]:
			second_stronger = false
	check(second_stronger,"second wave species have more health")
	step_frames(5)
	verify_wave(3,"second wave remains unique")
	clear_wave(1)
	step_frames(735)
	verify_wave(6,"automatic third wave")
	var third_health := health_by_name()
	var third_stronger := true
	for name: String in second_health:
		if not third_health.has(name) or third_health[name] <= second_health[name]:
			third_stronger = false
	check(third_stronger,"third wave species have more health")
	clear_wave(2)
	step_frames(735)
	check(ids().is_empty(),"completed siege does not spawn a fourth wave")
	check(action().is_empty(),"completed siege cannot be restarted")
	game.s.day = 8
	game.social.day(game.s)
	check(site().raid == 0 and not site().has("raid_auto"),"dawn clears automatic state")
	check(ids().is_empty(),"dawn withdraws remaining attackers")
	# Earlier two-wave warnings preserve their manual call behavior.
	arrange()
	site()["raid_waves"] = 2
	game.social.act(game.s,action())
	verify_wave(0,"legacy first wave")
	clear_wave(0)
	step_frames(800)
	check(ids().is_empty(),"legacy two-wave warning does not auto-start")
	check(not action().is_empty(),"legacy second wave remains callable")
	game.social.act(game.s,action())
	verify_wave(3,"legacy manual second wave")
	game.s.day = 8
	game.social.day(game.s)
	check(ids().is_empty() and not site().has("raid_auto"),"dawn withdraws unfinished wave")
	natural_warning(3,0,3)
	natural_warning(4,0,4)
	natural_warning(4,2,5)
	cleanup()
	print("Timed raid checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
