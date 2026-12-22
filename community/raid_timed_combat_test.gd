extends SceneTree
## Generated map, normal collision and real combat. A staffed settlement is
## arranged directly for this fixture. Archive uses a disposable directory.
## Player is artificially staged at level 50 with 1000 maximum/current HP.
## Attacks, movement, guard, wave timing and victories use Session.step.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
const Space = preload("res://combat/space.gd")
const DT := 1.0 / 60.0
var game := Session.new()
var folder := "raid_timed_combat_" + Crypto.new().generate_random_bytes(12).hex_encode()
var archive := Archive.new(folder)
var at := Vector2i.ZERO
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RAID WORLD FAIL ",label)

func site() -> Dictionary:
	return game.s.social.sites[at]

func stopped() -> int:
	return Refuges._intercepted(game.s,site(),at)

func raid_mobs() -> int:
	var count := 0
	for mob: Dictionary in game.s.battle.mobs:
		if mob.id.begins_with("field/raid/"):
			count += 1
	return count

func action() -> String:
	for row: Dictionary in game.social.panel(game.s,"site:0").rows:
		if row.label == "Intercept raiders":
			return row.id
	return ""

func reload_disk() -> bool:
	if not archive.write(game.s):
		check(false,"save: " + archive.error)
		return false
	var old: int = stopped()
	var restored = Archive.new(folder).read_slot(1)
	if restored == null:
		check(false,"reload failed")
		return false
	game.restore(restored)
	check(stopped() == old and site().raid == 8 and site().get("raid_waves",0) == 3,"wave warning and victories survive reload")
	return true

func found() -> bool:
	for x: int in range(35,100):
		for y: int in range(-24,25):
			var p := Vector2i(x,y)
			var tile: Dictionary = game.world.tile(p)
			if tile.solid or tile.object or tile.protected or tile.region > game.s.unlocked:
				continue
			if not Space.fits(game.s,Vector2(p)):
				continue
			var room := 0
			for d: Vector2i in [Vector2i(0,-3),Vector2i(3,0),Vector2i(0,3),Vector2i(-3,0)]:
				if Space.fits(game.s,Vector2(p+d)) and Space.visible(game.s,Vector2(p),Vector2(p+d)):
					room += 1
			if room >= 3 and not game.s.blocked(p+Vector2i(1,1)):
				at = p
				return true
	return false

func arrange() -> void:
	var s = game.s
	s.pos = Vector2(at)
	s.blocks[at] = ["flag"]
	s.blocks[at+Vector2i(1,1)] = ["wall"]
	for n: int in 18:
		var p := at + Vector2i(n-9,7)
		s.blocks[p] = ["floor","bed"] if n < 3 else ["floor"]
	var v := Refuges._site()
	v.workers = {"Rowan":"wood","Dara":"wood","Tam":"wood"}
	s.social.sites[at] = v
	check(Refuges.tier(Refuges._counts(s,at),v) >= 3,"fixture is a town")

func seek(target: Vector2) -> Vector2:
	var s = game.s
	if s.pos.distance_to(target) <= 1.3:
		return Vector2.ZERO
	if Space.visible(s,s.pos,target):
		return s.pos.direction_to(target)
	var begin := Vector2i(s.pos.round())
	var queue: Array[Vector2i] = [begin]
	var parent: Dictionary = {begin:begin}
	var cursor := 0
	var end := begin
	while cursor < queue.size() and cursor < 500:
		var p: Vector2i = queue[cursor]
		cursor += 1
		if Vector2(p).distance_to(target) < 1.5 and Space.visible(s,Vector2(p),target):
			end = p
			break
		for d: Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
			var n := p+d
			if not parent.has(n) and not s.blocked(n) and n.distance_to(begin) < 16:
				parent[n] = p
				queue.append(n)
	if end == begin:
		return Vector2.ZERO
	while parent[end] != begin:
		end = parent[end]
	return s.pos.direction_to(Vector2(end))

func combat_to(goal: int) -> void:
	var frames := 0
	while stopped() < goal and frames < 7200 and game.s.hp > 0:
		var target := Space.nearest(game.s,game.s.pos,12.0)
		if target.is_empty():
			# Path toward a living raider even when a wall blocks line of sight.
			for m: Dictionary in game.s.battle.mobs:
				if m.id.begins_with("field/raid/"):
					target = m
					break
		if target.is_empty():
			break
		var dist: float = game.s.pos.distance_to(target.p)
		var command := {"move":seek(target.p),"aim":game.s.pos.direction_to(target.p),"attack":dist <= 1.5}
		if target.tell > 0 and target.tell < 0.08:
			command.guard = true
		game.step(DT,command)
		frames += 1

