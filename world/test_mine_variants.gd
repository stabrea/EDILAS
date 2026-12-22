extends SceneTree
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
var checks := 0
var failures := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL mine variants: ",what)
func _initialize() -> void:
	var run := Session.new()
	run.begin(1,1927,0)
	var s = run.s
	var p = run.puzzle
	var save_folder := "mine_progress_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var save := Archive.new(save_folder,true)
	check(s.flags.get("mine_ruleset") == 1,"new journey enables variants")
	var cycle := Session.new()
	cycle.begin(2,1928,0,s)
	check(cycle.s.flags.get("mine_ruleset") == 1,"new game plus enables variants")
	for floor_no: int in range(1,4):
		run.move_to("dungeon","dungeon0",0,floor_no)
		s.pos = Vector2(run.world.lookup("shrine").p)
		check(p._rule(s) == [0,1,3][floor_no-1],"distinct new rule floor %d" % floor_no)
		check(not p.solved(s),"new floor unsolved")
		var before: int = p._read(s)
		p.act(s,"move:999:999")
		check(p._read(s) == before,"invalid stale move ignored")
		p.act(s,"guide")
		check(p._read(s) != before,"guide makes valid progress")
		check(p._rule(s) == [0,1,3][floor_no-1],"rule stays stable after progress")
		check(save.write(s),"new puzzle checkpoint writes")
		var restored = Archive.new(save_folder,true).read_slot(1)
		check(restored != null and p._rule(restored) == p._rule(s) and p._read(restored) == p._read(s),"new puzzle checkpoint retains rule and progress")
		p.act(s,"reset")
		check(p._rule(s) == [0,1,3][floor_no-1],"rule stays stable after reset")
		for i: int in 32:
			if p.solved(s): break
			p.act(s,"guide")
		check(p.solved(s),"guide solves floor %d" % floor_no)
		var value: int = p._read(s)
		p.act(s,"reset")
		check(p._read(s) == value,"solved reset ignored")
	# Existing journeys have no ruleset marker, even on an untouched floor.
	s.flags.erase("mine_ruleset")
	for floor_no: int in [2,3]:
		run.move_to("dungeon","dungeon0",0,floor_no)
		s.pos = Vector2(run.world.lookup("shrine").p)
		var key: String = p._key(s)
		s.flags.erase(key + "/rule")
		s.flags.erase(key)
		check(p._rule(s) == 0,"legacy untouched floor remains counterweight")
		s.flags[key] = 3
		check(p._rule(s) == 0 and p._read(s) == 3,"legacy partial remains counterweight")
		p.act(s,"reset")
		check(p._rule(s) == 0 and p._read(s) == 0,"legacy reset remains counterweight")
		s.flags[key] = p._goal(0,floor_no-1)
		check(p.solved(s),"legacy solved remains solved")
	check(save.write(s),"isolated disk save")
	var loaded = Archive.new(save_folder,true).read_slot(1)
	check(loaded != null and p.solved(loaded),"legacy solved survives reload")
	print("MINE VARIANTS ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
