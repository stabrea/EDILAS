extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Stock = preload("res://craft/stock.gd")
var n := 0
var failures := 0
func check(ok: bool, text: String) -> void:
	n += 1
	if not ok:
		failures += 1
		printerr("MINE SUPPLIES FAIL ",text)
func _initialize() -> void:
	var game := Session.new()
	game.begin(1, 7282, 1)
	var s = game.s
	var db := Archive.new("mine_supplies_" + Crypto.new().generate_random_bytes(12).hex_encode(),true)
	for floor_number: int in [1,2,3]:
		game.move_to("dungeon","dungeon0",0,floor_number)
		var wood: int = s.count("wood")
		var stone: int = s.count("stone")
		var gold: int = s.gold
		var crystal: int = s.count("crystal")
		var herb: int = s.count("herb")
		var poultice: int = s.count("poultice")
		game.treasure()
		check(s.count("crystal") == crystal + 1 and s.count("herb") == herb + 2 and s.count("poultice") == poultice + 1,"original provisions remain exact")
		check(s.count("wood") - wood == [2,1,0][floor_number-1],"wood floor %d" % floor_number)
		check(s.count("stone") - stone == [0,1,2][floor_number-1],"stone floor %d" % floor_number)
		check(s.gold == gold + 15,"gold unchanged")
		var snapshot := var_to_bytes([s.bag,s.gold,s.claimed])
		game.treasure()
		check(var_to_bytes([s.bag,s.gold,s.claimed]) == snapshot,"claim once")
		check(db.write(s),"save floor %d %s" % [floor_number,db.error])
		var loaded = Archive.new(db._directory.get_file(),true).read_slot(1)
		check(loaded != null and loaded.bag == s.bag and loaded.claimed == s.claimed,"reload")
		if loaded != null:
			game.restore(loaded)
			s = game.s
	var legacy := Session.new()
	legacy.begin(2, 7282, 1)
	legacy.s.flags.erase("mine_ruleset")
	legacy.move_to("dungeon","dungeon0",0,2)
	var prior: Dictionary = legacy.s.bag.duplicate(true)
	legacy.treasure()
	check(legacy.s.count("wood") == int(prior.get("wood",0)) and legacy.s.count("stone") == int(prior.get("stone",0)),"legacy base rewards unchanged")
	var full := Session.new()
	full.begin(3, 7282, 1)
	full.move_to("dungeon","dungeon0",0,2)
	var delta := (36 - Stock.slots(full.s.bag)) * 99
	check(full.s.trade({}, {"filler":delta}),"fill pack")
	var before := var_to_bytes([full.s.bag,full.s.gold,full.s.claimed])
	full.treasure()
	check(var_to_bytes([full.s.bag,full.s.gold,full.s.claimed]) == before,"full pack atomic")
	check(full.s.trade({"filler":99},{}),"free one stack")
	full.treasure()
	check(full.cache_collected() and full.s.count("crystal") == 1,"cache succeeds after space is freed")
	var other := Session.new()
	other.begin(5,7282,1)
	other.move_to("dungeon","dungeon1",1,2)
	var other_wood: int = other.s.count("wood")
	var other_stone: int = other.s.count("stone")
	other.treasure()
	check(other.s.count("wood") == other_wood and other.s.count("stone") == other_stone,"other dungeon has unchanged rewards")
	var claimed := Session.new()
	claimed.begin(6,7282,1)
	claimed.s.flags.erase("mine_ruleset")
	claimed.move_to("dungeon","dungeon0",0,1)
	claimed.treasure()
	var saved_bag: Dictionary = claimed.s.bag.duplicate(true)
	claimed.s.flags["mine_ruleset"] = 1
	claimed.treasure()
	check(claimed.s.bag == saved_bag,"already claimed legacy cache cannot grant again")
	# Exercise the promised homecoming use with only cache timber available.
	var home := Session.new()
	home.begin(4,7282,1)
	check(home.s.trade({"wood":home.s.count("wood")},{}),"isolate cache timber")
	home.move_to("dungeon","dungeon0",0,1)
	home.treasure()
	check(home.s.count("wood") == 2,"garden timber comes from cache")
	home.move_to("field","",0)
	var plot := Vector2i.MAX
	for x: int in range(-12,13):
		for y: int in range(-12,13):
			var spot := Vector2i(x,y)
			if home.craft.can_place(home.s,spot,"garden").is_empty():
				plot = spot
				break
		if plot != Vector2i.MAX:
			break
	check(plot != Vector2i.MAX,"garden site available")
	if plot != Vector2i.MAX:
		check(home.craft.place_block(home.s,plot,"garden") and home.s.count("wood") == 0 and home.s.craft.plots.has(plot),"cache timber builds garden at home")
	print("MINE SUPPLIES %d checks %d failures" % [n,failures])
	quit(1 if failures else 0)
