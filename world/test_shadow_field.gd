extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Nodes = preload("res://journey/nodes.gd")
const Pressure = preload("res://journey/pressure.gd")
var failures := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	quit(1) # Fail closed if a script error aborts a later check.
	var game := Session.new()
	game.begin(1, 4242, 1)
	var s = game.s
	s.unlocked = 5
	var portal: Dictionary = game.world.lookup("shadow")
	s.pos = Vector2(portal.p) + Vector2(0, 1)
	s.region = 5
	var site: Dictionary = game.beyond.panel(s,"site:shadow")
	var actions: Array = site.rows.map(func(row: Dictionary) -> String: return row.id)
	check("do:shadow_world" in actions and "enter:shadow" in actions, "site offers realm and original dungeon")
	var original: Vector2 = s.pos
	s.travel.outside = Vector2(-4,3)
	s.travel.origin = 2
	s.visited[Vector2i(0,0)] = true
	s.blocks[Vector2i(2,0)] = ["wall"]
	game.enter_shadow_world()
	check(s.mode == "shadow_field" and s.place == "shadow_world", "entry")
	check(s.pos == Vector2(0,2) and not game.blocked(Vector2i(0,2)), "safe arrival")
	check(not game.blocked(Vector2i(2,0)), "surface block is isolated")
	check(game.blocked(Vector2i(33,0)), "boundary blocks movement")
	check(game.world.lookup("shadow_exit").get("kind") == "exit", "exit exists")
	for x: int in range(-20,21):
		check(not game.blocked(Vector2i(x,0)), "east-west path remains open")
		check(not game.blocked(Vector2i(0,x)), "north-south path remains open")
	var resource := Vector2i.ZERO
	for x: int in range(5,20):
		for y: int in range(2,16):
			var p := Vector2i(x,y)
			if game.world.tile(p).object == "mushroom" and not game.blocked(p):
				resource = p
				break
		if resource != Vector2i.ZERO: break
	check(resource != Vector2i.ZERO, "shadow resource exists")
	s.pos = Vector2(resource)
	s.depleted[resource] = s.day + 3
	check(not Nodes.depleted(s,resource), "surface depletion does not affect shadow")
	game.interact({"id":"mushroom", "kind":"resource", "p":resource})
	check(Nodes.depleted(s,resource), "shadow resource collected")
	check(s.depleted[resource] == s.day + 3, "surface depletion remains unchanged")
	check(int(game.shadow_data().depleted.get(Nodes.key(s,resource),0)) > s.day, "shadow depletion stored separately")
	var cache := game.world.lookup("shadow_cache_east")
	s.pos = Vector2(cache.p)
	game.interact(cache)
	check(game.shadow_data().claimed.has("shadow_cache_east") and game.shadow_data().shards == 1, "cache records shard")
	game.interact(cache)
	check(game.shadow_data().shards == 1, "cache cannot pay twice")
	var field_pressure := Pressure.new()
	var fissure := Vector2i.ZERO
	for x: int in range(4,30):
		for y: int in range(4,30):
			var candidate := Vector2i(x,y)
			if not game.world.tile(candidate).solid and game.world.tile(candidate + Vector2i.RIGHT).ground == "hazard":
				fissure = candidate
				break
		if fissure != Vector2i.ZERO: break
	s.pos = Vector2(fissure)
	check(fissure != Vector2i.ZERO and field_pressure.sample(s).shelter == "Healing fissure", "corruption fissure restores here")
	s.pos = Vector2.ZERO
	var folder := "shadow_test_" + Crypto.new().generate_random_bytes(12).hex_encode()
	var archive := Archive.new(folder, true)
	check(not DirAccess.dir_exists_absolute(archive._directory), "test folder is new")
	check(archive.write(s), "save shadow field")
	var loaded = archive.read_slot(1)
	check(loaded != null, "load shadow field")
	if loaded != null:
		var restored := Session.new()
		restored.restore(loaded)
		check(restored.s.mode == "shadow_field", "restore realm")
		check(restored.world.tile(Vector2i(17,8)) == game.world.tile(Vector2i(17,8)), "deterministic atlas")
		restored.leave()
		check(restored.s.mode == "field" and restored.s.pos == original, "return to portal")
		var town: Dictionary = restored.world.lookup("town5")
		restored.s.pos = Vector2(town.p)
		check(restored.eco._pressure.sample(restored.s).shelter == "Town lights", "surface town shelter survives shadow restore")
		check(restored.s.travel.outside == Vector2(-4,3) and restored.s.travel.origin == 2, "ordinary return frame unchanged")
		check(restored.s.visited.has(Vector2i.ZERO) and restored.s.depleted[resource] == s.day + 3, "surface records survive")
		check(restored.shadow_data().shards == 1 and restored.shadow_data().claimed.has("shadow_cache_east"), "loot persists")
		check(archive.write(restored.s), "save after return")
		restored.s.pos = original
		restored.enter_shadow_world()
		for id: String in ["shadow_cache_west", "shadow_cache_north", "shadow_cache_south"]:
			var chest: Dictionary = restored.world.lookup(id)
			restored.s.pos = Vector2(chest.p)
			restored.interact(chest)
		check(restored.shadow_data().shards == 4, "all four shards earned")
		restored.leave()
		restored.s.pos = Vector2(restored.world.lookup("eldric").p)
		var page: Dictionary = restored.beyond.panel(restored.s,"shadow_world")
		var research: Array = page.rows.map(func(row: Dictionary) -> String: return row.id)
		check("shadow_research" in research, "Eldric research shown when eligible")
		restored.beyond.act(restored.s,"shadow_research")
		check(restored.shadow_data().studied and restored.shadow_data().shards == 0 and is_equal_approx(restored.beyond.bonus(restored.s,"resistance"), 0.04), "shards produce Haven benefit")
		restored.beyond.act(restored.s,"shadow_research")
		check(is_equal_approx(restored.beyond.bonus(restored.s,"resistance"),0.04), "research cannot pay twice")
		restored.s.pos = original
		restored.enter_shadow_world()
		restored.fall()
		check(restored.s.mode == "field" and restored.s.pos == Vector2.ZERO and restored.s.hp == restored.s.max_hp, "defeat recovers at Haven")
		check(restored.s.travel.outside == Vector2(-4,3), "death keeps ordinary travel frame")
	var old := Session.new()
	old.begin(2, 22, 1)
	check(not old.s.flags.beyond.has("shadow_world"), "legacy branch remains optional")
	check(archive.write(old.s), "legacy state in second slot")
	check(archive.read_slot(2) != null, "legacy state reloads")
	check(archive.read_slot(1) != null, "separate slot retained")
	if failures == 0:
		for slot: int in [1,2]:
			for copy: int in [0,1]:
				var path: String = archive._path(slot,copy)
				if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(archive._directory)
	print("Shadow field checks: %d, failures: %d" % [checks, failures])
	quit(0 if failures == 0 else 1)