func clean() -> void:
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

func raid_ids() -> Array[String]:
	var ids: Array[String] = []
	for mob: Dictionary in game.s.battle.mobs:
		if str(mob.id).begins_with("field/raid/"):
			ids.append(str(mob.id))
	ids.sort()
	return ids

func exact_wave(wave: int) -> bool:
	var expected: Array[String] = []
	for n: int in range(wave * 3, wave * 3 + 3):
		expected.append(Refuges._raid_id(game.s,at,site().raid,n))
	expected.sort()
	return raid_ids() == expected

func return_to_flag() -> void:
	for frame: int in 1800:
		if game.s.pos.distance_to(Vector2(at)) < 1.4:
			return
		game.step(DT,{"move":seek(Vector2(at))})
	check(false,"could not return to flag on generated terrain")

func wait_frames(count: int) -> void:
	for frame: int in count:
		game.step(DT,{})

func _initialize() -> void:
	quit(1)
	game.begin(1,912,0)
	# The test isolates mechanics, not normal difficulty or human skill.
	game.s.level = 50
	game.s.max_hp = 1000.0
	game.s.hp = 1000.0
	game.s.unlocked = 3
	check(found(),"find generated town site")
	if at == Vector2i.ZERO:
		return
	arrange()
	game.advance(6*1440)
	check(game.s.day == 7 and site().raid == 8 and site().get("raid_waves",0) == 3,"natural warning schedules three waves")
	var first := action()
	check(not first.is_empty(),"first wave can be called")
	game.social.act(game.s,first)
	game.social.act(game.s,first)
	check(exact_wave(0),"first wave has exactly three unique enemies after duplicate action")
	combat_to(3)
	check(stopped() == 3 and game.s.hp > 0,"first wave defeated using combat inputs")
	check(raid_ids().is_empty(),"first wave bodies removed")
	return_to_flag()
	# The session clock naturally advances, in fixed sixty-Hz simulation steps.
	wait_frames(300)
	check(raid_ids().is_empty(),"next wave has not spawned after five active seconds")
	var auto: Dictionary = site().get("raid_auto",{}).duplicate(true)
	check(float(auto.get("delay",-1.0)) > 0.0,"countdown has started")
	if not reload_disk():
		clean()
		return
	check(site().get("raid_auto",{}) == auto and raid_ids().is_empty(),"mid-countdown save and reload preserve countdown without duplicate enemies")
	wait_frames(390)
	check(raid_ids().is_empty(),"no second wave before twelve active seconds")
	wait_frames(45)
	check(exact_wave(1),"second wave starts automatically with distinct IDs")
	combat_to(6)
	check(stopped() == 6 and game.s.hp > 0,"second wave defeated using combat inputs")
	return_to_flag()
	wait_frames(735)
	check(exact_wave(2),"third wave starts automatically after twelve active seconds")
	var elite := false
	for mob: Dictionary in game.s.battle.mobs:
		if mob.get("elite","") == "Berserker":
			elite = true
	check(elite,"final wave contains its berserker")
	combat_to(9)
	check(stopped() == 9 and game.s.hp > 0,"all three waves defeated using combat inputs")
	check(raid_ids().is_empty(),"all nine raider bodies cleared")
	if not reload_disk():
		clean()
		return
	check(stopped() == 9 and action().is_empty(),"save retains all nine victories and disallows replay")
	return_to_flag()
	wait_frames(735)
	check(raid_ids().is_empty() and stopped() == 9,"no fourth wave or duplicate victories")
	var gold: int = site().gold
	game.advance(1440-game.s.minute)
	check(game.s.day == 8 and site().raid == 0 and site().wounded == 0 and site().gold >= gold+30,"midnight resolves successful defense")
	var settled: int = site().gold
	game.social.day(game.s)
	check(site().gold == settled,"defense reward paid once")
	clean()
	print("Timed raid real combat checks=",checks," failures=",failures," site=",at)
	quit(0 if failures == 0 else 1)
