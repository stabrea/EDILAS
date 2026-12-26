extends RefCounted
## Campaign state changes only through spatial interactions, confirmed choices and
## arena victories. The journal reconstructs text from durable discoveries.
const State = preload("res://core/state.gd")
const GateMemory = preload("res://story/gate_memory.gd")
const Scenes = preload("res://story/scenes.gd")
const Letters = preload("res://story/letters.gd")
const Martha = preload("res://story/martha.gd")
const Marcus = preload("res://story/marcus.gd")
const Whispers = preload("res://story/whispers.gd")
const World = preload("res://world/world.gd")
const Book = preload("res://story/book.gd")
const Endings = preload("res://story/endings.gd")
const BOSSES := ["harvest", "blight", "stone", "kraken", "wyrm", "sovereign", "source"]
const COURT := {
	"forgive":["Let Grimm make amends", "A second lining grants +2 armor."],
	"banish":["Send him into exile", "Take his hammer. +3 damage. He leaves with the Herald."],
	"trial":["Call the watch", "Collect the magistrate's bounty. +90 gold. Grimm faces prison."],
}
const FACTIONS := {
	"guard":["Admiral Kael   •   Tide Guard", "The Guard will ration supplies. +2 armor."],
	"seekers":["Mirena   •   Depth Seekers", "Divers get first claim on the ruins. +3 damage."],
	"free":["Voss   •   Free Port", "Open the locks to trade. 6% shop discount."],
	"deceit":["Sell the key three times", "Take 120 gold. Prices rise by 5%. Expect a fight over the pier."],
	"unity":["Feed all three crews", "Share a stew and a tonic for a truce. +2 armor and 4% shop discount."],
}
const RELICS := ["Crystal Dust", "Green spindle", "Brass hinge", "Pearl", "Hour hand", "Empty needle", "Fivefold key"]

func start(s: State) -> void:
	s.story = {"arrivals":{}, "clears":{}, "leaves":{}, "ruins":{}, "spirit":{}, "seals":0, "song":0}

func target(s: State) -> String:
	if s.ending != "":
		return "tavern" if int(s.story.song) < 13 else ""
	var i := s.unlocked
	if s.story.get("source", false):
		return "gate6"
	if i == 0:
		if not s.story.get("ember", false):
			return "hearth" if s.mode == "room" and s.place == "home" else "home"
		if not s.story.get("water", false):
			return "well"
	if not s.story.arrivals.has(i) or (i == 3 and not s.flags.get("faction", "")):
		return "town%d" % i
	if not s.story.clears.has(i):
		return "dungeon%d" % i
	if i == 0 and not s.flags.get("ritual", false):
		return "altar"
	if i == 2 and not s.flags.get("betrayal", ""):
		return "town2"
	return "gate%d" % i

func objective(s: State) -> String:
	if s.ending != "":
		if int(s.story.song) < 13:
			return "Hear Harold’s last verse at the tavern bar"
		return "Explore, rebuild or take on a rift"
	if s.story.get("source", false):
		return "Choose at the Gate or in your journal"
	if s.mode == "dungeon" and s.place == "dungeon%d" % s.unlocked and not s.story.clears.has(s.unlocked):
		return "Clear the floor and reach the stairs"
	var id := target(s)
	match id:
		"home", "hearth": return "Take the Spirit Ember from the farmhouse hearth"
		"well": return "Draw Purified Water at Haven’s well"
		"town0": return "Meet Thomas at Haven’s Community Hall"
		"altar": return "Renew the ward at Eldric’s altar"
		"town3": return "Choose a crew in Port Duskfall"
		"gate5": return "Hear the Sovereign’s offer at the gate"
		"gate6":
			if not s.story.get("herald", false):
				return "Face the Herald at the Final Gate"
	if id == "town2" and s.story.clears.has(2):
		return "Return to Grimm’s forge in Ironhold"
	if id.begins_with("town"):
		return "Visit %s in %s" % [Scenes.TOWNS[s.unlocked], Scenes.REGIONS[s.unlocked]]
	if id == "dungeon0":
		return "Bring Crystal Dust home from the Old Mines"
	if id.begins_with("dungeon"):
		return "Clear the %s" % Scenes.DUNGEONS[s.unlocked]
	return "Face %s at the gate" % Scenes.NAMES[s.unlocked]

