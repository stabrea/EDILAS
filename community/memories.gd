extends RefCounted
## A small decision at one doorstep changes a conversation at another.
## Keep the choices, day and served-meal count rather than serializing text.
const State = preload("res://core/state.gd")
const Voices = preload("res://community/voices.gd")
const KEY := "supper_stories"

# Source, witness, and two ways of telling the story. A path holds the
# player's words, the speaker's answer, and the witness's later account.
const STORIES := {
	"marcus": {
		"title":"Three knocks", "witness":"thomas",
		"opening":"Marcus taps the gate twice. His hand stays raised.\n\n“My brother always knocked a third time, just as I got there. I still wait for it.”",
		"paths":[
			["Knock once from the other side", "For a moment his forehead rests against the timber. “Again, would you?”", "“Marcus taught the children that knock. Now the smallest one insists on walking him home.”"],
			["Wait beside him", "A sparrow lands on the latch. “We used to stand here trying to outlast each other.”", "“I found two stools at the gate. Marcus said the second was for whoever felt like waiting.”"]
		],
		"private":["Carve his brother’s initials inside the gate","Marcus runs a thumb over the letters on his way in."],
		"public":["Start supper with three knocks","The third knock brings every spoon down on the table."]
	},
	"thomas": {
		"title":"The spare line", "witness":"rosalind",
		"opening":"Thomas has left a line blank in the town register.\n\n“First night we took people in, one woman couldn’t remember her name. What would you put here?”",
		"paths":[
			["Ask what she remembers", "“The smell of pears. She could tell one tree from another with her eyes shut.”", "“I found our pear grower. She recognized the orchard from the smell of the paper.”"],
			["Leave her the pen", "“Aye. I’ve had it in my fist for twenty years.” He uncorks the ink.", "“She drew a pear. I’ve been looking for a surname all this time and she’s been signing the fruit crates.”"]
		],
		"private":["Bring Thomas her signature","Thomas files his first petition signed with a pear."],
		"public":["Hang her drawing over the fruit bowls","At the Tankard, every pear has a little ink leaf."]
	},
	"rosalind": {
		"title":"The last word", "witness":"martha",
		"opening":"“There’s a thumbprint over the end of this recipe. Every copy I own ends with the words ‘When the bread sings…’”",
		"paths":[
			["Read it aloud", "She sings the line back in three different keys. Someone behind the shelves applauds.", "“I heard Rosalind singing in the stacks. That’s a kneading song. My hands started going all by themselves.”"],
			["Hold it up to the window", "A pale whorl of flour catches the light. “Someone put this page to work.”", "“I’d know that crooked print anywhere. I caught my thumb in a flour bin the summer I taught Rosalind to bake.”"]
		],
		"private":["Bake a loaf for the library","Rosalind’s new bookmark smells of toast."],
		"public":["Teach the chorus to the bakers","The bread comes out on the last note, every time."]
	},
	"martha": {
		"title":"Tea for two", "witness":"harold",
		"opening":"Martha sets out two cups, then reaches to put one away.\n\n“Your gran used to come in just as the kettle began its fuss. How did she know?”",
		"paths":[
			["Sit in the empty chair", "“You both tuck one foot under you.” She fills the second cup right to the brim.", "“Martha sent me a chair with a worn rung. People tuck a foot there when they mean to stay.”"],
			["Offer to pour", "“Three leaves for me. Your gran used six and called it a vegetable.”", "“Martha’s sent instructions for tea. Six leaves. Apparently I’m allowed to put it on the vegetable slate.”"]
		],
		"private":["Take the first pot to Martha","Martha turns the sign and drinks her tea while it’s hot."],
		"public":["Make room for a tea table","The new tea table draws a crowd long before the ale does."]
	},
	"harold": {
		"title":"A table out of tune", "witness":"silas",
		"opening":"Harold nudges a wedge under a table leg.\n\n“Silas and I built this. Every time I fix the wobble, somebody takes the wedge out.”",
		"paths":[
			["Tap a tune on the table", "“There! That’s the rhythm of his old boat.” Harold misses a beat and laughs.", "“He remembered the boat? I used to stamp on a loose board to tell him I’d brought fish.”"],
			["Look underneath", "A thumb-sized groove runs along the leg. “Fellow’s been doing it for years.”", "“A quiet table feels like eating alone. Even when there’s a man across from you.”"]
		],
		"private":["Hang the wedge on Harold’s key ring","Harold leaves the table just as Silas made it."],
		"public":["Give the table a supper bell","Whenever the table rocks, somebody brings another chair."]
	},
	"silas": {
		"title":"A fish that came back", "witness":"garrett",
		"opening":"“Caught the same trout three times. Know her by the half moon out of her tail. She’s wearing my best hook.”",
		"paths":[
			["Ask how he lost it", "“Cut the line. She had a whole cloud of little ones behind her.”", "“Silas wants a hook that lets go. First time a customer’s asked me to make something weaker.”"],
			["Ask what he calls her", "“Admiral. She’s had more of my tackle than the whole fleet.”", "“Silas has commissioned a medal for a trout. I’m to engrave ‘Admiral’ in letters a fish can read.”"]
		],
		"private":["Give Silas a copper trout","Silas hangs the little fish above his float line."],
		"public":["Mark a seat for the Admiral","The Admiral has a chair by the window and a standing order for flies."]
	},
	"garrett": {
		"title":"A small commission", "witness":"lily",
		"opening":"Garrett opens a palm full of iron petals.\n\n“Lily wanted a flower that would last the winter. I can’t get the damned thing to open.”",
		"paths":[
			["Try a hinge", "“Like a door. I’ve made hundreds.” He reaches for his smallest punch.", "“Garrett made me a flower with a door. A bee slept in it last night.”"],
			["Let it stay a bud", "He lays the hammer down. “Could do with a winter myself.”", "“That little iron bud was warm when I dug it up. He comes out every morning and holds it.”"]
		],
		"private":["Plant it by the forge","Garrett takes his breakfast outside beside one iron flower."],
		"public":["Put it on the winter table","An iron flower holds the place of the first spring bloom."]
	},
	"lily": {
		"title":"After curfew", "witness":"elena",
		"opening":"A white flower opens in Lily’s cupped hands.\n\n“Gran called these little moons. If I close my fingers, the light comes through my nails.”",
		"paths":[
			["Show her your palm", "She fits the stem between your fingers. “Now you’ve got a moon of your own.”", "“Lily taught the children to hold moonflowers under their chins. I haven’t heard the ward laugh like that in months.”"],
			["Count the petals together", "You lose count at the same place. A second row has opened inside the first.", "“A child counted the petals right through a dressing change. Lily left a whole row on the sill.”"]
		],
		"private":["Keep a night light for Lily","Lily leaves her curtains open to the little moons."],
		"public":["Light the supper tables","The smallest diners hold their hands up to the glowing petals."]
	},
	"elena": {
		"title":"A day off", "witness":"eldric",
		"opening":"Elena smooths a clean apron on her knee.\n\n“I’ve got an hour to myself. I’ve forgotten what I used to do with those.”",
		"paths":[
			["Ask her to teach you a game", "“Pick a star. First one to see it blink wins.”", "“Elena beat me seven times. My telescope is apparently against the rules.”"],
			["Let her do nothing", "For a while you listen to the hens. “They’ve got quite a lot to say.”", "“The doctor prescribed me an hour watching hens. I saw one hide an egg inside my hat.”"]
		],
		"private":["Keep Elena’s next hour free","Elena crosses out an hour in ink, for herself."],
		"public":["Invite the healers to breakfast","The healers have a table where nobody asks to see a rash."]
	},
	"eldric": {
		"title":"A star at knee height", "witness":"marcus",
		"opening":"“I spent half the night tracking a star. It turned left at the well.” Eldric shows you a chart with muddy corners.",
		"paths":[
			["Follow the muddy prints", "A dog hair sticks to the ink. “Very well. We’ll begin a new constellation.”", "“Eldric found the watch dog. She’d pinched a lamp wick and got a nose full of glow.”"],
			["Name the star", "“The Stray. Excellent. We shall leave a saucer out.”", "“Found the watch dog drinking from Eldric’s saucer. She comes to ‘Stray’ now.”"]
		],
		"private":["Send Eldric a paw print","Eldric charts one small star with four muddy toes."],
		"public":["Set out a bowl by the inn","The watch dog gets the first bowl of water every evening."]
	},
	"wanderer": {
		"title":"An old score", "witness":"harold",
		"opening":"The Wanderer holds a carrot in each hand.\n\n“My brother could whistle through one of these. Would you believe he used to take requests?”",
		"paths":[
			["Ask for the easiest tune", "Three notes. The fourth comes out as a laugh.", "“Three notes and a laugh. Finally a tune I can do justice to.”"],
			["Offer to be the audience", "You clap so hard a spoon falls off the table. The Wanderer bows.", "“I heard the applause. I’m giving up the lute for root vegetables.”"]
		],
		"private":["Save the song for the Wanderer","Two carrots lie crossed beside a folded hood."],
		"public":["Open the evening with a whistle","Every carrot on the supper table has a little hole in it."]
	}
}

