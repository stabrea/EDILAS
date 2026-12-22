extends "res://tests/pilgrimage.gd"

## Reuse the campaign driver's real movement and save/load path. No direct
## writes to inventory, colony, position, clock, or character stats.
const GARDEN := Vector2i(-6, 7)
const FRAME := Vector2i(-5, 7)

func _initialize() -> void:
	if DirAccess.dir_exists_absolute("user://" + directory):
		quit(1)
		return
	run.begin(2,1927,1)
	s = run.s
	var ok := _homecoming()
	if not ok or not error.is_empty():
		printerr("HOMECOMING FAIL ", error, " at ",s.mode," ",s.pos," day ",s.day," bag ",s.bag," last ",s.messages.slice(-4))
		_cleanup()
		quit(1)
		return
	print("HOMECOMING PASS normal  ·  %d ticks, %.1f tiles walked, %d interactions, %d saves reloaded, day %d, %dg, stock %s" % [ticks,traveled,visits,reloads,s.day,s.gold,s.bag])
	_cleanup()
	quit(0)

func _use_cell(p: Vector2i, item: String, expected: String = "") -> bool:
	if not _walk(p,1):
		return false
	for candidate: Dictionary in run.candidates():
		if candidate.p == p and candidate.id == item:
			visits += 1
			var outcome := run.interact(candidate)
			return outcome == expected or _fail("Unexpected interaction " + item + " -> " + outcome)
	return _fail("Missing interaction " + item + " at " + str(p))

func _build_cell(p: Vector2i, item: String) -> bool:
	if not _select("craft","build","do:build:"+item):
		return false
	var reason := run.craft.can_place(s,p,item)
	if not reason.is_empty():
		return _fail("Cannot place " + item + " " + reason)
	return run.craft.place_block(s,p,item) or _fail("Failed to place " + item)

func _homecoming() -> bool:
	if _choice("intro","close") != "close":
		return false
	if not _use_cell(Vector2i(8,3),"ore") or s.count("ore") < 2:
		return _fail("Missing ore")
	if not _open("furnace","go:craft:recipes:furnace"):
		return false
	if not _select("craft","recipes:furnace","page:recipe:iron") or not _select("craft","recipe:iron","make:iron:1:0:*"):
		return false
	if not s.craft.jobs.has(Vector2i(7,-1)):
		return _fail("No smelter job")
	if not _resume() or not _walk(GARDEN,1) or not _build_cell(GARDEN,"garden"):
		return false
	if not _use_cell(GARDEN,"garden","go:craft:at:-6:7"):
		return false
	for cmd: String in ["plant:-6:7","water:-6:7"]:
		if not _select("craft","at:-6:7",cmd):
			return false
	if not _open("home","") or not _open("bed","go:root:rest"):
		return false
	run.rest()
	if not _resume() or not _open("exit",""):
		return false
	if not _use_cell(GARDEN,"garden","go:craft:at:-6:7") or not _select("craft","at:-6:7","harvest:-6:7"):
		return false
	if s.count("carrot") < 3 or s.count("seed") != 3:
		return _fail("Harvest did not return crop and seed")
	if not _open("furnace","go:craft:recipes:furnace"):
		return false
	for frame: int in 610:
		if s.craft.jobs[Vector2i(7,-1)].done:
			break
		_tick(Vector2.ZERO,false)
	if not _resume() or not _select("craft","recipes:furnace","claim:furnace*") or s.count("iron") != 2:
		return _fail("Could not collect smelted iron")
	if not _use_cell(Vector2i(-9,4),"tree"):
		return false
	if not _walk(FRAME,1):
		return false
	if Vector2(FRAME).distance_to(s.pos) < 0.95 and not _walk(FRAME+Vector2i.UP,0):
		return false
	for id: String in ["floor","wall","iron_beam","roof"]:
		if not _build_cell(FRAME,id):
			return false
	if not _resume() or not s.blocked(FRAME) or s.blocks[FRAME].size() != 4:
		return _fail("Stacked frame or collision lost on load")
	if not _open("tavern","") or not _open("stove","go:craft:recipes:stove"):
		return false
	if not _select("craft","recipes:stove","page:recipe:stew") or not _select("craft","recipe:stew","make:stew:1:1:*"):
		return false
	if s.count("stew@1") + s.count("stew@2") != 1:
		return _fail("Missing seasoned stew")
	if not _open("bar","go:social:tavern") or not _select("social","tavern","page:list") or not _select("social","list","bar:*:list:stew@*"):
		return false
	if not _select("social","tavern","bar:*:seat:*") or not _resume():
		return false
	if not _select("social","tavern","bar:*:serve:stew@*") or not _resume():
		return false
	return (s.social.inn.total == 1 and s.social.inn.stock.is_empty() and s.gold > 90 and s.day == 2) or _fail("Missing service income")