func _prepared(s: State, i: int) -> bool:
	return s.story.arrivals.has(i) and (i != 3 or s.flags.get("faction", "") != "")

func _ready(s: State, i: int) -> bool:
	if not _prepared(s, i) or not s.story.clears.has(i):
		return false
	match i:
		0: return s.flags.get("ritual", false)
		2: return s.flags.get("betrayal", "") != ""
		6:
			for earlier: int in range(1, 6):
				if not s.story.clears.has(earlier):
					return false
	return true

func _materials(s: State) -> Array[String]:
	var missing: Array[String] = []
	if not s.story.clears.has(0):
		missing.append("Crystal Dust   •   Slime King, Old Mines floor 5")
	if not s.story.get("water", false):
		missing.append("Purified Water   •   Haven’s well")
	if not s.story.get("ember", false):
		missing.append("Spirit Ember   •   Farmhouse hearth")
	return missing

func _page(id: String) -> String:
	return "go:story:" + id

func whispers(s: State) -> void:
	Whispers.check(s)

func interact(s: State, id: String) -> String:
	whispers(s)
	Book.visit(s, id)
	match id:
		"hearth":
			if s.mode == "room" and s.place == "home" and not s.story.get("ember", false):
				s.story.ember = true
				s.sound("mark")
				return _page("ember")
		"well":
			if not s.story.get("water", false):
				if not s.story.get("ember",false): s.story.well_first = true
				s.story.water = true
				s.sound("mark")
				return _page("water")
		"altar":
			return _page("renewal" if s.flags.get("ritual", false) else "altar")
		"spirit":
			if not s.flags.get("ritual", false):
				return _page("wall")
			Whispers.hear(s, "nexus")
			var step := Book.spirit(s)
			s.story.spirit[step] = true
			return _page("spirit:%d" % step)
		"stairs":
			return _stairs(s)
		"marcus":
			if Marcus.visit(s):
				return _page("marcus_watch")
		"thomas":
			if not s.story.arrivals.has(0):
				return _arrive(s, 0)
	# Compare exact anchor IDs. Optional sites (including dungeon10) never
	# become a story dungeon through a loose substring or a numerical cast.
	for i: int in range(s.unlocked + 1):
		if id == "town%d" % i:
			return _arrive(s, i)
		if id == "ruin%d" % i:
			if not s.story.ruins.has(i):
				s.story.ruins[i] = true
				s.award("exploration", 12)
				s.sound("quest")
				if s.story.ruins.size() == 7:
					s.notify("Old World projector restored   •   +3 damage")
					_bonus(s, "damage", 3.0)
			return _page("ruin:%d" % i)
		if id == "dungeon%d" % i and not _prepared(s, i):
			return _page("brief:%d" % i)
		if id == "dungeon0":
			Whispers.hear(s, "mine")
		if id == "gate%d" % i and i == s.unlocked and s.ending.is_empty():
			if not _ready(s, i):
				return _page("blocked")
			if i == 0:
				Whispers.hear(s, "guardian")
			if i == 6:
				if s.story.get("source", false):
					return _page("fate")
				if not s.story.get("herald", false):
					return _page("herald")
			return _page("gate:%d" % i)
	return ""

func _arrive(s: State, i: int) -> String:
	if not s.story.arrivals.has(i):
		s.story.arrivals[i] = true
		s.sound("talk")
		return _page("arrival:%d" % i)
	if i == 2 and s.story.clears.has(2) and s.flags.get("betrayal", "") == "":
		return _page("betrayal")
	if i == 3 and s.flags.get("faction", "") == "":
		return _page("harbor")
	return ""

func _stairs(s: State) -> String:
	var i := s.unlocked
	if s.mode != "dungeon" or s.place != "dungeon%d" % i or s.floor_no != World.DEPTHS[i]:
		return ""
	if not _prepared(s, i) or s.story.clears.has(i):
		return ""
	if i == 0:
		return "do:boss:slime"
	return _clear(s, i)

func _clear(s: State, i: int) -> String:
	s.story.clears[i] = true
	if i == 0:
		Book.leaf(s, 2)
	if i == 5:
		s.flags.awakened = true
	s.sound("mark")
	s.notify("Secured   •   " + RELICS[i])
	return _page("found:%d" % i)