static func _in_haven(s: State) -> bool:
	# A travelling companion may also be spoken to at the bottom of a mine.
	if s.mode=="room":return s.place=="tavern"
	if s.mode!="field" or s.region!=0:return false
	return (absf(s.pos.x)<=14.0 and absf(s.pos.y)<=12.0) or preload("res://combat/sanctuary.gd").district(s,s.pos)

static func _record(s: State, id: String) -> Dictionary:
	var records: Variant = s.flags.get(KEY,{})
	if records is not Dictionary:
		return {}
	var value: Variant = records.get(id,{})
	if value is not Dictionary or value.get("path") is not int or value.path not in [0,1]:
		return {}
	if value.get("day") is not int or value.get("meals") is not int:
		return {}
	if value.get("end","") not in ["","private","public"]:
		return {}
	return value

static func _ready_for_reply(s: State, id: String, record: Dictionary) -> bool:
	if record.is_empty() or not Voices.present(s,id):
		return false
	return s.day > record.day and (s.social.bonds.get(id,0) >= 100 or s.social.inn.total > record.meals)

static func _next(s: State, id: String, record: Dictionary) -> String:
	var witness: String = Voices.PEOPLE[STORIES[id].witness][0]
	var when := "tomorrow" if s.day <= record.day else "today"
	if s.social.bonds.get(id,0) < 100 and s.social.inn.total <= record.meals:
		return "Serve a guest or reach one heart. Then visit %s %s." % [witness,"after dawn" if when=="tomorrow" else "in Haven"]
	return "Speak to %s %s." % [witness,when]

