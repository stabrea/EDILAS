extends SceneTree
## Direct refuge actions with disposable slots and a controlled settlement.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Refuges = preload("res://community/refuges.gd")
var game := Session.new()
var at := Vector2i(40,12)
var folder := "refuge_supplies_" + Crypto.new().generate_random_bytes(12).hex_encode()
var checks := 0
var failures := 0

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("REFUGE SUPPLIES FAIL ",text)

func button(label: String) -> String:
	for row: Dictionary in game.social.panel(game.s,"site:0").rows:
		if row.label == label:
			return row.id
	return ""

func site() -> Dictionary:
	return game.s.social.sites[at]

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
	game.begin(1,912,1)
	var s = game.s
	s.pos = Vector2(at)
	s.blocks[at] = ["flag"]
	s.social.sites[at] = Refuges._site()
	s.bag["wood"] = 10
	s.bag["ore"] = 2
	s.bag["herb"] = 2
	s.bag["tonic@1"] = 1
	var action := button("Deposit 5 wood")
	check(not action.is_empty(),"deposit offered at flag")
	game.social.act(s,action)
	check(s.bag.get("wood",0) == 5 and site().goods.get("wood",0) == 5,"exact debit and credit")
	game.social.act(s,action)
	check(s.bag.get("wood",0) == 5 and site().goods.get("wood",0) == 5,"duplicate stale action rejected")
	var rev: int = site().rev
	game.social.act(s,"site:0:%d:deposit:ore:5" % rev)
	check(s.bag.ore == 2 and not site().goods.has("ore") and site().rev == rev,"insufficient batch atomic")
	game.social.act(s,"site:0:%d:deposit:wood:99" % rev)
	game.social.act(s,"site:0:%d:deposit:herb:1" % rev)
	check(s.bag.wood == 5 and site().goods.wood == 5,"invalid amounts and items rejected")
	s.pos = Vector2(at) + Vector2(3,0)
	game.social.act(s,"site:0:%d:deposit:wood:1" % rev)
	check(s.bag.wood == 5 and site().goods.wood == 5,"distance enforced")
	s.pos = Vector2(at)
	s.mode = "shadow_field"
	game.social.act(s,"site:0:%d:deposit:wood:1" % rev)
	check(s.bag.wood == 5 and site().goods.wood == 5,"field mode enforced")
	s.mode = "field"
	site().goods = {"wood":23}
	game.social.act(s,"site:0:%d:deposit:wood:5" % rev)
	check(s.bag.wood == 5 and site().goods.wood == 23 and site().rev == rev,"full batch required")
	game.social.act(s,"site:0:%d:deposit:wood:1" % rev)
	check(s.bag.wood == 4 and site().goods.wood == 24,"last slot filled")
	game.social.act(s,"site:0:%d:deposit:wood:1" % site().rev)
	check(s.bag.wood == 4 and site().goods.wood == 24,"full store rejects")
	# A one-time remedy cannot advance work before tomorrow's dawn.
	s.day = 7
	s.social.day = 7
	site().wounded = 9
	var remedy := button("Treat the wounded")
	check(not remedy.is_empty(),"treatment offered")
	game.social.act(s,remedy)
	check(site().wounded == 8 and site().spirit == 70,"recovery reduced to earliest dawn and morale raised")
	check(s.bag.get("herb",0) == 0 and s.bag.get("tonic@1",0) == 0,"exact ingredients consumed")
	game.social.act(s,remedy)
	check(site().spirit == 70 and site().wounded == 8,"duplicate treatment rejected")
	check(button("Treat the wounded").is_empty(),"no second treatment")
	var archive := Archive.new(folder)
	check(archive.write(s),"isolated save write " + archive.error)
	var restored = Archive.new(folder).read_slot(1)
	check(restored != null,"isolated save read")
	if restored == null:
		cleanup()
		print("Refuge supplies checks=",checks," failures=",failures)
		return
	game.restore(restored)
	s = game.s
	check(site().goods.wood == 24 and site().wounded == 8 and site().spirit == 70,"deposit and treatment persist")
	check(Archive.new(folder).read_slot(2) == null,"other slot untouched")
	var other := Session.new()
	other.begin(2,913,1)
	check(Archive.new(folder).write(other.s),"independent second slot write")
	check(Archive.new(folder).read_slot(2) != null and Archive.new(folder).read_slot(1).social.sites[at].goods.wood == 24,"other slot does not alter first")
	# Forge a fresh-revision repeat while the recovery is still long enough.
	site().wounded = 10
	s.bag["herb"] = 2
	s.bag["tonic"] = 1
	game.social.act(s,"site:0:%d:treat:tonic" % site().rev)
	check(site().wounded == 10 and s.bag.herb == 2 and s.bag.tonic == 1,"fresh revision cannot repeat treated breach")
	site().wounded = 8
	site().goods = {}
	game.social.act(s,"site:0:%d:deposit:ore:1" % site().rev)
	check(site().goods.get("ore",0) == 1 and s.bag.ore == 1,"caravan cargo came from player inventory")
	site().route = "ore"
	site().workers = {"Rowan":"wood", "Dara":""}
	s.blocks[at + Vector2i(1,0)] = ["bed","bed","stove","workbench","wall","floor","floor","floor","floor","floor"]
	s.day = 8
	var previous_gold: int = site().gold
	game.social.day(s)
	check(not site().goods.has("ore") and site().gold > previous_gold,"caravan consumes one deposited cargo at recovery dawn")
	check(site().goods.get("wood",0) == 3,"production credited exactly once alongside caravan")
	var earned: int = site().gold
	s.day = 9
	game.social.day(s)
	check(site().gold == earned and site().goods.get("wood",0) == 6,"caravan cannot pay twice without cargo and production conserved")
	# Fresh wound, absent ingredient, and a last-day wound never spend goods.
	site().wounded = 11
	site().erase("treated")
	s.bag.erase("tonic")
	s.bag["herb"] = 2
	var v: int = site().rev
	game.social.act(s,"site:0:%d:treat:tonic@1" % v)
	check(s.bag.herb == 2 and site().wounded == 11 and site().rev == v,"missing tonic is atomic")
	s.bag["tonic"] = 1
	site().wounded = 10
	game.social.act(s,"site:0:%d:treat:tonic" % v)
	check(s.bag.herb == 2 and s.bag.tonic == 1 and site().wounded == 10,"never advance before next dawn")
	# A later breach starts a distinct recovery and clears the old treatment.
	site().treated = true
	site().raid = 10
	s.day = 10
	var c := Refuges._counts(s,at)
	check(not Refuges._raid(s,site(),c,0,at),"under-defended refuge breached")
	check(not site().has("treated") and site().wounded == 12,"new breach starts new treatment opportunity")
	game.social.act(s,button("Treat the wounded"))
	check(site().wounded == 11 and not s.bag.has("herb") and not s.bag.has("tonic"),"new breach accepts one fresh remedy")
	cleanup()
	print("Refuge supplies checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
