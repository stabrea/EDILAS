extends "res://tests/pilgrimage.gd"

## Run with the default Story route on seed 1927. After a full campaign,
## collect stock with regular commands, build a workshop, craft and wield
## each weapon, and prove that the saved kit and its last equipped style load.
const Stock = preload("res://craft/stock.gd")
const Book = preload("res://craft/book.gd")
const Catalog = preload("res://combat/catalog.gd")
const SHOPS := {"loom":Vector2i(-6,7),"arcane":Vector2i(-5,7),"anvil":Vector2i(-4,7)}
const ROCKS := [Vector2i(8,3),Vector2i(9,5),Vector2i(-9,2),Vector2i(-12,2),Vector2i(-10,0)]
const TREES := [
	Vector2i(-9,4),Vector2i(-10,6),Vector2i(-9,9),Vector2i(7,4),Vector2i(9,8),
	Vector2i(8,-4),Vector2i(6,-7),Vector2i(6,-8),Vector2i(3,-8),
	Vector2i(0,-8),Vector2i(-5,-8),Vector2i(-7,-8),Vector2i(-9,-8),Vector2i(-11,-8)
]

func _play() -> bool:
	if not super._play() or not _provision():
		return false
	if not _open("furnace","go:craft:recipes:furnace"):
		return false
	for i: int in 4:
		if not _make("iron", 3):
			return false
	if not _make("star_metal",3):
		return false
	if not _walk(Vector2i(-5,8),0):
		return false
	for id: String in SHOPS:
		var site: Vector2i = SHOPS[id]
		if not _select("craft","build","do:build:"+id) or not run.craft.place_block(s,site,id):
			return _fail("Build failed at " + str(site))
	if not _resume():
		return false
	for recipe: String in ["cloth","cloth","cloth","cloth","leather","leather","leather","leather","leather","leather",
			"coil","coil","sword_oil","sword_oil","rune","rune"]:
		if not _make(recipe,1):
			return false
	for id: String in Stock.WEAPONS:
		if id != "sword" and not _make(id,1):
			return false
	if not _resume():
		return false
	if not Catalog.WEAPONS.has_all(Stock.WEAPONS) or Stock.WEAPONS.size() != 18:
		return _fail("Mismatch between production and combat weapon rosters")
	for item: String in Stock.WEAPONS:
		if not _select("combat","gear","equip:"+item) or s.weapon != item:
			return _fail("Failed to wield " + item)
		var before: int = s.battle.sequence
		_tick(Vector2.ZERO,true)
		for frame: int in 95:
			_tick(Vector2.ZERO,false)
		if s.battle.sequence <= before:
			return _fail("Failed to attack with " + item)
	if not _resume() or s.weapon != "dual" or not s.bag.has_all(Stock.WEAPONS):
		return _fail("Incomplete equipment after reload")
	print("ARSENAL PASS 18 wielded, 17 forged plus starter sword • day %d • %d occupied slots • %d production batches" % [s.day, Stock.slots(s.bag),s.craft.finished])
	return true

func _provision() -> bool:
	if s.count("hide") < 9:
		run.warp("town4")
		if not s.near("town4"):
			return _fail("No route to Grimwatch")
		for i: int in range(9-s.count("hide")):
			if not _select("social","market","cash:*:buy:hide:*"):
				return false
		run.warp("town0")
	if s.count("hide") < 9:
		return _fail("Insufficient hide after trading")
	for morning: int in 6:
		for p: Vector2i in ROCKS:
			if s.count("ore") >= 26:
				break
			if not run.eco.depleted(s,p):
				_use_at("ore",p)
		for p: Vector2i in TREES:
			if s.count("wood") >= 55:
				break
			if run.world.tile(p).object == "tree" and not run.eco.depleted(s,p):
				_use_at("tree",p)
		if not error.is_empty():
			return false
		if s.count("ore") >= 26 and s.count("wood") >= 55:
			return true
		if not _open("home","") or not _open("bed","go:root:rest"):
			return false
		run.rest()
		if not _open("exit",""):
			return false
	return _fail("Ran out of gathering days")

func _make(item: String, n: int) -> bool:
	var recipe: Dictionary = Book.RECIPES[item]
	var station: String = recipe.station
	var before := s.count(item)
	if station == "workbench" and not s.near(station):
		if not _open(station, "go:craft:recipes:workbench"):
			return false
	if station in SHOPS and not s.near(station):
		if not _walk(SHOPS[station],1):
			return false
	if not _select("craft","recipes:"+station,"page:recipe:"+item):
		return false
	if not _select("craft","recipe:"+item, "make:%s:%d:0:*" % [item,n]):
		return false
	if recipe.has("time"):
		if s.craft.jobs.is_empty() or not _resume():
			return _fail("Failed to start " + item)
		for frame: int in (int(recipe.time) * n + 1) * 60:
			if s.craft.jobs.values()[0].done:
				break
			_tick(Vector2.ZERO,false)
		if not _select("craft","recipes:"+station,"claim:"+station+"*"):
			return false
	if s.count(item) != before + n * int(recipe.get("count",1)):
		return _fail("Production count mismatch for %s • %s" % [item,s.bag])
	return true
