extends RefCounted
## A tier is a three-floor expedition. The field selector does not change
## geometry or spend a keystone. Only opening an eligible tier commits it.
const State = preload("res://core/state.gd")
const LIMIT := 201
const CLOCK := 600.0
const BURDENS := {
	"teeth":["Red teeth","Enemies hit 25% harder and mark your flanks.",{"enemy_power":0.25}],
	"stone":["Salt armour","Enemies have 30% more health and wider attack circles.",{"enemy_armor":0.3}],
	"tide":["Undertow","Foes mark both ends of their attack. Lose 30 points of exposure resistance.",{"resistance":-0.3}],
	"pack":["The hunt","Foes move 35% faster.",{"fury":0.35}],
	"blood":["Blood moon","Below half health, foes flank you and hit 50% harder.",{}],
	"wane":["Low water","Below half stamina, circles widen and weapon power drops 25 points.",{}]
}
const BOONS := {
	"keel":["Steady keel","Gain 20 points of guard while above half stamina."],
	"spark":["Last spark","Below half health, gain 40 points of weapon power."],
	"coast":["Home current","Move 15% faster and recover 2 extra stamina per second."]
}
const WHISPERS := {
	1:"In a pool of still water you see someone crawling out of another pool. They turn and hold the lip open for you.",
	25:"A school slate. The same three characters copied again and again until the last row. Somebody there has drawn a hand.",
	50:"A postcard from a town with two suns. On the back, in your handwriting, a request for winter clothes.",
	75:"All the birds here sing on the inbreath. You think about that until the air in your lungs starts making a little sound too.",
	100:"The gatekeeper has a box of things travellers left behind. One hundred front door keys cut to the same lock.",
	125:"A map of this staircase from the side. You thought it went straight down. It has been winding round a tree.",
	150:"Through a crack in the tree you hear a man practising how to say sorry. Every time he gets to the end he tears out the page.",
	175:"The walls are paper now, pasted with the bad drafts of an apology. A single line survives in every one. We loved you.",
	200:"The last room is empty. Someone has carved a message into the stone and rubbed the grit away with their sleeve.\n\n“WE ARE SORRY. WE NEVER MEANT FOR THIS TO HAPPEN. IF YOU’RE READING THIS, YOU ARE THE LAST HOPE OF A WORLD WE DESTROYED WITH GOOD INTENTIONS.”\n\nThree signatures. A door marked 201 opens downwards.",
	201:"A rain of keys. People run out of their houses to pick through them. A woman in a wet coat holds one up to the light. “Here,” she says, in a voice as familiar as your own. “This one goes to Haven.”\n\nShe walks beside you to the door. On the other side hundreds of hands turn hundreds of locks."
}

static func candidates(high: int) -> Array[int]:
	# The long route trades away any skipped caches. The apology cannot be skipped.
	var options: Array[int] = []
	if high >= LIMIT:
		return options
	options.append(high + 1)
	if high >= 1 and high < 200:
		var next_scroll := 25 * (floori(high / 25.0) + 1)
		var plunge := mini(high + 10, next_scroll)
		if plunge > high + 1:
			options.append(plunge)
	return options

static func fee(s: State) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	if log.high == 0 or log.pass_day < s.day:
		return {}
	return {"essence":1} if s.count("essence") > 0 else {"crystal":3}

static func open_panel(s: State) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	var rows: Array = []
	var title := "The Moving Rift"
	var body := "The brass bell lies on the ground. A little water trickles from its mouth."
	if s.unlocked < 3 or s.level < 21:
		body += "\n\nFind the gate in the Drowned Depths. Reach rank B at level 21 to read its markings."
	elif not log.ticket.is_empty():
		var ticket: Dictionary = log.ticket
		title = "The Moving Rift   /   %d" % ticket.tier
		body = describe(ticket) + "\n\nYour keystone holds. Return for free at floor %d. The bell keeps its remaining time." % int(s.travel.get("floor:rift",1))
		rows.append(s.row("resume_rift", "Return to the breach", status(ticket)))
	elif int(log.high) >= LIMIT:
		body = "The bell has fallen silent. You still carry a key from a different Haven. This staircase ends here."
		rows.append(s.row("page:voices", "Read the messages"))
	else:
		var price := "Free today" if fee(s).is_empty() else ("1 essence" if fee(s).has("essence") else "3 crystal")
		body = "Each tier holds three floors. One burden, one gift. Escape or fall and the same stair waits for you.\n\nKeystone  •  %s. First crossing each day is free. Later keys use 1 essence or, if out, 3 crystal." % price
		for tier: int in candidates(log.high):
			var leap: int = tier - int(log.high)
			var note := "Skip %d tiers and their rewards permanently." % (leap - 1) if leap > 1 else "Take every step."
			rows.append(s.row("page:burden:%d" % tier, "Tier %d" % tier, note, "crystal"))
	rows.append(s.row("close", "Step away"))
	return {"title":title,"body":body,"rows":rows}