func won(s: State, boss_id: String) -> String:
	var i := s.unlocked
	if boss_id == "slime" and i == 0 and not s.story.clears.has(0) and _prepared(s, 0):
		return _clear(s, 0)
	if not _ready(s, i) or s.story.get("source", false):
		return ""
	if i == 6 and not s.story.get("herald", false):
		if boss_id != "herald":
			return ""
		s.story.herald = true
		s.award("combat", 50)
		return _page("herald_down")
	if boss_id != BOSSES[i]:
		return ""
	return _advance(s, i, false)

func _advance(s: State, i: int, deal: bool) -> String:
	if i == 1:
		s.flags.injured = true
		if s.companion == "marcus":
			s.companion = ""
	if i == 5:
		s.flags.deal = deal
	if i == 6:
		s.story.source = true
	else:
		s.unlocked = i + 1
		s.chapter = i + 2
		s.notify("Road open   •   " + Scenes.REGIONS[i + 1])
	s.award("social" if deal else "combat", 50)
	return _page("pact" if deal else "after:%d" % i)

func _bonus(s: State, stat: String, value: float) -> void:
	s.modifiers[stat] = float(s.modifiers.get(stat, 0.0)) + value

func _decision(s: State, choice: String) -> String:
	var trial := COURT.has(choice)
	var name := "betrayal" if trial else "faction"
	var town := 2 if trial else 3
	if not s.near("town%d" % town) or not s.story.arrivals.has(town) or s.unlocked != town:
		return "close"
	if (trial and not s.story.clears.has(2)) or s.flags.get(name, "") != "":
		return "close"
	match choice:
		"unity":
			var stew := Martha.ingredient(s, "stew")
			var tonic := Martha.ingredient(s, "tonic")
			if stew == "" or tonic == "" or not s.trade({stew:1, tonic:1}, {}):
				s.notify("Bring one root stew and one tonic. The crews will wait.")
				return ""
			_bonus(s, "armor", 2.0)
		"forgive", "guard": _bonus(s, "armor", 2.0)
		"banish", "seekers": _bonus(s, "damage", 3.0)
		"trial": s.gold += 90
		"deceit": s.gold += 120
	s.flags[name] = choice
	s.sound("quest")
	return "page:verdict:" + choice

func act(s: State, action: String) -> String:
	if action.begins_with("rescue:"):
		return GateMemory.choose(s,action)
	if action.begins_with("care:"):
		return Martha.deliver(s, action)
	if action.begins_with("watch:"):
		return Marcus.act(s, action)
	if COURT.has(action) or FACTIONS.has(action):
		return _decision(s, action)
	if action.begins_with("seal:") and not s.flags.get("ritual", false):
		if not s.near("altar") or not _materials(s).is_empty():
			return "close"
		if action != "seal:%d" % s.story.seals:
			return ""
		s.story.seals += 1
		s.sound("mark")
		if s.story.seals == 3:
			s.flags.ritual = true
			Book.leaf(s, 8)
			s.award("exploration", 30)
			s.notify("Haven’s ward is restored. The Harvest Horror wakes.")
			return "page:renewal"
		return "page:altar"
	if action.begins_with("fight:") or action == "deal":
		var i := s.unlocked
		if not s.near("gate%d" % i) or not _ready(s, i) or s.story.get("source", false):
			return "close"
		if action == "deal" and i == 5:
			return _advance(s, i, true)
		var foe: String = BOSSES[i]
		if i == 6 and not s.story.get("herald", false):
			foe = "herald"
		if action == "fight:" + foe:
			return "do:boss:" + foe
		return "close"
	if action.begins_with("choose:") and s.ending.is_empty():
		var choice := action.trim_prefix("choose:")
		Endings.commit(s, choice)
		if s.ending != "":
			return "page:ending:0"
	if action == "return" and s.ending != "" and not s.story.get("homecoming", false) and s.mode == "field":
		s.story.homecoming = true
		return "do:home"
	return "close"

func _view(title: String, body: String, rows: Array = [], portrait: String = "") -> Dictionary:
	if rows.is_empty():
		rows = [{"id":"close", "label":"Continue"}]
	return {"title":title, "body":body, "rows":rows, "portrait":portrait}

func panel(s: State, page: String) -> Dictionary:
	# Back navigation after an ending must not advertise discarded options.
	if page.get_slice(":", 0) in ["fate", "confirm", "laws"] and not s.ending.is_empty():
		return _journal(s)
	var data := _content(s, page)
	var picture := _plate(s, page)
	if not picture.is_empty():
		data.vignette = picture
	return data

