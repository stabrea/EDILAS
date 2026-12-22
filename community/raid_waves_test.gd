extends SceneTree
## Ordered waves use real combat and disposable archive directories. The open
## terrain is an explicit collision fixture, never the player's save directory.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
const Space = preload("res://combat/space.gd")
const DT := 1.0 / 60.0
var game := Session.new()
var at := Vector2i(40,12)
var folder := "raid_waves_" + Crypto.new().generate_random_bytes(12).hex_encode()
var archive := Archive.new(folder)
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RAID WAVES FAIL ",label)

func terrain() -> void:
	game.s.block_fn = func(_p: Vector2i) -> bool: return false
	game.s.tile_fn = func(_p: Vector2i) -> Dictionary: return {"region":0,"solid":false,"object":"","protected":false,"ground":"grass"}

func site() -> Dictionary:
	return game.s.social.sites[at]

func stopped() -> int:
	return Refuges._intercepted(game.s,site(),at)

func action() -> String:
	for entry: Dictionary in game.social.panel(game.s,"site:0").rows:
		if entry.label == "Intercept raiders":
			return entry.id
	return ""

func living() -> Array[String]:
	var result: Array[String] = []
	for mob: Dictionary in game.s.battle.mobs:
		if mob.id.begins_with("field/raid/"):
			result.append(mob.id)
	return result

func check_wave(first: int, count: int, label: String) -> void:
	var ids := living()
	check(ids.size() == count,label + " count")
	var unique: Dictionary = {}
	for id: String in ids:
		unique[id] = true
		var good := false
		for n: int in range(first,first+3):
			if id == Refuges._raid_id(game.s,at,site().raid,n):
				good = true
		check(good,label + " belongs to expected wave")
	check(unique.size() == ids.size(),label + " unique living ids")

func fight_until(goal: int) -> void:
	var frames := 0
	while stopped() < goal and frames < 7200 and game.s.hp > 0:
		var foe := Space.nearest(game.s,game.s.pos,12.0)
		if foe.is_empty():
			break
		var d: float = game.s.pos.distance_to(foe.p)
		var command := {"attack":d <= 1.3, "aim":game.s.pos.direction_to(foe.p),
			"move":game.s.pos.direction_to(foe.p) if d > 1.3 else Vector2.ZERO}
		if foe.tell > 0 and foe.tell < 0.08:
			command.guard = true
		game.combat.tick(game.s,DT,[],command)
		frames += 1

func save_and_restore(label: String) -> bool:
	var old := stopped()
	check(archive.write(game.s),label + " write " + archive.error)
	var restored = Archive.new(folder).read_slot(1)
	check(restored != null,label + " read")
	if restored == null:
		return false
	game.restore(restored)
	terrain()
	check(stopped() == old and site().raid == 8,label + " retained progress and deadline")
	return true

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