static func selection(s: State, page: String) -> Dictionary:
	var tier := int(page.get_slice(":",1))
	var risk := page.get_slice(":",2)
	var gift := page.get_slice(":",3)
	var rows: Array = []
	var heading := "Choose a burden"
	var body := "The bell takes something with each descent. " + scaling(tier)
	match page.get_slice(":",0):
		"burden":
			for id: String in BURDENS:
				rows.append(s.row("page:boon:%d:%s" % [tier,id], BURDENS[id][0], BURDENS[id][1]))
		"boon":
			if risk not in BURDENS:
				return open_panel(s)
			body = "%s   •   %s\n\nOne gift lasts for this tier. It ends on departure and returns if you resume." % [BURDENS[risk][0], BURDENS[risk][1]]
			heading = "Choose a gift"
			for id: String in BOONS:
				rows.append(s.row("page:bell:%d:%s:%s" % [tier,risk,id],BOONS[id][0],BOONS[id][1]))
		"bell":
			if risk not in BURDENS or gift not in BOONS:
				return open_panel(s)
			heading = "Ring the bell?"
			body = describe({"tier":tier, "risk":risk, "gift":gift}) + "\n\nNo time limit by default. A late crossing still earns the normal reward."
			var code := "ring:%d:%s:%s:" % [tier,risk,gift]
			rows.append(s.row(code+"silent","Descend quietly","Untimed. Keep all normal rewards."))
			rows.append(s.row(code+"timed","Ring it","Finish within 10 active minutes for 2 extra essence."))
	rows.append(s.row("back","Back"))
	return {"title":"Tier %d   /   %s" % [tier, heading], "body":body, "rows":rows}

static func scaling(tier: int) -> String:
	return "Depth adds %d%% enemy health and %d%% enemy damage." % [roundi(tier*0.5),roundi(tier*0.25)]

static func describe(run: Dictionary) -> String:
	return "%s   •   %s\n%s   •   %s\n%s" % [BURDENS[run.risk][0], BURDENS[run.risk][1], BOONS[run.gift][0], BOONS[run.gift][1], scaling(run.tier)]

static func enter(s: State, action: String) -> String:
	var log: Dictionary = s.flags.beyond
	if s.mode != "field" or s.unlocked < 3 or s.level < 21 or not s.near("rift") or not log.run.is_empty():
		s.notify("Stand at the Rift in the Drowned Depths with rank B.")
		return ""
	if action != "resume_rift":
		var text := action.get_slice(":",1)
		var tier := int(text)
		var risk := action.get_slice(":",2)
		var gift := action.get_slice(":",3)
		var bell := action.get_slice(":",4)
		if not log.ticket.is_empty() or text != str(tier) or tier not in candidates(log.high) or risk not in BURDENS or gift not in BOONS or bell not in ["silent","timed"]:
			s.notify("Choose an open tier, a burden and a gift.")
			return ""
		var cost := fee(s)
		if not cost.is_empty() and not s.trade(cost,{}):
			s.notify("Bring 1 essence or 3 crystal, or come back tomorrow for a free key.")
			return ""
		log.pass_day = s.day
		s.flags.rift_tier = tier
		s.travel.erase("floor:rift")
		log.ticket = {"id":"rift","tier":tier,"risk":risk,"gift":gift,"timed":bell=="timed","left":CLOCK}
	if log.ticket.is_empty():
		return ""
	log.run = log.ticket.duplicate(true)
	s.sound("mark")
	return "do:enter:rift"

static func bonus(run: Dictionary, key: String, hp: float, stamina: float) -> float:
	var value := 0.0
	if key == "enemy_power":
		value += run.tier * 0.0025
	elif key == "enemy_armor":
		value += run.tier * 0.005
	if run.risk == "blood" and hp < 0.5 and key == "enemy_power":
		value += 0.50
	elif run.risk == "wane" and stamina < 0.5 and key == "power":
		value -= 0.25
	else:
		value += float(BURDENS[run.risk][2].get(key,0))
	if run.gift == "keel" and stamina > 0.5 and key == "guard":
		value += 0.20
	elif run.gift == "spark" and hp < 0.5 and key == "power":
		value += 0.40
	elif run.gift == "coast":
		if key == "speed":
			value += 0.15
		if key == "stamina":
			value += 2.0
	return value

static func tick(s: State, run: Dictionary, dt: float) -> void:
	if not run.timed or run.left <= 0.0:
		return
	var old: float = run.left
	run.left = maxf(0.0, old - dt)
	if run.left < 0.0000001:
		run.left = 0.0
	if old > 60.0 and run.left <= 60.0:
		s.notify("One minute until the bell falls silent.")
		s.sound("warning")
	if run.left <= 0.0:
		s.notify("The bell has fallen silent. Normal rewards remain.")
		s.sound("mark")

static func status(run: Dictionary) -> String:
	var seconds := ceili(run.left)
	var time := "  ·  %d:%02d" % [floori(seconds / 60.0), seconds % 60] if run.timed else ""
	return "Rift %d  ·  %s  ·  %s%s" % [run.tier,BURDENS[run.risk][0],BOONS[run.gift][0],time]

static func record(s: State, run: Dictionary) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	var tier: int = run.tier
	var fast: bool = run.timed and run.left > 0.0
	var value := 1 + floori(tier / 50.0)
	log.high = tier
	log.ticket = {}
	log.fast = log.fast or fast
	log.seals[run.risk] = true
	if tier % 5 == 0:
		s.mark.resolve += 1
	var report: String = WHISPERS.get(tier, "The stair winds away beneath the surf. A new number appears on the brass.")
	if fast:
		report += "\n\nThe bell is still ringing. Two extra essence."
	if tier % 5 == 0:
		report += "\n\n+1 Resolve Board point."
	var stock := {"essence":value + int(fast) * 2, "crystal":2 + value}
	if tier >= 50:
		stock["feast@%d" % mini(4, value-1)] = 1
	return {"title":"Tier %d   /   Crossed" % tier, "body":report, "gain":stock, "gold":20+value*10}