func _plate(s: State, page: String) -> String:
	var branch := page.get_slice(":", 0)
	match branch:
		"intro": return "dawn"
		"rescue": return "letter"
		"water": return "well" if GateMemory.lit(s) else "well_first"
		"renewal", "altar", "spirit": return "altar"
		"arrival": return ["sacrifice", "grove", "forge", "harbor", "bone", "rift", "gate"][int(page.get_slice(":", 1))]
		"betrayal": return "forge"
		"herald", "fate": return "gate"
		"leaf", "ember": return "letter"
		"ending":
			var frame := int(page.get_slice(":", 1))
			if s.ending == "paradise":
				return ["paradise", "letter", "sacrifice"][frame] if frame in [0,1,2] else ""
			if s.ending == "sacrifice":
				return "letter" if frame == 2 else "sacrifice"
			return "ascension"
	return ""

func _content(s: State, page: String) -> Dictionary:
	var parts: PackedStringArray = page.split(":")
	var key := parts[1] if parts.size() > 1 else ""
	var i := int(key)
	match parts[0]:
		"intro":
			return _view("Marcus   •   At the gate", Scenes.INTRO, [
				s.row("close", "Take the farmhouse key", "", "lantern"),
				s.row("page:rescue", "Where did you find me?", "", "mark"),
			], "marcus")
		"rescue":
			return GateMemory.rescue(s)
		"ember":
			return _view("The second place",GateMemory.ember(s),[
				s.row("close","Keep the ember",objective(s),"campfire"),
				s.row("page:leaf:0","Read her first page","","book")
			],"grandmother")
		"water":
			return _view("The standing stones",GateMemory.water(s),[
				s.row("close","Keep the flask",objective(s),"waystone"),
				s.row("page:leaf:6","Unfold the page","","book")
			])
		"arrival":
			var options := [s.row("close", "Take the road", objective(s), "map")]
			if i == 0:
				var scene := "Thomas lays a thorn on the table. “This grew through the schoolhouse floor. Your grandmother’s ward used to stop them at the wall.”"
				if GateMemory.memory(s)!="":
					scene = "“Those children you brought home? My grandchildren.” Thomas lays a thorn on the table. “I pulled this from their bedroom floor.”"
				scene += "\n\n“Eldric needs Crystal Dust to anchor the ward. Five floors down in the Old Mines. Take food.”"
				var onward := "Set out for the mines" if target(s)=="dungeon0" else "Help Haven"
				return _view("Thomas   •   The failing ward",scene,[
					s.row("close",onward,objective(s),"map"),
					s.row("page:read:arrival:0","Ask about Grandmother","","book")],Scenes.FACES[0])
			if i == 3 and not s.flags.get("faction", ""):
				options = [s.row("page:harbor", "Hear the three crews"), s.row("close", "Decide later")]
			return _view("%s   •   %s" % [Scenes.TOWNS[i], Scenes.LEADS[i]], Scenes.arrival(s, i), options, Scenes.FACES[i])
		"brief":
			var request: String = "Visit %s before descending. %s has news of the route." % [Scenes.TOWNS[i], Scenes.LEADS[i]]
			if i == 3:
				request = "The diving crews are waiting for your decision. Return to Port Duskfall."
			return _view(Scenes.DUNGEONS[i], request)
		"blocked":
			return _view("The gate is quiet", objective(s) + ". The sentinel will wait.")
		"found":
			var options := [s.row("do:exit", "Return to the road", objective(s)), s.row("close", "Stay a little longer")]
			return _view("%s   •   %s" % [Scenes.DUNGEONS[i], RELICS[i]], Scenes.DISCOVERIES[i], options, ["", "wanderer", "", "", "wanderer", "", ""][i])
		"altar":
			return _altar(s)
		"renewal":
			return _view("The light beneath Haven", "You hear the little bell above your grandmother's door. Three figures in silhouette are arguing in front of a golden gate. Something on the other side has stopped to listen.\n\n" + GateMemory.light(s) + " Far below, a stone door opens on the fifth floor of the mines. A field at the border stands upright and begins to walk.", [
				s.row("close", "Leave the altar", "The ward holds. Find the Harvest Horror at the border.")
			], "eldric")
		"wall":
			return _view("A voice in the rock", "“I'd open it for you if I could. Look how much of the sky comes through when you put your hand on the stone.”\n\nThree seals hold the door. Renew Haven's ward to reach the voice.")
		"spirit":
			return _view("Ancient Spirit   •   The fourth", Letters.SPIRIT[i], [s.row("close", "Leave the stool", "Return as you collect artifacts to hear the rest.")], "spirit")
		"ruin":
			var options := [s.row("close", "Take the memory", "%d / 7   •   Recorded in the journal" % s.story.ruins.size())]
			if s.story.ruins.size() == 7:
				options.push_front(s.row("page:film", "Turn the crank"))
			return _view(Scenes.REGIONS[i] + "   •   Ruin", Letters.RUINS[i], options)
		"harbor":
			return _choices(s, "The key to the harbor", "Your choice reaches Grimwatch. Share the lowest grades first.", FACTIONS, "")
		"betrayal":
			return _choices(s, "The length of a stride", Scenes.BETRAYAL, COURT, "grimm")
		"verdict":
			return _view("Word spreads", Scenes.RESPONSE[key], [s.row("close", "Continue", objective(s))])
		"gate":
			var options := [s.row("fight:" + BOSSES[i], "Face " + Scenes.NAMES[i]), s.row("close", "Prepare first")]
			if i == 5:
				options[0] = s.row("fight:sovereign", "Refuse and fight", "Keep your freedom at the Final Gate.")
				options.push_front(s.row("deal", "Promise to destroy the Gate", "Pass without a fight. Honor the oath for +2 armor, break it for −2."))
			return _view(Scenes.NAMES[i], Scenes.GATES[i], options)
		"after":
			var options := [s.row("close", "Continue", objective(s))]
			if i == 6:
				options = [s.row("page:fate", "See the garden"), s.row("close", "Leave the choice for later", "Reopen it at the Gate or in your journal.")]
			return _view("Chapter %d   •   %s" % [i + 1, Scenes.CHAPTERS[i]], Scenes.AFTER[i], options, ["eldric","marcus","","","wanderer","",""][i])
		"pact":
			return _view("A black stitch", Scenes.RESPONSE.deal, [s.row("close", "Cross the threshold", objective(s))])
		"herald":
			return _view("The Herald", Scenes.HERALD, [s.row("fight:herald", "Knock a second time", "Challenge the Herald"), s.row("close", "Turn back for now")], "herald")
		"herald_down":
			return _view("A small light", Scenes.HERALD_AFTER, [s.row("close", "Prepare to face the Source", "Return to the gate when ready.")], "herald")
		"fate":
			return _view("The Gardener   •   One empty chair", "The bird repeats its song. Below, a spoon rattles in a bowl. Each path offers a preview. Your world will continue.", [
				s.row("page:confirm:paradise", "Paradise   •   Enter the garden", "", "garden"),
				s.row("page:confirm:sacrifice", "Sacrifice   •   Shatter the Gate", "", "slam"),
				s.row("page:laws", "Ascension   •   Become an Architect", "", "mark"),
				s.row("close", "Leave the decision open"),
			])
		"laws":
			var options := []
			for law: String in Endings.LAWS:
				options.append(s.row("page:confirm:" + law, Endings.TITLES[law], Endings.COSTS[law]))
			options.append(s.row("back", "Reconsider"))
			return _view("The first law", "You can make one lasting change. Where will you begin?", options)
		"confirm":
			return _view(Endings.TITLES[key], Endings.COSTS[key] + Endings.oath(s, key), [
				s.row("back", "Reconsider"),
				s.row("choose:" + key, "Make this choice", "Permanent for this journey."),
			])
		"ending":
			var frames := Endings.frames(s)
			if i >= frames.size():
				return _journal(s)
			var frame: Array = frames[i]
			var first_return: bool = not s.story.get("homecoming", false) and s.mode == "field"
			var options := []
			if i + 1 < frames.size():
				options.append(s.row("page:ending:%d" % (i + 1), "Continue"))
				if first_return:
					options.append(s.row("return", "Skip to Haven", "Replay the epilogue from the journal."))
			else:
				if first_return:
					options.append(s.row("return", "Wake in Haven", "Your homes, relationships and work continue.", "lantern"))
				options.append(s.row("close", "Remain here" if first_return else "Close"))
			return _view("%s   •   %s" % [s.ending.capitalize(), frame[0]], frame[1], options, frame[2] if frame.size() > 2 else "")
		"journal", "":
			return _journal(s)
		"chronicle":
			return _chronicle(s)
		"martha":
			return Martha.panel(s)
		"marcus_watch":
			return Marcus.panel(s)
		"whispers":
			return Whispers.panel(s)
		"read":
			# History never re-emits a gameplay command or grants a reward.
			var source := page.trim_prefix("read:")
			var entry := panel(s, source)
			if source == "arrival:0":
				# Remember who the thorn endangered, including the optional
				# grandchildren recognition, before Thomas's longer account.
				entry.body += "\n\n" + Scenes.arrival(s,0)
			entry.rows = [s.row("back", "Close the page")]
			return entry
	return Book.panel(s, page)

