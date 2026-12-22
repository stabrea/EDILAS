extends SceneTree
## Production, collection and archive integration in a unique disposable folder.
## There are currently no timed gear recipes. The queued batch below is a
## synthetic future-compatible job passed through the real tick/collect path.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Gear = preload("res://craft/gear.gd")
const Stock = preload("res://craft/stock.gd")
const Works = preload("res://craft/workshop.gd")

var checks := 0
var failures := 0
var folder := "gear_production_" + Crypto.new().generate_random_bytes(12).hex_encode()
var archive := Archive.new(folder, true)

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label + " | " + archive.error)

func _initialize() -> void:
	quit(1) # Fail closed if an unexpected runtime error interrupts the test.
	if DirAccess.dir_exists_absolute("user://" + folder):
		printerr("Refusing to use an existing QA folder")
		return
	var game := Session.new()
	game.begin(1, 1927, 1)
	var s = game.s
	check(s.craft.has("gear"), "new session initializes equipment registry")
	check(Gear.valid_snapshot(s.craft,s.bag,s.weapon), "new session registry valid")
	check(s.trade({}, {"stone":4, "wood":4}), "supply ingredients")
	var token: int = s.craft.serial
	check(Works.make(s,"dagger",2,false,token), "instant batch accepted")
	check(s.count("dagger") == 2 and Gear.items(s,"bag","dagger").size() == 2, "instant batch has two instances")
	var before_bag: Dictionary = s.bag.duplicate(true)
	var before_reg: Dictionary = s.craft.gear.duplicate(true)
	check(not Works.make(s,"dagger",2,false,token), "stale token rejected")
	check(s.bag == before_bag and s.craft.gear == before_reg, "stale order conserves items")
	check(not Works.make(s,"dagger",99,false,s.craft.serial), "unaffordable order rejected")
	check(s.bag == before_bag and s.craft.gear == before_reg, "failed order conserves items")
	check(Gear.valid_snapshot(s.craft,s.bag,s.weapon), "instant craft conserves registry")

	# Simulate a recipe that produces three daggers over time. Current content
	# has no such timed recipe, but the generic workshop supports timed batches.
	check(s.trade({"wood":3,"stone":6}, {}) == false, "synthetic batch is unaffordable before supply")
	check(s.trade({}, {"wood":3,"stone":6}), "supply synthetic job")
	check(s.trade({"wood":3,"stone":6}, {}), "debit synthetic job ingredients")
	s.craft.jobs["hand"] = {"error":"", "station":"hand", "id":"dagger", "key":"hand",
		"inputs":{"wood":3,"stone":6}, "output":{"dagger":3}, "seconds":1.0,
		"batch":3, "version":1, "done":false}
	game.craft.tick(s,1.0)
	check(s.craft.jobs.hand.done and s.craft.jobs.hand.output.dagger == 3, "synthetic queued batch completes")
	var filler := 0
	while Stock.slots(s.bag) < 35:
		if not s.trade({}, {"qa_filler_%d" % filler:1}):
			check(false, "fill pack")
			return
		filler += 1
	check(Stock.slots(s.bag) == 35, "one slot available")
	check(Works.collect(s,"hand",false), "partial batch collected")
	check(s.count("dagger") == 3 and s.craft.jobs.hand.output.dagger == 2, "partial collection keeps remaining output")
	check(Gear.items(s,"bag","dagger").size() == 3 and Gear.valid_snapshot(s.craft,s.bag,s.weapon), "partial collection registers exactly one instance")
	before_bag = s.bag.duplicate(true)
	before_reg = s.craft.gear.duplicate(true)
	check(not Works.collect(s,"hand",false), "full pack rejects claim")
	check(s.bag == before_bag and s.craft.gear == before_reg and s.craft.jobs.hand.output.dagger == 2, "rejected claim conserves batch and instances")
	check(archive.write(s), "write partial batch to slot 1")
	var loaded = archive.read_slot(1)
	check(loaded != null, "reload partial batch")
	if loaded == null:
		return
	check(loaded.craft.gear == s.craft.gear and loaded.craft.jobs.hand.output.dagger == 2, "reload retains identities and queued balance")
	game = Session.new()
	game.restore(loaded)
	s = game.s
	check(s.trade({"qa_filler_0":1,"qa_filler_1":1}, {}), "free two slots")
	check(Works.collect(s,"hand",false), "collect remaining two")
	check(not s.craft.jobs.has("hand") and s.count("dagger") == 5, "all queued output collected once")
	check(Gear.items(s,"bag","dagger").size() == 5 and Gear.valid_snapshot(s.craft,s.bag,s.weapon), "all five dagger instances conserved")
	check(not Works.collect(s,"hand",false), "duplicate collection rejected")
	var daggers: Array = Gear.items(s,"bag","dagger")
	var chosen: String = daggers.back().id
	check(Gear.equip(s,chosen), "select specific dagger")
	Gear.wear_weapon(s)
	Gear.wear_weapon(s) # Sturdy gear wears on alternate attacks.
	check(s.craft.gear.instances[chosen].durability < 100, "selected item wears")
	var selected_before: Dictionary = s.craft.gear.instances[chosen].duplicate(true)
	game.move_to("dungeon","dungeon0",0,1)
	game.leave()
	check(s.mode == "field" and s.craft.gear.equipped_weapon == chosen and s.craft.gear.instances[chosen] == selected_before, "retreat preserves selected worn item")
	check(archive.write(s), "write selected gear after retreat")
	var slot1 = archive.read_slot(1)
	check(slot1 != null and slot1.craft.gear.equipped_weapon == chosen and slot1.craft.gear.instances[chosen] == selected_before, "selection survives reload")
	var second := Session.new()
	second.begin(2,1928,1)
	Gear.wear_weapon(second.s)
	check(archive.write(second.s), "write separate slot 2")
	var after = archive.read_slot(1)
	check(after != null and after.craft.gear == slot1.craft.gear and after.bag == slot1.bag, "slot 2 leaves slot 1 unchanged")
	check(archive.read_slot(2) != null, "slot 2 reloads")
	# A legacy save may remember a weapon style while the copy is absent.
	# Reacquiring that style through a queued output must bind a real instance.
	var third := Session.new()
	third.begin(3,1929,1)
	third.s.craft.erase("gear")
	third.s.bag.erase("sword")
	third.s.weapon = "sword"
	third.restore(third.s)
	check(third.s.craft.gear.equipped_weapon == "" and Gear.valid_snapshot(third.s.craft,third.s.bag,third.s.weapon), "legacy missing selected weapon migrates")
	third.s.craft.jobs["hand"] = {"error":"", "station":"hand", "id":"sword", "key":"hand",
		"inputs":{"wood":1,"iron":1}, "output":{"sword":1}, "seconds":0.0,
		"batch":1, "version":1, "done":true}
	check(archive.write(third.s), "write legacy-style pending output")
	var legacy = archive.read_slot(3)
	check(legacy != null, "reload legacy-style pending output")
	if legacy == null:
		return
	third.restore(legacy)
	check(Works.collect(third.s,"hand",false), "collect selected missing weapon")
	var rebound: String = third.s.craft.gear.equipped_weapon
	check(rebound != "" and third.s.craft.gear.instances[rebound].kind == "sword" and third.s.count("sword") == 1, "reacquired weapon selected by identity")
	check(Gear.valid_snapshot(third.s.craft,third.s.bag,third.s.weapon) and archive.write(third.s), "reacquired weapon saves validly")
	var rebound_save = archive.read_slot(3)
	check(rebound_save != null and rebound_save.craft.gear.equipped_weapon == rebound, "reacquired selection survives reload")
	if failures == 0:
		var path := "user://" + folder
		for file: String in DirAccess.get_files_at(path):
			if file.ends_with(".edilas"):
				DirAccess.remove_absolute(path.path_join(file))
		DirAccess.remove_absolute(path)
	print("Equipment production checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
