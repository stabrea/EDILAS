extends SceneTree
## Synthetic settlement and a random disposable archive directory.
## This does not read or write the player's slots.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
var game := Session.new()
var checks := 0
var failures := 0
var at := Vector2i(40,12)
var folder := "raid_damage_" + Crypto.new().generate_random_bytes(12).hex_encode()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RAID DAMAGE FAIL ",label)

func repair_button() -> Dictionary:
	for entry: Dictionary in game.social.panel(game.s,"site:0").rows:
		if entry.label == "Repair defenses":
			return entry
	return {}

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
	var s = game.s
	s.pos = Vector2(at)
	s.blocks[at] = ["flag"]
	s.blocks[at + Vector2i(1,0)] = ["wall"]
	s.social.sites[at] = Refuges._site()
	var site: Dictionary = s.social.sites[at]
	site.workers = {"Rowan":"wood","Dara":"ore"}
	site.goods = {"wood":4}
	s.craft.chests[at + Vector2i(2,0)] = {"stone":5}
	var before_blocks: Dictionary = s.blocks.duplicate(true)
	var before_chests: Dictionary = s.craft.chests.duplicate(true)
	var before_workers: Dictionary = site.workers.duplicate(true)
	var before_goods: Dictionary = site.goods.duplicate(true)
	site.raid = 8
	s.day = 8
	game.social.day(s)
	check(int(site.get("damage",0)) == 1,"breach causes one damage")
	check(s.blocks == before_blocks and s.craft.chests == before_chests,"breach preserves blocks and storage")
	check(site.workers == before_workers and site.goods == before_goods,"breach preserves residents and goods")
	var c := Refuges._counts(s,at)
	check(Refuges._power(s,site,c,at) == 0,"damage reduces defense with a zero floor")
	game.social.day(s)
	check(int(site.get("damage",0)) == 1,"repeat dawn cannot reapply breach")

	# At each level, apply losses to each working producer and floor at zero.
	var resources := {"blocks":0, "workbench":1, "furnace":1, "wall":4}
	site.wounded = 0
	site.spirit = 60
	for level: int in range(4):
		site.damage = level
		site.goods = {}
		Refuges._produce(s,site,resources)
		check(Refuges._power(s,site,resources,at) == maxi(0,4-2*level),"defense penalty at damage %d" % level)
		check(int(site.goods.get("wood",0)) == maxi(0,3-level),"wood penalty at damage %d" % level)
		check(int(site.goods.get("ore",0)) == maxi(0,2-level),"ore penalty at damage %d" % level)
	site.spirit = 20
	site.damage = 3
	site.goods = {}
	Refuges._produce(s,site,resources)
	check(site.goods.is_empty(),"production floors at zero for low morale")

	# A fourth breach stays at three, even if dawn is run twice.
	site.raid = 9
	s.day = 9
	game.social.day(s)
	check(int(site.get("damage",0)) == 3,"damage caps at three")
	game.social.day(s)
	check(int(site.get("damage",0)) == 3,"repeated dawn remains capped")

	# Repair uses the normal site command, with no raid pending.
	s.bag["wood"] = 1
	s.bag["stone"] = 2
	var panel: Dictionary = game.social.panel(s,"site:0")
	var body := str(panel.body).to_lower()
	check(body.contains("damage") and body.contains("defense") and body.contains("production"),"panel explains damage and both penalties")
	var row := repair_button()
	check(not row.is_empty(),"repair offered outside a raid")
	if not row.is_empty():
		check(str(row.get("desc","")).contains("2") or str(row).contains("2 wood"),"repair displays cost")
		var bag_before: Dictionary = s.bag.duplicate(true)
		var damage_before := int(site.damage)
		game.social.act(s,str(row.id))
		check(s.bag == bag_before and site.damage == damage_before,"short on wood spends nothing")
		s.bag["wood"] = 6
		s.bag["stone"] = 6
		var id := str(repair_button().get("id",""))
		game.social.act(s,id)
		check(int(site.damage) == 2 and int(s.bag.wood) == 4 and int(s.bag.stone) == 4,"repair costs two of each for one point")
		game.social.act(s,id)
		check(int(site.damage) == 2 and int(s.bag.wood) == 4 and int(s.bag.stone) == 4,"stale repair cannot double spend")
		game.social.act(s,str(repair_button().get("id","")))
		check(int(site.damage) == 1 and int(s.bag.wood) == 2 and int(s.bag.stone) == 2,"fresh revision repairs another point")

	var archive := Archive.new(folder)
	check(archive.write(s),"save damaged and repaired state: " + archive.error)
	var restored = Archive.new(folder).read_slot(1)
	check(restored != null,"reload damaged and repaired state")
	if restored != null:
		check(int(restored.social.sites[at].get("damage",-1)) == int(site.damage),"damage persists")
		check(restored.bag.get("wood",0) == s.bag.get("wood",0) and restored.bag.get("stone",0) == s.bag.get("stone",0),"repair resource spending persists")
		game.restore(restored)
		s = game.s
		site = s.social.sites[at]
		site.erase("damage")
		check(archive.write(s),"write a legacy-format site without damage")
		var legacy = Archive.new(folder).read_slot(1)
		check(legacy != null,"legacy site reloads")
		if legacy != null:
			check(int(legacy.social.sites[at].get("damage",0)) == 0,"missing legacy damage defaults to zero")
	clean()
	print("Raid damage checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
