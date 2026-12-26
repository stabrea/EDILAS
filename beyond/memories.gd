extends RefCounted
## Counterpoints to story/scenes.gd's seven travel accounts per cycle.
const State = preload("res://core/state.gd")
const OPENINGS := {
	"paradise":"A sleeper in the white garden turns over. Their dream has slipped the fence. At dawn it comes to rest under your tongue, a little round seed.",
	"sacrifice":"You come to a road where the dark is retreating. There are dozens of fresh footprints in the mud. For the first time they point in both directions.",
	"ascension":"A petition has been pushed under your door. Someone would like you to return the sky. The signatures run off the bottom of the page."
}
const CYCLES := [
	{
		"title":"The Wanderer’s memories", "who":"Wanderer VII",
		"opening":"A green sleeve is pinned to your door with a thorn. Inside it, a set of instructions for keeping a cutting alive. Some of the steps are missing.",
		"middle":"“I cut a slip from the garden and wrapped the roots in my coat. It died on the walk back. I tried again. A woman in a blue dress stopped me on the road the seventh time. She said, ‘What are you using for soil?’”",
		"choice":"The Wanderer puts a dead branch on the table. Your grandmother’s blue bowls stand on either side of it. One holds a handful of earth from Haven. The other is full of rain.\n\n“I wanted to take the garden home because there was a world in which my brother lived. If I could only start it growing here.”",
		"a":["Put it in the earth", "Roots of home   •   +1 garden yield", "The wood crumbles. A little white root finds its way to the bottom of the bowl. “Well,” says Seven. “I suppose I’ll have to stay and find out what it is.”",{"garden":1.0}],
		"b":["Put it in the rain", "Crossing rain   •   +20% exposure resistance", "The branch comes apart in the water. Seven washes the dirt from their nails and rolls both sleeves up. At the next planting, you find them on their knees in Lily’s field.",{"resistance":0.2}]
	},
	{
		"title":"The Architects’ echo","who":"The Corruption",
		"opening":"When you close a door, another latch clicks behind it. Something waits until the lamps go out to speak. “How do you get a hand like that? One that can let go?”",
		"middle":"“He made me to ask if a thing could grow under pressure. I was to ask once. When the first root broke stone, I looked up to say yes. All I saw was the underside of a garden.”",
		"choice":"“I went looking for him. Every test I made was a knocking at his door. Years of it. Were you there? Did you hear?”\n\nThere is no anger in the question. Below the garden a hand as small as a child’s holds a thorn.",
		"a":["Offer your hand", "Thorn keeper   •   +3 armour", "It pricks your finger. A red bead swells, splendid and ordinary. You wait together for the wound to close. “I see,” it says at last. “I can stop asking now.”",{"armor":3.0}],
		"b":["Open the door yourself", "Clear passage   •   +15% movement", "You leave the door off its hinges. Somebody on the next road calls out a warning. The dark thing beside you lifts its head. One by one, other voices answer.",{"speed":0.15}]
	},
	{
		"title":"The true world","who":"The chalk maker",
		"opening":"The plans for a workshop are chalked under the square. Each time you try to count its doors you find your own front step under your feet.",
		"middle":"Beyond the seventh door, a girl kneels over a tray of sand. Three children sit with her. They are making their first world. Around them are the bent heads of the people who taught the girl. You cannot see where the circle ends.",
		"choice":"A thousand worlds begin as bright chips under the carpenter’s plane. The girl holds one up and you recognise Haven by the bend in the road.\n\n“We teach the next ones what we were taught. Each world gets a test. Each test gets one Chosen. You’ve had a little practice. What should I teach them instead?”",
		"a":["Pass the chalk round", "Many hands   •   +20% power with a companion outside the arena", "A child draws a way to the next world. Somebody there draws the first inch from their side. Soon it will take an entire street to lead a single traveller home.",{"power":0.2}],
		"b":["Leave the next page blank", "First mark   •   +15 points of quality chance", "She sets the chalk on the sill. Somewhere a child whose hand should have begun burning this morning has slept through breakfast. By lunch there are a thousand of them.",{"quality":0.15}]
	}
]
const DREAMS := {
	"wanderer":{
		"title":"Room seven",
		"opening":"The Wanderer is turning a key in an inn door. Every time it opens there is another corridor. Every corridor ends at a room with a brass seven on the door. “I was going to show you where I lived.”",
		"prompt":"Light spills through the keyhole. A boy on the other side is counting the seconds until his sibling gets home. Seven puts their forehead to the door. “I know how long he’s been counting.”",
		"a":["Tap back in time","Two clocks   •   +2 stamina per second","The boy gets it wrong on purpose. Seven laughs, misses a beat, starts again. The corridor fills with all the noises of two children at play.",{"stamina":2.0}],
		"b":["Hang your coat beside theirs","Stay the night   •   +10 points of dodge time","Seven lets go of the key. You spend the night telling stories through a thin partition. In the morning there are three coats on the hook.",{"dodge":0.1}]
	},
	"marcus":{
		"title":"The empty watch",
		"opening":"A lamp swings at every post in the wall. Marcus is running from light to light with a tinderbox. Each time he saves a flame another gutters out. “If one goes, they won’t know the way back.”",
		"prompt":"On the road below a woman is trying to get his attention. She has all the missing people with her. None of them can see the stairs.",
		"a":["Carry a lamp down to them","Light step   •   +10% movement", "A hundred people take your hand in a single file. At the top Marcus is asleep against the post with a fistful of burnt matches. You let him sleep.",{"speed":0.10}],
		"b":["Wake the other guards","Second watch   •   +10 points of guard", "The guards wake one another. A chain of light moves down the hill. Marcus follows, empty hands in his pockets, whistling badly.",{"guard":0.10}]
	},
	"elena":{
		"title":"Closed on Sundays",
		"opening":"The door of the clinic swings open every time a heart beats. Elena has counted every heart in town except one. There is no room in the book for another name.",
		"prompt":"A child brings a date stamp to the desk. Elena rests her head on her arms. “Please tell me it’s Sunday.”",
		"a":["Put her name inside the cover","Vital signs   •   +2 armour", "The stamp comes down with a small, regular thud. There it is. Her pulse. She turns the sign on the door and takes your arm.",{"armor":2.0}],
		"b":["Carry the desk out to the pond","Clear water   •   +10% resistance", "Elena sits on the desk to take off her shoes. The child wades in first. For a whole hour the only thing anybody catches is a fish.",{"resistance":0.10}]
	},
	"lily":{
		"title":"The farthest field",
		"opening":"Lily is pushing a wheelbarrow full of flowers into the wind. Petals fly back into her face. The field behind her is immaculate. There isn’t a single living thing left in it.",
		"prompt":"“If I plant them,” she says, “I’ll have to watch them die all over again.” The wind drops. A tiny seed catches on your cuff.",
		"a":["Make her a pocket for seeds","Seed saving   •   +1 garden yield", "Lily turns out all her pockets. Into every one of them she puts a seed. You work until the wheelbarrow is empty. By then the field is out of sight under the green.",{"garden":1.0}],
		"b":["Let the wind carry them","Wild harvest   •   +1 gather yield", "One white flower takes hold in a crack in the road. In the morning Lily says a little crossly that you’ll have to walk around it now. Her hands are still dirty.",{"yield":1.0}]
	}
}

