extends RefCounted

const State = preload("res://core/state.gd")
const TableTalk = preload("res://community/table_talk.gd")
# Name, loved gift, birthday (28-day year), day and night work.
const PEOPLE := {
	"wanderer":["The Wanderer","seed",23,"Drawing a road","Keeping a place"],
	"marcus":["Marcus","skewer",12,"Walking the watch","Sharpening stakes"],
	"martha":["Martha","stew",21,"Keeping shop","Settling accounts"],
	"lily":["Lily","berry",4,"Sowing borders","Collecting seed"],
	"thomas":["Mayor Thomas","carrot",9,"Hearing petitions","Checking the lamps"],
	"garrett":["Garrett","ore",16,"Working the forge","Banking the fire"],
	"eldric":["Eldric","crystal",25,"Reading the ward","Tracing the stars"],
	"harold":["Harold","ale",14,"Tending bar","Writing the ballad"],
	"elena":["Dr. Elena","herb",7,"Seeing patients","Mixing remedies"],
	"rosalind":["Rosalind","tonic",18,"Mending bindings","Copying journals"],
	"silas":["Old Silas","fish",26,"Setting nets","Folding sailcloth"]
}
const ROMANCE := ["lily","marcus","elena","wanderer"]
const AIDES := {
	"marcus":"+10% physical damage",
	"lily":"+10% stamina recovery",
	"garrett":"+20% parry window",
	"eldric":"+20% magic damage",
	"elena":"Treats wounds after a hit"
}
const GREET := {
	"wanderer":["Same table as last time. The scratch you left with your knife is still here.","I take my hood down to eat now. Took me years."],
	"marcus":["Could've sworn you weighed half as much before the wolves showed up.", "No shame in coming back early. Graveyard's full of stubborn people."],
	"martha":["Your gran left a thumbprint on every seed packet. Had to see if the earth was damp enough.", "Everything on this counter grew from something smaller than your fingernail."],
	"lily":["Ever seen a flower sleep? Come back when the lamps are lit.", "Wring the dirt out of your cuffs before you go in. Harold knows what our mud looks like."],
	"thomas":["Haven, says the seal. Willowbrook, says my handwriting. I've spoiled four deeds this week.", "When folk count a town they count the roofs. I count the smoking chimneys."],
	"garrett":["Don't touch that. It stops glowing long before it stops burning.", "A dull edge makes your shoulder do the work. Let me see it."],
	"eldric":["You can cover the Mark with a sleeve. One wonders what it sees from under there.", "A star went missing last night. This morning I've found an extra one."],
	"harold":["The bar is yours if you wash up. I'll keep the books. Both kinds.", "I write down the verses that make them cry. The funny ones survive on their own."],
	"elena":["Show me both hands. You'd be amazed what people try to hide in the other one.", "I can tell a mine cut from a wolf bite. No need to make the story better."],
	"rosalind":["Save the scraps. Two torn pages will often tell you where a third one went.", "I can live with a little blood on the jacket. Just keep it off the text."],
	"silas":["There's fish at the pond. Patient as priests and twice as suspicious.", "Willowbrook used to have a brook, you know. Mind where you dig."]
}
const SEASON := {
	"wanderer":["The new leaves have no memory of winter. Lucky things.", "Summer smells the same in every version of this town.", "I keep the brown leaves. I have quite enough green.", "Sit by the window. We can watch the snow make every road the same colour."],
	"marcus":["Spring mud, good for tracking. Everybody leaves their name in it.", "Early patrol tomorrow. It's too hot for mail by noon.", "Leaves give the wolves away. Keep your ears clear.", "Set your boots by the fire. Both of them, this time."],
	"martha":["I can sell you seeds. If you want a straight furrow, ask Lily.", "Don't let the carrots get woody in this heat.", "I've got more jars than shelves. Fine problem to have.", "That last basket of herbs came all the way through the snow."],
	"lily":["Push the seed in with one finger. It's the right depth every time.", "My sunflowers are taller than the watch. They're very pleased with themselves.", "Rub a seed head between your palms. Hear the little rattle?", "See those bumps under the snow? The whole hillside is holding its breath."],
	"thomas":["Three complaints about bee stings. Same bee, I suspect.", "There's a new well rope going up before the next storm.", "Time for the roof inspections. This is when everyone stops speaking to me.", "The lamps take twice as much oil this time of year."],
	"garrett":["Plenty of broken hoes on the bench. Spring must be here.", "In this weather I could temper a blade on the windowsill.", "Brought the last of the wood in. We can breathe now.", "Best spot in Haven until the thaw. Just mind the sparks."],
	"eldric":["Some of the shoots grow toward the altar. Put a stone beside one and watch.", "Heat bends light. The trick is knowing when something else is bending it back.", "I found a leaf pressed into the ward. Still green.", "It should be dark by now. Why is there light beneath the ice?"],
	"harold":["First cider of the year is mostly hope.", "The bar's cool in the afternoon. Mind the wasps.", "The kitchen's warm. Come try the first of the roots.", "Come for the fire. Stay for the argument about whose boots those are."],
	"elena":["A poultice takes two herbs. Save a few before the flower festival.", "Take water before you leave. Thirst is a late warning.", "Last of the medicine's hanging up to dry.", "I can wrap those fingers if the cold gets in."],
	"rosalind":["Every year the damp goes straight to the travel section.", "Open windows, loose pages. Find me a paperweight, will you?", "I can date a page by the kind of leaf staining it.", "Winter is copying season. Sit down, I'll lend you a nib."],
	"silas":["First wet day and the fish can't wait to meet you.", "Go before the sun hits the pond. Fish like a bit of shade.", "Best time to fish. Everything's fattening up.", "That bit of water near the bank never freezes. Wish I knew why."]
}
const TRUST := {
	"wanderer":"My brother would have liked this inn. He was a terrible singer. So is Harold.",
	"marcus":"I keep counting heads. I still get to the old number before I catch myself.",
	"martha":"I set a second cup out for your gran. Every bloody morning.",
	"lily":"I press the first flower inside my cuff. When I'm scared I can feel the stem.",
	"thomas":"If anyone asks, I was checking the gate. Truth is, I was waiting for you.",
	"garrett":"I tell people the hammer's loud enough to drown out the dreams. It isn't.",
	"eldric":"I wrote a farewell to your grandmother. Three lines. It's still in my pocket.",
	"harold":"When the room goes quiet I turn a page. Folk stay if they think there's more to come.",
	"elena":"Some nights I wish someone would knock just to ask how I am.",
	"rosalind":"When I find a pressed flower in a book, I put it right back where it was.",
	"silas":"I'd have gone with her, I think, if she'd had the heart to ask me."
}
# Title, item, count, request, private memory once the request is filled.
const ERRANDS := {
	"wanderer":["What we leave behind","carrot",2,"I used to carry a root in my coat for good luck. Will you find me one to carry and one to plant?","My brother and I always split the first carrot of the year. I was older. I made him take the bigger half."],
	"marcus":["An empty hook","hide",2,"A child has outgrown her boots. Don't tell her who asked.","Mine were my brother's. Wrapped them in scraps for six winters so they'd fit."],
	"martha":["Second breakfast","stew",1,"One bowl for the woman who keeps watch. She always says she's eaten.","Your gran kept the same watch. I used to climb the ladder with a bowl in my teeth."],
	"lily":["Grandmother's garden","seed",3,"The worst of the frost took the flower bed. Will you help me start again?","My grandmother kept a sketch of your Mark on the mantel. When I was little I thought the flowers might bring her back."],
	"thomas":["The name board","wood",4,"The names on the gate are running together. I need another plank.","You can tell when I started doing the carving. The letters get bigger. I wanted to fill the space."],
	"garrett":["A gentler bell","iron",2,"The alarm wakes the sick even on practice days. Help me cast a second bell.","My girl was asleep when they rang it. I thought we had time."],
	"eldric":["One clear night","crystal",2,"The sky doubles in my old lens. Will you bring me something clear?","That second moon is still there. Your gran saw it too."],
	"harold":["A borrowed table","fish_pie",1,"Old Silas hasn't come in since winter. Bake his favourite and I'll get him here.","He and I built that table over there. He carved his name underneath, in case we both forgot."],
	"elena":["The night shift","tonic",1,"The last two bottles went to the miners. I need one for the morning rounds.","There was a time I'd have drunk it myself and taken both shifts. Tonight I'm going to bed."],
	"rosalind":["A record in red","berry",5,"Ink spoils near the old stones. A stain, though, might last.","There. Your name. Now even if the rest of this book fades, we'll know you were here."],
	"silas":["Net for two","ore",2,"Couple of weights for the line? I'll tell you why if you do.","I'm teaching a boy with one arm. With these, he'll cast farther than I ever did."]
}
const PROMISES := {
	"wanderer":["For once I know what I want to happen tomorrow. Could I meet you here, without the hood?", "When I look over my shoulder on the road, there you are. I still have to check sometimes."],
	"marcus":["Sit a while. Let somebody else count the heads coming through that gate.", "I used to think I had to walk beside you to get you home. Now I keep a light in the window."],
	"elena":["I booked the afternoon off. Nobody's ill. There's a bench by the pond. Will you come?", "There's a drawer for your things at the clinic. No chance of it staying tidy, is there?"],
	"lily":["When you came back, I threw away the pressing book. I wanted to give you something alive.", "Here's the first flower from the bed we planted. Promise you'll tell me where you take it."]
}
const AFTERMATH := {
	"paradise":{
		"wanderer":"I tried to get past the garden wall for years. You found a way through in your sleep.",
		"marcus":"The Rememberer says you dream us. Finish your rounds before you wake.",
		"martha":"This is a very thin hand to be measuring for gloves. Still yours, though.",
		"lily":"Even a shadow gives the seedlings somewhere cool to grow.",
		"thomas":"The council took your name off the roll. I've put it back in pencil.",
		"garrett":"You still leave prints in soot. Good enough for me.",
		"eldric":"Somewhere in that garden, the sleeper is dreaming of us. Can you hear the birds?",
		"harold":"I sang at your wake. You'll have to tell me if I got the last verse right.",
		"elena":"I can't feel a pulse. But you just squeezed my hand.",
		"rosalind":"Two places at once. I'll need another column in the register.",
		"silas":"Seen fish take a fly made of light. Nothing surprises me now."
	},
	"sacrifice":{
		"wanderer":"Neither of us owes the road another step. We can take one if we like.",
		"marcus":"I hung up my spear. First time I've seen both hands empty in years.",
		"martha":"The soil under the stove's gone green. I might get a second harvest.",
		"lily":"The flowers close at night now. I think they finally feel safe.",
		"thomas":"We gave the watch a day off. Half of them turned up anyway.",
		"garrett":"Ploughshares, then. Better get good at ploughshares.",
		"eldric":"I've crossed out the last line of the prophecy. What would you like to do tomorrow?",
		"harold":"Took the word Chosen off the cover. Help me pick a better title.",
		"elena":"You get to have ordinary pains now. Knees. A tooth. Isn't that lovely?",
		"rosalind":"A blank page. We haven't had one of those in a long time.",
		"silas":"A trout came upstream today. Had all its eyes in the right places."
	},
	"ascension":{
		"wanderer":"I would like to see my brother. If I ever ask that of you, bring me here and tell me what I told you.",
		"marcus":"You could straighten that whole road. Keep one bend. Good place to sit.",
		"martha":"Make the drought shorter, if you can. Leave the growing to us.",
		"lily":"Please don't make all my roses perfect. I name them by the crooked bits.",
		"thomas":"You're still entitled to one vote.",
		"garrett":"If you want a bell, ask. Don't just think one up. I like making them.",
		"eldric":"I used to argue with the heavens. Nice to get an answer for once.",
		"harold":"Never thought I'd be asking a god to clear the tables.",
		"elena":"When the whole world aches at once, who takes care of you?",
		"rosalind":"I need to know if yesterday has changed. This matters to a librarian.",
		"silas":"You leave the tide alone. Took me forty years to learn it."
	}
}

