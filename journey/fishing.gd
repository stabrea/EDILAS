extends RefCounted

# A deliberate, turn-based line fight. Each pull is visible before the player
# chooses and has at least one safe response. Opening a panel cannot reroll it.
const State = preload("res://core/state.gd")
const Nodes = preload("res://journey/nodes.gd")
const FISH := {
	"trout":["Millstream trout", "A copper flash in the shallows. Try a short cast across the reeds."],
	"pike":["Briar pike", "A long wake and a quick bite. Cast out when the water is still."],
	"lantern":["Lantern koi", "An ember glows below the surface. Try the deeper water after dark or in rain."],
	"glass":["Glassfin", "A clear flank, a silver spine. Watch for it in the flooded coastlands."],
	"sun":["Crown of dawn", "Gold dust along the fins. A long cast where the world ends."]
}
const ACTIONS := {
	"wind":["Reel hard", 2, 2],
	"steady":["Follow the current", 0, 1],
	"give":["Give it line", -2, 1]
}

static func open(s: State, p: Vector2i) -> String:
	var eco: Dictionary = s.flags.eco
	var cast: Dictionary = eco.cast
	# Keep an unfinished line across a pause and reload, but never let it
	# follow a character to another part of the world or another day.
	if cast.get("stamp") != Nodes.key(s,p) or cast.get("day") != s.day:
		eco.serial += 1
		eco.cast = {
			"stamp":Nodes.key(s,p), "p":p, "day":s.day, "serial":eco.serial,
			"turn":0, "progress":0, "line":4, "species":""
		}
	return "go:eco:fish"

static func _valid(s: State, cast: Dictionary) -> bool:
	return not cast.is_empty() and cast.day == s.day and cast.stamp == Nodes.key(s,cast.p) and Nodes.error(s,cast.p,"fish").is_empty()

static func _species(s: State, p: Vector2i, deep: bool) -> String:
	if not deep:
		return "trout"
	var region := int(s.tile(p).get("region",s.region))
	if region == 6:
		return "sun"
	if region == 3:
		return "glass"
	if s.minute < 360 or s.minute >= 1080 or s.weather in ["rain","storm"] or Nodes.roll(s,p,"lantern") % 7 == 0:
		return "lantern"
	return "pike"

static func _pull(s: State, cast: Dictionary) -> int:
	var salt := "%s/%d" % [cast.species, cast.turn]
	return (Nodes.roll(s,cast.p,salt) % 5) - 2

static func _needed(id: String) -> int:
	return 3 if id == "trout" else 5

static func _journal(s: State, id: String) -> Dictionary:
	var book: Dictionary = s.flags.eco.log
	if not book.has(id):
		book[id] = {"seen":0, "caught":0, "lost":0}
	return book[id]

static func _haul(s: State, cast: Dictionary) -> Dictionary:
	var extra := clampi(int(s.mod("yield")), 0, 8)
	var items := {"fish":1 + extra}
	match cast.species:
		"pike": items["fish"] += 1
		"lantern": items["essence"] = 1
		"glass": items["crystal"] = 2
		"sun":
			items["essence"] = 1
			items["crystal"] = 2
	return items

static func _result(s: State, cast: Dictionary) -> String:
	var title: String = FISH[cast.species][0]
	var xp := 12 if cast.species == "trout" else 20
	if not Nodes.collect(s, cast.p, "fish", _haul(s,cast), xp, title + "  ·  "):
		return "close"
	var record := _journal(s,cast.species)
	record.caught += 1
	s.flags.eco.cast = {}
	return "close"