func _choices(s: State, title: String, body: String, table: Dictionary, face: String) -> Dictionary:
	var options := []
	for id: String in table:
		options.append(s.row(id, table[id][0], table[id][1]))
	options.append(s.row("close", "Decide later"))
	return _view(title, body, options, face)

func _altar(s: State) -> Dictionary:
	var missing := _materials(s)
	if not missing.is_empty():
		return _view("Eldric   •   The failing ward", "“Your grandmother held the line for a generation. We need all three seals to hold it for another.”\n\nStill needed\n" + "\n".join(missing), [], "eldric")
	var n: int = s.story.seals
	if n >= 3:
		return panel(s, "renewal")
	var guidance: String = [
		"“Your grandmother kept the Corruption out for a generation. Now it’s your turn. Brush the Crystal Dust into the grooves. Follow the curve of her hand.”",
		"“Pour the Purified Water. Watch how it finds every house. That's your street there, the last one on the left.”",
		"“Spirit takes a memory. Something small. Something you could find your way home by. Once you give it, the dark will know you.”\n\n" + GateMemory.offering(s),
	][n]
	var command: String = ["Set Earth", "Pour Water", "Kindle Spirit"][n]
	return _view("Eldric   •   Seal %d of 3" % (n + 1), guidance, [
		s.row("seal:%d" % n, command), s.row("close", "Pause the ritual", "The seals already placed will hold.")
	], "eldric")