static func slept(s: State) -> void:
	var log: Dictionary = s.flags.beyond
	var partner: String = s.social.get("partner","")
	if partner == "wanderer" and (s.cycle == 0 or s.chapter < 3):
		return
	if not log.dream.is_empty() or partner not in DREAMS:
		return
	if int(s.social.get("bonds",{}).get(partner,0)) >= 1000 and s.mode == "room" and s.place == "home":
		log.dream = partner
		s.notify("A shared dream waits in the Chronicle.")

static func panel(s: State, page: String) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	var dream := page.begins_with("dream")
	var settled: String = log.dream_choice if dream else log.answer
	var tale: Dictionary = DREAMS.get(log.dream,{}) if dream else CYCLES[clampi(s.cycle-1,0,2)]
	if tale.is_empty() or (not dream and s.cycle == 0):
		return {"title":"A folded page","body":"No writing yet.","rows":[s.row("back","Back")]}
	var rows: Array = []
	var body: String = tale.opening
	if not dream:
		body = str(OPENINGS.get(s.flags.get("prior_ending",""),"")) + "\n\n" + body
		if s.unlocked >= 3:
			body += "\n\n" + tale.middle
		else:
			body += "\n\nThe next page comes into focus at the Drowned Depths."
		if s.ending.is_empty():
			body += "\n\nThe last page waits for your decision at the Gate."
	if settled != "":
		body += "\n\n" + str(tale[settled][2]) + "\n\n" + str(tale[settled][1])
	elif dream or not s.ending.is_empty():
		if page.ends_with("_answer"):
			body = tale.prompt if dream else tale.choice
			body += "\n\nOne choice for this pilgrimage."
			for option: String in ["a","b"]:
				rows.append(s.row("answer:%s:%s" % ["dream" if dream else "cycle",option],tale[option][0],tale[option][1]))
		else:
			rows.append(s.row("page:" + page + "_answer","Follow the dream" if dream else "Hear the last question"))
	rows.append(s.row("back","Back"))
	return {"title":tale.title, "body":body.strip_edges(), "rows":rows, "portrait":log.dream if dream else ""}

static func answer(s: State, action: String) -> String:
	var kind := action.get_slice(":",1)
	var choice := action.get_slice(":",2)
	var log: Dictionary = s.flags.beyond
	if choice not in ["a","b"]:
		return ""
	if kind == "dream" and log.dream in DREAMS and log.dream_choice.is_empty():
		log.dream_choice = choice
	elif kind == "cycle" and s.cycle > 0 and not s.ending.is_empty() and log.answer.is_empty():
		log.answer = choice
	else:
		return ""
	s.sound("quest")
	return "page:" + kind

static func bonus(s: State, key: String) -> float:
	var log: Dictionary = s.flags.beyond
	var amount := 0.0
	if not log.dream_choice.is_empty():
		amount += float(DREAMS[log.dream][log.dream_choice][3].get(key,0.0))
	if not log.answer.is_empty() and (s.cycle < 3 or key != "power" or (s.mode != "arena" and s.companion != "")):
		amount += float(CYCLES[clampi(s.cycle-1,0,2)][log.answer][3].get(key,0.0))
	return amount