static func act(s: State, action: String) -> String:
	var cast: Dictionary = s.flags.eco.cast
	if not _valid(s,cast):
		s.notify("Find a fresh ripple within reach and cast again.")
		return "close"
	# Every button belongs to a specific cast and turn.
	var token := "%d:%d" % [cast.serial, cast.turn]
	if action.count(":") != 3 or not action.ends_with(":" + token):
		return ""
	var choice := action.get_slice(":",1)
	if cast.species == "":
		if choice not in ["deep","short"]:
			return ""
		cast.species = _species(s,cast.p,choice == "deep")
		var record := _journal(s,cast.species)
		record.seen += 1
		cast.turn += 1
		s.sound("fish")
		return ""
	if cast.progress >= _needed(cast.species):
		return _result(s,cast) if choice == "land" else ""
	if not ACTIONS.has(choice):
		return ""
	cast.line += _pull(s,cast) + int(ACTIONS[choice][1])
	cast.turn += 1
	if cast.line <= 0 or cast.line >= 8:
		s.notify("The line snapped. Give a strong fish some slack." if cast.line >= 8 else "The hook slipped free. Reel in when the line goes slack.")
		var record := _journal(s,cast.species)
		record.lost += 1
		s.flags.eco.cast = {}
		s.sound("error")
		return "close"
	cast.progress += int(ACTIONS[choice][2])
	if cast.progress >= _needed(cast.species):
		return _result(s,cast)
	s.sound("pick")
	return ""

static func panel(s: State) -> Dictionary:
	var cast: Dictionary = s.flags.eco.cast
	if not _valid(s,cast):
		return {"title":"Still water", "body":"Find a fresh ripple within reach to cast.", "rows":[s.row("close","Leave the bank")]}
	var token := ":%d:%d" % [cast.serial, cast.turn]
	if cast.species == "":
		var deep := _species(s,cast.p,true)
		return {
			"title":"The first cast",
			"body":"Cast from the bank. Read each pull before you reel. Landing costs 6 stamina.",
			"rows":[
				s.row("line:short"+token, "Cast by the reeds", "Quick catch   ·   1 fish before tool bonuses", "fish"),
				s.row("line:deep"+token, "Reach the deep water", FISH[deep][1], "fish"),
				s.row("close", "Leave the bank")
			]
		}
	var title: String = FISH[cast.species][0]
	var goal := _needed(cast.species)
	if cast.progress >= goal:
		return {"title":title, "body":"Still in the landing net. Make room, then return before dawn. Casting at a new pool releases this fish.", "rows":[s.row("line:land"+token,"Bring it in"),s.row("close","Leave it in the net")]}
	var delta := _pull(s,cast)
	var pull := "still" if delta == 0 else ("swimming away" if delta > 0 else "turning towards you")
	var body := "Tension %d/8   ·   Catch %d/%d\nFish %s (%+d). Keep the line between 1 and 7." % [cast.line,cast.progress,goal,pull,delta]
	var rows: Array[Dictionary] = []
	for cmd: String in ACTIONS:
		var move: Array = ACTIONS[cmd]
		var tension := int(cast.line) + delta + int(move[1])
		var valid := tension >= 1 and tension <= 7
		if not valid and s.difficulty == 0:
			continue
		var outcome := "+%d progress" % move[2] if valid else "Fish escapes"
		rows.append(s.row("line:"+cmd+token, move[0], "Line becomes %d   ·   %s" % [tension,outcome], "fish"))
	rows.append(s.row("close","Set down the rod","Resume here before dawn. Casting elsewhere releases this fish."))
	return {"title":title, "body":body, "rows":rows}

static func log_panel(s: State) -> Dictionary:
	var rows: Array[Dictionary] = []
	for id: String in FISH:
		var record: Dictionary = s.flags.eco.log.get(id,{})
		var suffix := "Unseen"
		if not record.is_empty():
			suffix = "%d seen   ·   %d landed   ·   %d lost" % [record.seen,record.caught,record.lost]
		rows.append(s.row("page:fishnote:" + id, FISH[id][0] + "   ·   " + suffix, FISH[id][1], "fish"))
	return {"title":"Silas’s river notes", "body":"Watch for silver rings. Each pool refills at dawn. Rare fish may bring a crystal or a pinch of essence up from the bed.", "rows":rows}