func _journal(s: State) -> Dictionary:
	var i := s.chapter - 1
	var options := []
	if s.story.get("source", false) and s.ending.is_empty():
		options.append(s.row("page:fate", "Return to the choice", "Preview the consequences before deciding."))
	if not s.ending.is_empty():
		options.append(s.row("page:ending:0", "Remember the ending", s.ending.capitalize()))
	var text := objective(s) + "."
	if i == 0 and not s.flags.get("ritual", false):
		var missing := _materials(s)
		if not missing.is_empty():
			text += "\n\nStill needed for the ward\n" + "\n".join(missing)
		else:
			text += "\n\nAll three materials are safe. %d / 3 seals placed." % s.story.seals
	else:
		var secured: Array[String] = []
		for index: int in range(1, 6):
			if s.story.clears.has(index):
				secured.append(RELICS[index])
		text += "\n\nArtifacts   •   %d / 5" % secured.size()
		if not secured.is_empty():
			text += "     " + "  ·  ".join(secured)
		if s.flags.get("deal", false) and s.ending.is_empty():
			text += "\nYou promised to destroy the Gate."
	options.append(s.row("page:chronicle", "The road so far", "Revisit encounters and decisions", "map"))
	if s.chapter >= 2:
		options.append(s.row("page:martha", "A cough behind the counter", Martha.STEPS[Martha.stage(s)], "tonic"))
	if Marcus.available(s):
		options.append(s.row("page:marcus_watch", "Marcus • A place on the watch", "Find Marcus in Haven", "quest"))
	options.append_array(Book.rows(s))
	if s.story.has("whispers"):
		options.append(s.row("page:whispers", "Whispers", "%d / 10   •   A second hand in the margins" % s.story.whispers.size(), "mark"))
	options.append(s.row("close", "Close"))
	return _view("Chapter %d   •   %s" % [s.chapter, Scenes.CHAPTERS[i]], text, options)