static func add_topics(s: State, speaker: String, rows: Array) -> void:
	if not _in_haven(s):
		return
	for id: String in STORIES:
		if STORIES[id].witness != speaker:
			continue
		var prior := _record(s,id)
		if _ready_for_reply(s,id,prior) and not prior.has("end"):
			rows.append(s.row("page:memory:%s:%s" % [speaker,id],STORIES[id].title,"A word about "+Voices.PEOPLE[id][0],"journal"))
	if not STORIES.has(speaker):
		return
	var record := _record(s,speaker)
	var hint := "Stay a moment"
	if not record.is_empty():
		hint = "Remember" if record.has("end") else _next(s,speaker,record)
	rows.append(s.row("page:memory:%s:%s" % [speaker,speaker],STORIES[speaker].title,hint,"journal"))

static func _context(s: State, id: String) -> String:
	if id == "marcus":
		match s.story.get("marcus_watch",""):
			"people": return "Two volunteers fall silent as he raises his hand.\n"
			"roads": return "He folds a scout’s map and slips it away.\n"
	if id == "martha" and s.story.get("care",0) == 5:
		return "The shop bell rings over a morning lesson.\n" if s.story.get("remedy") == "public" else "She turns the sign to Closed for you.\n"
	if id == "harold" and s.story.get("leaves",{}).has(10):
		return "He hums the verse about your grandmother’s tea.\n"
	if id == "eldric" and s.flags.get("ritual",false):
		return "Warm light rises from the stones.\n"
	return ""

static func panel(s: State, speaker: String, id: String) -> Dictionary:
	if not _in_haven(s) or not STORIES.has(id) or not Voices.present(s,id):
		return {}
	var tale: Dictionary = STORIES[id]
	var record := _record(s,id)
	var rows: Array = []
	var body := ""
	if speaker == id:
		if record.is_empty():
			body = _context(s,id)+tale.opening
			for path: int in 2:
				rows.append(s.row("remember:%s:%s:%d" % [speaker,id,path],tale.paths[path][0]))
		else:
			body = tale.paths[record.path][1]
			body += "\n\n"+(str(tale[record.end][1]) if record.has("end") else _next(s,id,record))
	elif speaker == tale.witness and _ready_for_reply(s,id,record):
		body = tale.paths[record.path][2]
		if record.has("end"):
			body += "\n\n"+str(tale[record.end][1])
		else:
			rows.append(s.row("remember:%s:%s:private" % [speaker,id],tale.private[0],"Up to +30 friendship with "+Voices.PEOPLE[id][0],"heart"))
			rows.append(s.row("remember:%s:%s:public" % [speaker,id],tale.public[0],"+2 tavern renown","town"))
	else:
		return {}
	rows.append(s.row("back","Return" if rows.is_empty() else "Another time"))
	return {"title":tale.title,"portrait":speaker,"body":body,"rows":rows}

static func choose(s: State, speaker: String, id: String, choice: String) -> bool:
	if not _in_haven(s) or not STORIES.has(id) or not Voices.present(s,id) or not Voices.present(s,speaker):
		return false
	var record := _record(s,id)
	if id == speaker:
		if not record.is_empty() or choice not in ["0","1"]:
			return false
		record = {"path":int(choice),"day":s.day,"meals":int(s.social.inn.total)}
	elif speaker == STORIES[id].witness and _ready_for_reply(s,id,record):
		if record.has("end") or choice not in ["private","public"]:
			return false
		record.end = choice
		if choice == "public":
			s.social.inn.rep += 2
	else:
		return false
	if s.flags.get(KEY) is not Dictionary:
		s.flags[KEY] = {}
	s.flags[KEY][id] = record
	return true

static func inn_line(s: State) -> String:
	var stories: Array[String] = []
	for id: String in STORIES:
		if Voices.present(s,id) and _record(s,id).get("end") == "public":
			stories.append(STORIES[id].public[1])
	return "" if stories.is_empty() else stories[posmod(s.day-1,stories.size())]
