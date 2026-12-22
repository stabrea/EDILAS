extends SceneTree
## Generated map, normal collision and real combat. A staffed settlement is
## arranged directly for this fixture. Archive uses a disposable directory.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
const Space = preload("res://combat/space.gd")
const DT := 1.0 / 60.0
var game := Session.new()
var folder := "raid_world_" + Crypto.new().generate_random_bytes(12).hex_encode()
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
	check(stopped() == old and site().raid == 8,"warning and victories survive reload")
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

func _initialize() -> void:
	quit(1)
	game.begin(1,912,0)
	game.s.level = 10
	game.s.unlocked = 3
	check(found(),"find a suitable generated town site")
	if at == Vector2i.ZERO:
		return
	arrange()
	game.advance(6*1440)
	check(game.s.day == 7 and site().raid == 8,"natural day boundary issues warning")
	# Exercise an in-progress raid written before wave data was introduced.
	site().erase("raid_waves")
	check(not action().is_empty(),"warning action available at flag")
	check(game.social.panel(game.s,"site:0").body.contains("Raiders stopped 0 / 3"),"forecast starts at zero")
	var id := action()
	game.social.act(game.s,id)
	game.social.act(game.s,id)
	check(game.s.battle.mobs.size() == 3,"repeat action does not duplicate")
	if not reload_disk():
		return
	combat_to(1)
	check(stopped() >= 1 and game.s.hp > 0,"first raider beaten on generated terrain")
	if not reload_disk():
		return
	var before := stopped()
	# Use the normal scene transition machinery; the fixture invokes the entry
	# directly because this settlement has no built doorway.
	game.s.travel["outside"] = game.s.pos
	game.s.travel["origin"] = game.s.region
	game.move_to("room","tavern",0)
	game.leave()
	game.s.pos = Vector2(at)
	check(stopped() == before,"interior transition retains victories")
	game.social.act(game.s,action())
	check(game.s.battle.mobs.size() == 3-before,"return offers only remaining raiders")
	if not reload_disk():
		return
	combat_to(2)
	check(stopped() >= 2,"second raider beaten after return")
	if not reload_disk():
		return
	# Let the remaining raider defeat the player through normal combat.
	var fallen := false
	for frame: int in 18000:
		var foe: Dictionary = {}
		for mob: Dictionary in game.s.battle.mobs:
			if mob.id.begins_with("field/raid/"):
				foe = mob
				break
		if foe.is_empty():
			break
		var move := seek(foe.p) if game.s.pos.distance_to(foe.p) > 1.5 else Vector2.ZERO
		if game.step(DT,{"move":move}) == "go:root:fallen":
			fallen = true
			break
	check(fallen and stopped() == 2,"normal defeat preserves completed interceptions")
	# Return to the fixture site through the same field transition used by travel.
	game.move_to("field","",int(game.world.tile(at).region),1,Vector2(at))
	game.social.act(game.s,action())
	check(game.s.battle.mobs.size() == 1,"defeat permits retry of only the survivor")
	if not reload_disk():
		return
	combat_to(3)
	check(stopped() == 3 and game.s.hp > 0,"third raider beaten")
	if not reload_disk():
		return
	check(action().is_empty(),"all raiders remain defeated")
	game.advance((1440-game.s.minute))
	check(site().raid == 0 and site().wounded == 0,"actual dawn resolves as defense")
	clean()
	print("Raid world checks=",checks," failures=",failures," site=",at)
	quit(0 if failures == 0 else 1)