func _chronicle(s: State) -> Dictionary:
	var options := [s.row("page:read:intro", "Marcus   •   At the gate")]
	options.append(s.row("page:read:rescue","What you carried"))
	if s.story.get("ember",false):
		options.append(s.row("page:read:ember","The second place"))
	if s.story.get("water",false):
		options.append(s.row("page:read:water","The standing stones"))
	for i: int in range(s.unlocked + 1):
		if s.story.arrivals.has(i):
			options.append(s.row("page:read:arrival:%d" % i, "%d   •   %s" % [i + 1, Scenes.TOWNS[i]]))
		if s.story.clears.has(i):
			options.append(s.row("page:read:found:%d" % i, Scenes.DUNGEONS[i], RELICS[i]))
		if i == 0 and s.flags.get("ritual", false):
			options.append(s.row("page:read:renewal", "Haven’s ward"))
		if i == 2 or i == 3:
			var flag := "betrayal" if i == 2 else "faction"
			var choice: String = s.flags.get(flag, "")
			if choice != "":
				var decision: Array = COURT[choice] if i == 2 else FACTIONS[choice]
				options.append(s.row("page:read:verdict:" + choice, decision[0], decision[1]))
		if i == 6 and s.story.get("herald", false):
			options.append(s.row("page:read:herald_down", "The Herald"))
		if i < s.unlocked or (i == 6 and s.story.get("source", false)):
			var id := "pact" if i == 5 and s.flags.get("deal", false) else "after:%d" % i
			options.append(s.row("page:read:" + id, Scenes.NAMES[i], "Oath taken" if id == "pact" else "Defeated"))
	for index: int in s.story.spirit:
		options.append(s.row("page:read:spirit:%d" % index, "Ancient Spirit   •   %d" % (index + 1)))
	options.reverse()
	options.append(s.row("back", "Back"))
	return _view("The road so far", "Newest first   •   Recorded in the Mark", options)

## Validate saved conversation routes after world hydration. A nested book, an
## action token, or an obsolete choice never becomes a live confirmation.
func resume_page(s: State, page: String) -> String:
	if page.length() > 32 or s.mode == "arena" or not s.story.has("arrivals"):
		return ""
	var permitted := false
	var i := s.unlocked
	var pending: bool = s.story.get("source", false) and s.ending.is_empty()
	match page:
		"intro":
			permitted = s.chapter == 1 and s.mode == "field" and s.story.arrivals.is_empty()
		"ember":
			permitted = s.place == "home" and s.story.get("ember", false)
		"water":
			permitted = s.near("well") and s.story.get("water", false)
		"altar", "renewal":
			if s.near("altar"):
				return "renewal" if s.flags.get("ritual", false) else "altar"
		"betrayal":
			permitted = i == 2 and s.near("town2") and s.story.clears.has(2) and not s.flags.get("betrayal", "")
		"harbor":
			permitted = i == 3 and s.near("town3") and s.story.arrivals.has(3) and not s.flags.get("faction", "")
		"marcus_watch":
			permitted = Marcus.available(s) and s.near("marcus")
		"pact":
			permitted = s.flags.get("deal", false) and s.near("gate5")
		"herald", "herald_down":
			permitted = i == 6 and s.near("gate6") and _ready(s, 6) and not s.story.get("source", false) and bool(s.story.get("herald", false)) == (page == "herald_down")
		"fate", "laws":
			permitted = pending
		_:
			var bits := page.split(":")
			if bits.size() != 2:
				return ""
			var key := bits[1]
			if bits[0] == "confirm":
				return "fate" if pending and Endings.TITLES.has(key) else ""
			if bits[0] == "verdict":
				var kind := "betrayal" if COURT.has(key) else "faction"
				return page if (COURT.has(key) or FACTIONS.has(key)) and s.flags.get(kind, "") == key else ""
			var index := int(key)
			if str(index) != key or index < 0 or index > 6:
				return ""
			match bits[0]:
				"arrival":
					permitted = index == i and s.story.arrivals.has(index) and (s.near("town%d" % index) or (index == 0 and s.near("thomas")))
				"found":
					permitted = s.mode == "dungeon" and s.place == "dungeon%d" % index and s.story.clears.has(index)
				"gate":
					permitted = index == i and s.near("gate%d" % index) and _ready(s, index) and (i != 6 or s.story.get("herald", false)) and not s.story.get("source", false)
				"after":
					permitted = s.near("gate%d" % index) and ((index < 6 and index + 1 == i) or (index == 6 and pending))
				"ending":
					permitted = s.ending != "" and index < Endings.frames(s).size()
				"spirit":
					permitted = index < Letters.SPIRIT.size() and s.story.spirit.has(index) and s.near("spirit")
	return page if permitted else ""
