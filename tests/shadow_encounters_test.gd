extends SceneTree
## Isolated encounter checks. Uses a disposable save directory.

const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const Archive = preload("res://core/archive.gd")
const ShadowField = preload("res://world/shadow_field.gd")
const Session = preload("res://core/session.gd")

var checks := 0
var failures := 0
var receipts := 0
var gains := {}
var blocked_cells := {}

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func _blocked(p: Vector2i) -> bool:
	return blocked_cells.has(p)

func _trade(_state: State, _cost: Dictionary, gain: Dictionary, _coins: int) -> bool:
	receipts += 1
	for id: String in gain:
		gains[id] = int(gains.get(id, 0)) + int(gain[id])
	return true

func _state() -> State:
	var s := State.new()
	s.seed_value = 927
	s.region = 5
	s.unlocked = 6
	s.ending = "paradise"
	s.block_fn = _blocked
	s.trade_fn = _trade
	Combat.new().start(s)
	return s

func _initialize() -> void:
	quit(1)
	var s := _state()
	var cell := Vector2i(12, 0)
	s.mode = "field"
	var surface_id := Encounters.spawn_id(s, cell)
	s.mode = "shadow_field"
	s.place = "shadow_world"
	var shadow_id := Encounters.spawn_id(s, cell)
	_check(surface_id == "field/0/12/0" and shadow_id == "shadow_field/0/12/0", "routes isolate matching coordinates")
	s.battle.cleared[surface_id] = s.day
	s.blocks[cell] = ["wall"]
	Encounters.stream(s, [cell])
	_check(s.battle.mobs.size() == 1 and s.battle.mobs[0].id == shadow_id, "surface clear and surface blocks do not suppress shadow spawn")
	s.battle.mobs.clear()
	blocked_cells[cell] = true
	Encounters.stream(s, [cell])
	_check(s.battle.mobs.is_empty(), "session collision blocks shadow spawn")
	blocked_cells.clear()
	Encounters.stream(s, [Vector2i(14, 0)])
	_check(s.battle.mobs.is_empty(), "spawn outside radius is skipped")
	Encounters.stream(s, [cell])
	_check(s.battle.mobs.size() == 1, "spawn inside radius appears")
	Encounters.stream(s, [cell])
	_check(s.battle.mobs.size() == 1, "streaming does not duplicate active enemies")
	s.pos = Vector2(33, 0)
	Encounters.stream(s, [])
	_check(s.battle.mobs.is_empty(), "enemy beyond unload radius is removed")
	s.pos = Vector2.ZERO
	Encounters.stream(s, [cell])
	var mob: Dictionary = s.battle.mobs[0]
	mob.hp = 0.0
	receipts = 0
	Encounters.reap(s)
	_check(s.battle.cleared.has(shadow_id) and receipts == 1, "kill recorded with a single reward")
	Encounters._victory(s, mob)
	_check(receipts == 1, "repeated victory does not duplicate loot")
	Encounters.stream(s, [cell])
	_check(s.battle.mobs.is_empty(), "cleared enemy stays gone on same day")
	s.flags.beyond = {"shadow_world":{"version":1,"visited":{},"depleted":{},"claimed":{},"return":{"pos":Vector2(20, 20),"region":5}}}
	var save_folder := "shadow_encounters_" + str(Time.get_ticks_usec())
	var archive := Archive.new(save_folder)
	var other := _state()
	other.slot = 2
	_check(archive.write(other), "second slot written")
	var slot_two := FileAccess.get_file_as_bytes(archive._path(2, 0))
	_check(archive.write(s), "shadow save written: " + archive.error)
	var restored: State = archive.read_slot(s.slot)
	_check(restored != null, "shadow save restored: " + archive.error)
	if restored != null:
		restored.block_fn = _blocked
		restored.trade_fn = _trade
		_check(restored.battle.cleared.has(shadow_id) and restored.battle.cleared.has(surface_id), "both realm kill records survive save")
		Encounters._victory(restored, mob)
		_check(receipts == 1, "restored clear does not pay twice")
		Encounters.stream(restored, [cell])
		_check(restored.battle.mobs.is_empty(), "restored cleared enemy stays gone")
		restored.day += 1
		Encounters.stream(restored, [cell])
		_check(restored.battle.mobs.size() == 1, "shadow respawns on the next day")
		_check(not restored.battle.cleared.has(surface_id), "surface daily respawn remains intact")
		_check(archive.write(restored), "shadow progress can be saved after reload")
		_check(FileAccess.get_file_as_bytes(archive._path(2, 0)) == slot_two and not FileAccess.file_exists(archive._path(2, 1)), "other save slot remains byte-identical")
	for path: String in [archive._path(s.slot, 0), archive._path(s.slot, 1), archive._path(2, 0), archive._path(2, 1)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(archive._directory)
	# Compare the same non-elite body and deterministic roll across locations.
	var test_id := ""
	for n in range(2000):
		var candidate := "loot-probe-%d" % n
		var roll := float(("%d/%s/%d" % [s.seed_value,candidate,s.day]).hash() % 10000) / 10000.0
		if roll >= 0.05 and roll < 0.40:
			test_id = candidate
			break
	_check(not test_id.is_empty(), "found deterministic bonus probe")
	if not test_id.is_empty():
		var plain := _state()
		plain.mode = "field"
		plain.place = ""
		var field_body := Encounters.create(plain, test_id, Vector2.ZERO, 5, "Green Slime")
		receipts = 0
		gains.clear()
		Encounters._victory(plain, field_body)
		_check(not gains.has("essence"), "ordinary field has no shadow drop bonus")
		var shadow := _state()
		shadow.mode = "shadow_field"
		shadow.place = "shadow_world"
		var shadow_body := Encounters.create(shadow, test_id, Vector2.ZERO, 5, "Green Slime")
		_check(shadow_body.max_hp == field_body.max_hp, "shadow field does not change enemy health")
		gains.clear()
		Encounters._victory(shadow, shadow_body)
		_check(gains.get("essence", 0) == 1 and receipts == 2, "shadow essence bonus pays once")
	# Encounter points are generated outside the arrival sanctuary and hazards.
	for seed_value in [1, 42, 1927, -13, 2147483647]:
		var world := ShadowField.new(seed_value)
		for near in [Vector2i.ZERO, Vector2i(20, 0), Vector2i(-20, 10), Vector2i(30, 30)]:
			var points: Array[Vector2i] = world.combat_spawns(near)
			var unique := {}
			for p: Vector2i in points:
				_check(p.length_squared() > 100 and not world.tile(p).solid and world.tile(p).ground != "hazard", "generated point avoids entry and hazards")
				_check(not unique.has(p), "generator does not duplicate points")
				unique[p] = true
			_check(points.size() <= 25, "generator bounds candidate density")
	# Check real session collision routing against a solid surface construction.
	var session := Session.new()
	session.begin(1, 1927, 1)
	session.s.unlocked = 6
	session.shadow_data()
	session.move_to("shadow_field", "shadow_world", 5)
	var candidates: Array[Vector2i] = session.world.combat_spawns(Vector2i.ZERO)
	_check(not candidates.is_empty(), "real shadow session has generated encounter candidates")
	if not candidates.is_empty():
		var target: Vector2i = candidates[0]
		session.s.blocks[target] = ["wall"]
		session.s.depleted[target] = session.s.day + 10
		session.s.pos = Vector2(target)
		_check(not session.s.blocked(target), "surface construction and depletion do not affect shadow collision")
		Encounters.stream(session.s, [target])
		_check(session.s.battle.mobs.size() == 1 and session.s.battle.mobs[0].id == Encounters.spawn_id(session.s, target), "real shadow session spawns through isolated surface construction")
	# A pack may threaten the player without bypassing the attacker cap.
	var pack := _state()
	pack.mode = "shadow_field"
	pack.place = "shadow_world"
	for i: int in 7:
		pack.battle.mobs.append(Encounters.create(pack, "pack-%d" % i, Vector2(2, 0), 5, "Green Slime"))
	Encounters.tick(pack, 0.01)
	var active := 0
	for body: Dictionary in pack.battle.mobs:
		active += int(body.active)
	_check(active == 3, "shadow encounter respects three-attacker pacing")
	# The surface sanctuary must not prevent pursuit in the separate realm.
	var field := _state()
	field.mode = "field"
	field.pos = Vector2.ZERO
	var field_mob := Encounters.create(field, "field-test", Vector2(1, 0), 5, "Green Slime")
	Encounters._think(field, field_mob, 0.01, true, 1.0)
	_check(not field_mob.active, "surface sanctuary remains safe")
	var reflection := _state()
	reflection.mode = "shadow_field"
	reflection.place = "shadow_world"
	reflection.pos = Vector2.ZERO
	var shadow_mob := Encounters.create(reflection, "shadow-test", Vector2(1, 0), 5, "Green Slime")
	Encounters._think(reflection, shadow_mob, 0.01, true, 1.0)
	_check(shadow_mob.active, "surface sanctuary does not suppress shadow combat")
	shadow_mob.p = Vector2(1, 2)
	shadow_mob.role = "ranged"
	shadow_mob.cd = 0.0
	shadow_mob.tell = 0.0
	reflection.sounds.clear()
	Encounters._think(reflection, shadow_mob, 0.01, true, 1.0)
	_check("warning:L" in reflection.sounds, "shadow warning uses isometric horizontal direction")
	print("Shadow encounter checks: %d, failures: %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