func _initialize() -> void:
	quit(1)
	game.begin(1,912,0)
	var s = game.s
	s.pos = Vector2(at)
	s.level = 10
	s.hp = 100
	s.day = 7
	s.social.day = 7
	s.blocks[at] = ["flag"]
	s.blocks[at+Vector2i(1,0)] = ["wall"]
	s.social.sites[at] = Refuges._site()
	site().raid = 8
	site()["raid_waves"] = 2
	terrain()
	var panel: Dictionary = game.social.panel(s,"site:0")
	check(panel.body.contains("0 / 6"),"two-wave count is visible")
	check(not action().is_empty(),"first wave can be called")
	var first_action := action()
	game.social.act(s,first_action)
	check_wave(0,3,"first wave")
	game.social.act(s,action())
	check_wave(0,3,"repeated request")
	fight_until(1)
	check(stopped() == 1,"one first-wave raider defeated by real combat")
	game.social.act(s,action())
	check_wave(0,2,"cannot call second wave before first clears")
	if not save_and_restore("partial first wave"):
		return
	s = game.s
	game.combat.enter(s)
	s.pos = Vector2(at)
	game.social.act(s,action())
	check_wave(0,2,"first-wave survivors return after retreat")
	fight_until(3)
	check(stopped() == 3,"first wave cleared")
	check(not action().is_empty(),"second wave becomes available")
	game.social.act(s,first_action)
	check(living().is_empty(),"stale first-wave command cannot call second wave")
	check(game.social.panel(s,"site:0").body.contains("Berserker"),"second-wave escalation is explained")
	if not save_and_restore("between waves"):
		return
	s = game.s
	s.pos = Vector2(at)
	game.social.act(s,action())
	check_wave(3,3,"second wave")
	var elites := 0
	for mob: Dictionary in s.battle.mobs:
		if mob.id == Refuges._raid_id(s,at,site().raid,5) and mob.elite == "Berserker":
			elites += 1
	check(elites == 1,"second wave includes its stated Berserker")
	game.social.act(s,action())
	check_wave(3,3,"repeat second-wave request")
	fight_until(4)
	check(stopped() == 4,"one second-wave raider defeated")
	if not save_and_restore("partial second wave"):
		return
	s = game.s
	game.combat.enter(s)
	s.pos = Vector2(at)
	game.social.act(s,action())
	check_wave(3,2,"second-wave survivors return after retreat")
	# Allow normal enemy attacks to defeat a low-health player through Session.step.
	# This exercises the ordinary home return rather than injecting a cleared ID.
	s.hp = 1.0
	var fallen := false
	for frame: int in 8000:
		var foe: Dictionary = {}
		for mob: Dictionary in s.battle.mobs:
			if str(mob.id).begins_with("field/raid/"):
				foe = mob
				break
		if foe.is_empty():
			break
		var move: Vector2 = s.pos.direction_to(foe.p) if s.pos.distance_to(foe.p) > 1.5 else Vector2.ZERO
		if game.step(DT,{"move":move}) == "go:root:fallen":
			fallen = true
			break
	check(fallen and stopped() == 4,"real defeat preserves partial second-wave progress")
	game.move_to("field","",0,1,Vector2(at))
	terrain()
	game.social.act(s,action())
	check_wave(3,2,"second-wave survivors return after defeat")
	fight_until(6)
	check(stopped() == 6,"all six raiders defeated")
	check(action().is_empty(),"finished raid cannot be called again")
	check(game.social.panel(s,"site:0").body.contains("Defense 7 of 3"),"six kills preserve old total maximum defense")
	var gold: int = site().gold
	s.day = 8
	game.social.day(s)
	check(site().raid == 0 and site().wounded == 0 and site().gold == gold+30,"complete raid pays successful defense")
	var paid: int = site().gold
	game.social.day(s)
	game.combat.tick(s,DT,[],{})
	check(site().gold == paid and living().is_empty(),"resolution pays once and leaves no raiders after stream")
	check(archive.write(s),"resolved raid saves")
	var restored = Archive.new(folder).read_slot(1)
	check(restored != null,"resolved raid reloads")
	if restored != null:
		game.restore(restored)
		check(site().raid == 0 and site().gold == paid,"resolution remains settled after reload")
	# A legacy warning does not need migration or a second wave.
	game.begin(2,913,0)
	s = game.s
	s.pos = Vector2(at)
	s.day = 7
	s.social.day = 7
	s.blocks[at] = ["flag"]
	s.blocks[at+Vector2i(1,0)] = ["wall"]
	s.social.sites[at] = Refuges._site()
	site().raid = 8
	terrain()
	check(game.social.panel(s,"site:0").body.contains("0 / 3"),"legacy active warning remains one wave")
	game.social.act(s,action())
	check_wave(0,3,"legacy wave")
	fight_until(3)
	check(stopped() == 3 and action().is_empty(),"legacy raid still ends after three")
	check(game.social.panel(s,"site:0").body.contains("Defense 7 of 3"),"legacy defense value preserved")
	# An unattended two-wave breach withdraws all combatants and pays no victory.
	game.begin(3,914,0)
	s = game.s
	s.pos = Vector2(at)
	s.day = 7
	s.social.day = 7
	s.blocks[at] = ["flag"]
	s.social.sites[at] = Refuges._site()
	site().raid = 8
	site()["raid_waves"] = 2
	terrain()
	game.social.act(s,action())
	check_wave(0,3,"unfinished wave")
	s.day = 8
	game.social.day(s)
	check(site().raid == 0 and site().wounded == 9 and site().gold == 0,"breach recovers without victory payment")
	check(living().is_empty(),"breach withdraws every active raider")
	# Naturally scheduled new towns receive the new wave count at warning.
	game.begin(1,915,0)
	s = game.s
	s.pos = Vector2(at)
	s.day = 6
	s.social.day = 6
	s.blocks[at] = ["flag"]
	s.blocks[at+Vector2i(1,1)] = ["wall"]
	for n: int in 18:
		var cell := at + Vector2i(n-9,7)
		s.blocks[cell] = ["floor","bed"] if n < 3 else ["floor"]
	s.social.sites[at] = Refuges._site()
	site().workers = {"Rowan":"wood","Dara":"wood","Tam":"wood"}
	terrain()
	game.advance(1440)
	check(site().raid == 8 and site().get("raid_waves",1) == 3,"natural town warning schedules three waves")
	check(game.social.panel(s,"site:0").body.contains("0 / 9"),"natural warning reports nine raiders")
	# Obstruction must not count as a victory or prevent a later retry.
	s.block_fn = func(p: Vector2i) -> bool: return p != at
	game.social.act(s,action())
	check(living().is_empty() and stopped() == 0,"blocked spawn neither awards progress nor creates foes")
	terrain()
	game.social.act(s,action())
	check_wave(0,3,"retry after blocked spawn")
	fight_until(2)
	check(stopped() == 2,"two victories before real day transition")
	# At the precise frame crossing midnight, settlement resolution runs before
	# stream cleanup removes previous-day field victory IDs.
	s.minute = 1439
	s.clock = 0.99
	game.step(DT,{})
	check(s.day == 8 and site().raid == 0,"session step resolves dawn before enemy stream")
	check(site().wounded == 0 and site().gold >= 30,"dawn defense credits both prior victories")
	check(living().is_empty(),"dawn withdraws undefeated wave members")
	var final_gold: int = site().gold
	game.step(DT,{})
	check(site().gold == final_gold,"next frame does not pay the raid again")
	cleanup()
	print("Raid wave checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
