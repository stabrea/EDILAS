extends "res://tests/pilgrimage.gd"
## Extends the full fresh campaign through all seven optional errands and
## a timed Rift. Use world commands and UI-advertised options, no state writes.

func _beyond(page: String, action: String, expected: String) -> bool:
	for option: Dictionary in run.beyond.panel(s,page).rows:
		if option.id != action:
			continue
		var received := action
		if not action.begins_with("page:") and not action.begins_with("do:"):
			received = run.beyond.act(s,action)
		return received == expected or _fail("%s expected %s, got %s" % [action,expected,received])
	return _fail("Unavailable choice %s on %s" % [action,page])

func _travel(town: int) -> bool:
	var place := "town%d" % town
	if not s.visited.has(place):
		return _fail("Unavailable town " + place)
	if s.battle.aggro:
		for frame: int in 600:
			if not s.battle.aggro:
				break
			if _tick(Vector2.ZERO, true) != "":
				return _fail("Danger while recalling town")
	run.warp(place)
	return s.near(place) or _fail("No fast travel to "+place)

func _rest() -> bool:
	if not _travel(0) or not _open("home","") or not _open("bed","go:root:rest"):
		return false
	run.rest()
	return _open("exit","")

func _court(id: String) -> bool:
	var answers := {"dungeon8":"saap","dungeon9":"asap","dungeon10":"sspsp","dungeon11":"asasp"}
	if not answers.has(id):
		return true
	var page := "court:" + id
	if not _beyond("receipt","page:"+page,"page:"+page):
		return false
	var record := page + ":r"
	for letter: String in answers[id]:
		if not _beyond(page,record+":"+letter,""):
			return false
		record += letter
		if record.length()==page.length()+4 and not _resume():
			return false
	var terms := "treaty" if route!=1 else "crown"
	if not _beyond(page,record+":"+terms,"page:"+page):
		return false
	return Session.Beyond.Courts.outcome(s,id)==terms or _fail("Terms lost")

func _cross(id: String) -> bool:
	run.enter(id)
	if not _resume():
		return false
	var length := run.world.floors(id)
	for floor_no: int in range(1,length+1):
		if s.mode != "dungeon" or s.place != id or s.floor_no != floor_no:
			return _fail("Unexpected expedition floor")
		if not _train() or not _solve() or not _clear():
			return false
		if not run.combat.cleared(s):
			return _fail("No real kill on "+id)
		floor_defeats += 1
		if floor_no == 1:
			if not _open("treasure","") or not _resume():
				return false
		if s.hp < s.max_hp - 25 and s.count("poultice") > 0 and not _select("craft","bag","eat:poultice"):
			return false
		var expected := "" if floor_no != length else "go:beyond:receipt"
		if not _open("stairs",expected):
			return false
	if not _court(id) or not _beyond("receipt","do:exit","do:exit") or not _resume():
		return false
	run.leave()
	print("  Crossed %s  ·  %d actual floors, HP %d / %d, kills %d" % [id,length,s.hp,s.max_hp,s.battle.kills])
	return true

func _errand(id: String) -> bool:
	var job: Dictionary = Session.Beyond.Book.SITES[id]
	if not _rest() or not _travel(job.region):
		return false
	if not _open(id,"go:beyond:site:"+id) or not _beyond("site:"+id,"enter:"+id,"do:enter:"+id):
		return false
	if not _cross(id) or not _travel(0):
		return false
	if job.who=="harold" and not _open("tavern",""):
		return false
	if not _walk(run.world.lookup(job.who).p,1):
		return false
	if not _beyond("jobs","page:site:"+id,"page:site:"+id) or not _beyond("site:"+id,"grant:"+id,"page:site:"+id):
		return false
	if job.who=="harold" and not _open("exit",""):
		return false
	return _resume()

func _play() -> bool:
	if not super._play():
		return false
	var start_ticks := ticks
	var start_kills: int = s.battle.kills
	print("  Postscript  ·  %s, starting level %d" % [s.ending,s.level])
	for id: String in Session.Beyond.Book.SITES:
		if not _errand(id):
			return false
	if not _rest() or not _travel(3) or not _open("rift","go:beyond:rift"):
		return false
	for choice: Array in [["rift","burden:1"],["burden:1","boon:1:stone"],["boon:1:stone","bell:1:stone:coast"]]:
		if not _beyond(choice[0],"page:"+choice[1],"page:"+choice[1]):
			return false
	if not _beyond("bell:1:stone:coast","ring:1:stone:coast:timed","do:enter:rift") or not _cross("rift"):
		return false
	if not s.flags.beyond.fast or s.flags.beyond.settled.size()!=7 or s.flags.beyond.pacts.size()!=4:
		return _fail("Missing postscript awards")
	if not _rest() or not _resume():
		return false
	print("  POSTSCRIPT PASS  ·  %d ticks, +%d kills, %d errands, 4 court outcomes, tier %d" % [ticks-start_ticks,s.battle.kills-start_kills,s.flags.beyond.settled.size(),s.flags.beyond.high])
	return true
