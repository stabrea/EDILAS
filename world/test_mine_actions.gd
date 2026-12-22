extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
var checks := 0
var fails := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL mine stations: ",label)
func _initialize() -> void:
	var game := Session.new()
	game.begin(1,1927,0)
	var s = game.s
	var p = game.puzzle
	var folder := "mine_station_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var archive := Archive.new(folder,true)
	var ids := {"Wash the left root":"mine_valve_0","Wash the middle root":"mine_valve_1","Wash the right root":"mine_valve_2","Fill the little tank":"mine_tank_fill_small","Fill the big tank":"mine_tank_fill_big","Empty the little tank":"mine_tank_empty_small","Empty the big tank":"mine_tank_empty_big","Little to big":"mine_tank_small_to_big","Big to little":"mine_tank_big_to_small"}
	for floor_no: int in [2,3]:
		game.move_to("dungeon","dungeon0",0,floor_no)
		var first: String = "mine_valve_0" if floor_no == 2 else "mine_tank_fill_small"
		var target: Dictionary = game.world.lookup(first)
		check(not target.is_empty(),"station exists")
		if target.is_empty(): continue
		var initial: int = p._read(s)
		s.pos = Vector2(target.p) + Vector2(30,30)
		game.interact(target)
		check(p._read(s) == initial,"far action rejected")
		s.pos = Vector2(target.p)
		var forged := target.duplicate()
		forged.id = "mine_valve_99"
		game.interact(forged)
		check(p._read(s) == initial,"forged station rejected")
		for step: int in 32:
			if p.solved(s): break
			var rule: int = p._rule(s)
			var hint: String = p._hint(rule,p._read(s),p._goal(rule,p._number(s)))
			var station: Dictionary = game.world.lookup(ids.get(hint,""))
			check(not station.is_empty(),"hint has reachable station")
			if station.is_empty(): break
			s.pos = Vector2(station.p)
			var old: int = p._read(s)
			game.interact(station)
			check(p._read(s) != old,"station changes mechanism")
			check(archive.write(s),"station checkpoint")
			var snapshot = Archive.new(folder,true).read_slot(1)
			check(snapshot != null and p._read(snapshot) == p._read(s),"station progress reload")
		check(p.solved(s),"floor solved through stations")
		var solved_at: int = p._read(s)
		game.interact(target)
		check(p._read(s) == solved_at,"solved does not retrigger")
	print("MINE STATIONS ",checks," checks ",fails," failures")
	quit(1 if fails else 0)
