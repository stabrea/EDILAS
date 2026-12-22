extends RefCounted

## Each person leaves a handwritten proposal after their first good supper.
## A private commission trades goods now. A public one changes future shifts.
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")

const GUESTS := ["nell","cor","mira","venn","orla","senn","iven","ash"]
const NOTES := {
	"nell":[
		"The last lamp",
		"Nell counted twenty-nine pools of light on the climb down. One lamp had gone out. Her father used to keep it. Would you mend it for her, or bring it down to hang above the bar?",
		["Mend it on the hill",{"iron":1},{"crystal":2},"You can see all thirty lights from the window."],
		["Hang it over the door",{"wood":4},"+3 warmth at the inn","The first evening it burns, Nell brings her father to see it."]
	],
	"cor":[
		"Undelivered",
		"Cor has a sack of letters whose owners never came back. He can take them to the families, or follow the old post road until he finds where the trail went cold.",
		["Visit their kin",{"hide":1},{"stew@1":2},"Three kitchens send back supper. Cor eats his share on the doorstep."],
		["Mark a safe road",{"berry":4},"One more guest per day","A hand-drawn map of the safe trail goes up outside. New faces come in."]
	],
	"mira":[
		"A net with a hole in it",
		"A shoal of tiny blue fish has taken shelter in the shallows. Mira wants to net a few for the city's tanks. Her brother wants to fence off the bay until they grow.",
		["Stitch the mesh",{"hide":2},{"fish":6},"The children take turns feeding the blue fry behind glass."],
		["Fence the bay",{"wood":6},"+10 satisfaction for fish dishes","Blue scales flicker under every boat on the river."]
	],
	"venn":[
		"No more tally marks",
		"The mine captain carved seven lines in the doorpost when his crew came back alive. Next time, he says, there should be a bell in the dark or a bench for those who wait.",
		["Cast a bell for the mine",{"iron":2},{"ore":8,"crystal":1},"The miners ring once to descend, twice for daylight."],
		["Build a bench",{"wood":5},"Guests wait 30 minutes longer","The bench fills up before the first shift ends."]
	],
	"orla":[
		"Hands that shake",
		"Orla can set a broken arm with her eyes closed. After a double shift her hands shake too hard to lift a cup. She needs either a night off or an apprentice.",
		["Take her next shift",{"herb":3},{"tonic@1":1},"She sleeps until the bells ring for supper."],
		["Train a second pair of hands",{"carrot":4,"herb":2},"One clean plate at dawn","A new hand helps with washing up before rounds."]
	],
	"senn":[
		"The jar at the back",
		"Senn found his mother's old saffron tin, still sealed in wax. A collector offers a fair price. The cook would rather use every thread at the inn.",
		["Pack it for the road",{"wood":2,"iron":1},{"ale@2":2},"Senn spends the proceeds on a barrel for the staff."],
		["Season the stew",{"herb":4},"+10 satisfaction for stew","For a breath, Senn is eight years old again."]
	],
	"iven":[
		"The good china",
		"Lady Iven has inherited a hundred plates and a house full of empty chairs. She could pay you in silverware to catalogue the lot. Or you could ask her to lend the set to Harold.",
		["Catalogue the heirlooms",{"berry":5},{"iron":5},"She lets you keep five bent forks for the forge."],
		["Borrow the plates",{"stone":5},"One more plate before washing","Her finest plates hold trail mix as often as pie."]
	],
	"ash":[
		"A name for the receipt",
		"The envoy left a name on the bill. Just a name. You could seal the tab and send it to the League, or invite the stranger back on the same terms as everybody else.",
		["Seal the account",{"crystal":1},{"ember_cordial@1":1},"A bottle comes back with a letter of thanks in six hands."],
		["Keep an open table",{"fish":3},"+2g tip on good service","A name replaces a title in the book. A new custom begins."]
	]
}

static func invited(inn: Dictionary, guest: String) -> bool:
	return inn.get("answers",{}).get(guest,0) == 1

static func leave(inn: Dictionary, patron: int) -> void:
	var guest: String = GUESTS[patron]
	if not inn.has("answers"):
		inn.answers = {}
	if not inn.answers.has(guest):
		inn.answers[guest] = -1
		inn.note += "\nA note waits in the guestbook."

static func panel(s: State, page: String) -> Dictionary:
	var inn: Dictionary = s.social.inn
	var letters: Dictionary = inn.get("answers",{})
	var head := "Harold's guestbook"
	var body := "Serve a favourite with at least 80 satisfaction to hear a guest's story."
	var rows: Array = []
	var id := page.get_slice(":",1)
	if s.mode != "room" or s.place != "tavern":
		return {"title":head,"body":"Read these pages at the inn.","rows":[]}
	if letters.has(id) and NOTES.has(id):
		var entry: Array = NOTES[id]
		head = entry[0]
		body = entry[1]
		var decision: int = letters[id]
		for n: int in 2:
			var option: Array = entry[2+n]
			var reward: String = Stock.list(option[2]) if n == 0 else option[2]
			if decision < 0:
				rows.append(s.row("letter:%s:%d" % [id,n],option[0],Stock.list(option[1]) + "   ·   " + reward))
			elif decision == n:
				body += "\n\n" + option[3] + "\n" + reward
		if decision < 0:
			body += "\n\nChoose once. The other offer goes away."
		else:
			rows.append(s.row("back", "Return to the guestbook"))
	else:
		for guest: String in letters:
			rows.append(s.row("page:notes:"+guest,NOTES[guest][0],"Awaiting a reply" if letters[guest] == -1 else "Answered"))
	return {"title":head, "body":body, "rows":rows, "portrait":"harold"}

static func reply(s: State, parts: PackedStringArray) -> void:
	if s.mode != "room" or s.place != "tavern" or parts.size() != 3:
		return
	var inn: Dictionary = s.social.inn
	var guest := parts[1]
	if not NOTES.has(guest) or inn.get("answers",{}).get(guest,0) != -1 or parts[2] not in ["0","1"]:
		return
	var result := int(parts[2])
	var option: Array = NOTES[guest][2+result]
	var gift: Dictionary = option[2] if result == 0 else {}
	if not s.trade(option[1],gift):
		s.notify("Check your ingredients and pack space. The offer stays open.")
		return
	inn.answers[guest] = result
	inn.rev += 1
	s.award("social",20)
	s.sound("quest")
