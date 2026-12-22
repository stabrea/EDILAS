extends SceneTree
## Interception uses real menu commands, combat input and a disposable disk slot.
## Open terrain is supplied as a controlled collision fixture. No damage is injected.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
const Space = preload("res://combat/space.gd")
const DT := 1.0 / 60.0
var game := Session.new()
var checks := 0
var failures := 0
var at := Vector2i(40,12)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RAID FAIL ", label)

func terrain() -> void:
	game.s.block_fn = func(_p: Vector2i) -> bool: return false
	game.s.tile_fn = func(_p: Vector2i) -> Dictionary: return {"region":0, "solid":false, "object":"", "protected":false, "ground":"grass"}

func button(label: String) -> String:
	for entry: Dictionary in game.social.panel(game.s,"site:0").rows:
		if entry.label == label:
			return entry.id
	return ""

func fight_until(kills: int) -> void:
	var frames := 0
	while Refuges._intercepted(game.s,game.s.social.sites[at],at) < kills and frames < 3600 and game.s.hp > 0:
		var enemy := Space.nearest(game.s,game.s.pos,9.0)
		if enemy.is_empty():
			break
		var distance: float = game.s.pos.distance_to(enemy.p)
		var command := {"attack":distance <= 1.3, "aim":game.s.pos.direction_to(enemy.p),
			"move":game.s.pos.direction_to(enemy.p) if distance > 1.3 else Vector2.ZERO}
		if enemy.tell > 0 and enemy.tell < 0.08:
			command.guard = true
		game.combat.tick(game.s,DT,[],command)
		frames += 1

func cleanup(folder: String) -> void:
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
	s.blocks[at + Vector2i(1,0)] = ["wall"]
	s.social.sites[at] = Refuges._site()
	var site: Dictionary = s.social.sites[at]
	site.raid = 8
	terrain()
	var initial := button("Intercept raiders")
	check(not initial.is_empty(),"warning action visible")
	check(game.social.panel(s,"site:0").body.contains("Defense 1 of 3"),"defense forecast")
	check(game.social.act(s,initial) == "close","interception closes menu")
	check(s.battle.mobs.size() == 3,"three raiders spawned")
	game.social.act(s,initial)
	check(s.battle.mobs.size() == 3,"repeat action cannot duplicate raiders")
	fight_until(1)
	check(Refuges._intercepted(s,site,at) >= 1,"combat input defeats a raider")
	var prior_kills: int = s.battle.kills
	var folder := "raid_test_" + Crypto.new().generate_random_bytes(12).hex_encode()
	var archive := Archive.new(folder)
	check(archive.write(s),"save during interception: " + archive.error)
	var restored = Archive.new(folder).read_slot(1)
	check(restored != null,"reload interception")
	if restored == null:
		print("Raid checks=",checks," failures=",failures)
		return
	game.restore(restored)
	s = game.s
	site = s.social.sites[at]
	terrain()
	check(Refuges._intercepted(s,site,at) >= 1 and s.battle.kills == prior_kills,"victory survives disk reload")
	# A field transition clears surviving transient bodies. Recalling the watch
	# restores only undefeated IDs, while the prior reward stays spent.
	game.combat.enter(s)
	s.pos = Vector2(at)
	game.social.act(s,button("Intercept raiders"))
	check(s.battle.mobs.size() == 3 - Refuges._intercepted(s,site,at),"only undefeated raiders return")
	fight_until(3)
	check(Refuges._intercepted(s,site,at) == 3,"all raiders defeated through combat")
	check(button("Intercept raiders").is_empty(),"no repeat victory or loot")
	check(game.social.panel(s,"site:0").body.contains("Defense 7 of 3"),"victories change forecast")
	var gold: int = site.gold
	s.day = 8
	game.social.day(s)
	check(site.raid == 0 and site.wounded == 0 and site.gold >= gold + 30,"interception saves an under-defended town")
	var settled: int = site.gold
	game.social.day(s)
	check(site.gold == settled,"raid award paid once")
	check(Refuges._raid_id(s,at,9,0) != Refuges._raid_id(s,at + Vector2i(40,0),9,0),"different settlements have independent raiders")
	# A player can leave the attack unfinished. Dawn withdraws those enemies,
	# preserves the buildings and workers, and pauses work for recovery.
	site.raid = 9
	s.pos = Vector2(at)
	game.social.act(s,button("Intercept raiders"))
	check(s.battle.mobs.size() == 3,"new attack has fresh opponents")
	var blocks: Dictionary = s.blocks.duplicate(true)
	s.day = 9
	game.social.day(s)
	check(site.wounded == 10 and site.gold == settled,"breach has a bounded recovery and no success award")
	check(s.blocks == blocks and s.battle.mobs.is_empty(),"buildings survive and attackers withdraw")
	s.day = 10
	game.social.day(s)
	check(site.wounded == s.day,"recovery time reached")
	cleanup(folder)
	print("Raid checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
