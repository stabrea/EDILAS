extends "res://tests/pilgrimage.gd"
## Begins a real pilgrimage, finishes the campaign, then follows every lift.
## No teleportation, item grants or direct writes to game state.
const Cargo = preload("res://depths/cargo.gd")
const World = preload("res://world/world.gd")

func _lift(n: int) -> bool:
	if not _open("dungeon0","go:mines:lift"):
		return false
	if not _select("mines","lift","page:kit:%d" % n):
		return false
	var gear: String = ["lantern","pick","bell"][n % 3]
	var choice := "lower:%d:%s" % [n,gear]
	var kit := run.mines.panel(s,"kit:"+str(n))
	var route_id := ""
	for button: Dictionary in kit.rows:
		if button.id == choice:
			route_id = run.mines.act(s,choice)
	if route_id != "do:depth:%d"%n:
		return _fail("No working tool in lift")
	run.descend(n)
	return (s.place == "strata" and s.floor_no == n) or _fail("Failed to descend")

func _explore(n: int) -> bool:
	if s.mode != "dungeon" or s.place != "strata" or s.floor_no != n or s.region != World.strata_region(n):
		return _fail("Lost seam")
	if not _open("ledger","go:mines:ledger:%d"%n):
		return false
	if run.mines.panel(s,"ledger:%d"%n).body.find(World.strata_text(n)) < 0:
		return _fail("Wrong entry")
	if not _solve():
		return false
	if difficulty > 0 and (not _train() or not _clear()):
		return false
	if run.combat.cleared(s):
		floor_defeats += 1
	if n%5 == 1:
		if not _open("treasure","") or not _resume():
			return false
	if s.hp + 25 < s.max_hp and s.count("poultice"):
		if not _select("craft","bag","eat:poultice"):
			return false
	var result := _use("stairs")
	if n%5:
		return (result == "" and s.floor_no == n+1) or _fail("Blocked on %d"%n)
	if result != "go:mines:hold:%d"%n or not _resume():
		return _fail("Landing withheld")
	var id := "keep" if s.flags.depths.restored.has(s.region) else "share"
	var page := "hold:%d"%n
	if not _select("mines",page,"%s:%d" % [id,n]):
		return false
	if not _select("mines",page,"do:exit"):
		return false
	run.leave()
	if not _resume():
		return false
	print("  lift %d   %d fragments   %d restoration projects   %d hp" % [n,s.flags.depths.found.size(),s.flags.depths.restored.size(),s.hp])
	return s.mode == "field" and s.flags.depths.highest == n

func _play() -> bool:
	if not super._play():
		return false
	for n: int in range(6,121):
		if n%5 == 1:
			if not _open("home","") or not _open("bed","go:root:rest"):
				return false
			run.rest()
			if not _open("exit","") or not _lift(n):
				return false
		if not _explore(n):
			return false
	if s.flags.depths.restored.size()!=5 or s.flags.depths.proof.size()!=5 or s.flags.depths.found.size()!=115:
		return _fail("Unfinished restoration")
	if not _open("dungeon0","go:mines:lift") or not _select("mines","lift","page:council"):
		return false
	if not _select("mines","council","page:confirm:charter") or not _select("mines","confirm:charter","pledge:charter") or not _resume():
		return false
	if s.flags.depths.verdict != "charter" or run.mines.bonus(s,"yield") != 1.0:
		return _fail("Charter not in effect")
	if not _select("mines","lift","page:letter") or not run.mines.panel(s,"letter").body.ends_with("Nell"):
		return _fail("Final letter missing")
	if not _select("mines","lift","do:enter:dungeon0"):
		return false
	run.enter("dungeon0")
	if s.floor_no != 5 or run.world.lookup("spirit").is_empty():
		return _fail("Closing the case locked the spirit chamber")
	return _open("exit","") and _resume()