static func present(s: State, id: String) -> bool:
	return id != "wanderer" or (s.cycle > 0 and s.chapter >= 3)

static func birthday(s: State, id: String) -> bool:
	return posmod(s.day-1,28)+1 == PEOPLE[id][2]

static func resting(s: State, id: String) -> bool:
	return int(s.social.get("injury",{}).get(id,0))>s.day or (id=="marcus" and s.flags.get("injured",false))

static func activity(s: State, id: String) -> String:
	if resting(s,id):return "Resting in Haven"
	return PEOPLE[id][3 if s.minute >= 360 and s.minute < 1080 else 4]

static func reaction_id(s: State) -> String:
	if s.ending != "":
		return "ending/" + s.ending
	if s.flags.get("awakened",false):
		return "awakening"
	if s.flags.has("betrayal"):
		return "grimm/" + str(s.flags.betrayal)
	if s.flags.get("injured",false):
		return "injury"
	if s.chapter == 2:
		return "harvest"
	if s.flags.get("ritual",false):
		return "ward"
	return ""

static func story_line(s: State, id: String) -> String:
	if s.ending in AFTERMATH:
		return AFTERMATH[s.ending][id]
	if s.flags.get("awakened",false):
		if id == "eldric":
			return "The gold goes past your elbow. Look at me. Tell me your name."
		if id == "harold":
			return "I need more ink. Every time I look away, that Mark adds another line."
	if s.flags.get("injured", false) and id == "marcus":
		return "I'll watch the road from here. Someone has to show the next fool where the gate is."
	if s.flags.has("betrayal") and id in ["martha","lily","garrett","harold"]:
		match s.flags.betrayal:
			"banish":
				return "I left a bowl outside the gate for Grimm. It was empty by dawn."
			"trial":
				return "At least the families got to speak." if id == "garrett" else "They've asked me to write down names. I'm afraid of what happens if I do."
			"forgive":
				return "I'd give Grimm a meal. A key to the gate is another matter."
	if s.chapter == 2 and id in ["lily","garrett"]:
		return "The flowers opened all at once. I knew you'd won." if id == "lily" else "Next time bring a tooth back. I might be able to work it."
	if s.flags.get("ritual", false) and s.chapter == 1 and id in ["thomas","martha"]:
		return "The old walls are shining again. I can read my own carving in the dark."
	return ""

static func priority(s: State, id: String) -> String:
	var v: Dictionary = s.social
	var story := story_line(s,id)
	if story != "" and v.get("heard",{}).get(id,"") != reaction_id(s):
		return story
	if story != "" and v.get("story_day",{}).get(id,0) == s.day:
		return story
	if birthday(s,id):
		return "You remembered the day? I was hoping somebody would."
	if v.partner == id and s.day % 2 == 0:
		return PROMISES[id][1 if v.married else 0]
	return ""

static func line(s: State, id: String) -> String:
	var v: Dictionary = s.social
	var special := priority(s,id)
	if not special.is_empty():
		return special
	var supper := TableTalk.line(s,id)
	if not supper.is_empty():
		return supper
	if int(v.bonds[id]) >= 400 and s.day % 3 != 0:
		return TRUST[id]
	if s.day % 3 == 0 or s.weather in ["snow","storm"]:
		return SEASON[id][floori(float(s.day-1)/7.0)%4]
	return GREET[id][(s.day-1) % 2]
