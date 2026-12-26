extends RefCounted
## These are arguments with the four surviving Monarchs, played as short
## tactical encounters. No artificial combat deaths and no gate rewards.
const State = preload("res://core/state.gd")
const Errands = preload("res://beyond/errands.gd")
const THRONES := {
	"dungeon8":{
		"name":"The Rot King",
		"opening":"A crown of pears ripens and falls apart on the brow of a man made of insects. “Bring me a thing that has never eaten the dead. I will let it live.”",
		"rule":"Spore clouds linger. Each loss of nerve adds one pressure to the next round.",
		"rounds":["He feeds a sparrow to the roots.","The tree bears a wing instead of fruit.","The wing beats once, disturbing the spores.","You feel pear blossom in your throat.","All the birds in the forest open their beaks."],
		"attack":[3,0,2,1,3], "stand":"Cover your mouth", "ask":"Name the living", "press":"Cut away a rotten branch",
		"treaty":["Give the dead an orchard","Compost for Haven   •   +1 garden yield",{"garden":1.0},
			"The first tree bears tiny pears before winter. Lily makes a row of labels with the names of the missing and ties one to each stem."],
		"crown":["Take the crown apart","Thorn knife   •   +8 points of critical chance",{"crit":0.08},
			"The insects make a road into the reeds. The King leaves behind a knife for cutting fruit. The orchard will have to wait."]
	},
	"dungeon9":{
		"name":"The Ember Tyrant",
		"opening":"In a room of blue ice the Tyrant is forging little shoes. The hammer falls twice for each foot. “Tell me when to stop. Nobody ever tells me.”",
		"rule":"Each strike against the forge feeds it. A demand adds two pressure next round.",
		"rounds":["He sets a shoe on a block of ice.","The whole room fills with white steam.","Something takes a step.","You feel the tread of a thousand feet.","The last piece of ice is in your hand."],
		"attack":[2,4,0,2,2], "stand":"Quench the iron", "ask":"Call the children home", "press":"Strike the anvil",
		"treaty":["Keep the furnace lit in winter","Shared forge   •   Building discount +20 points",{"build":0.2},
			"The heat follows the old pipe all the way home. The smiths work in shirtsleeves and every family in Haven has a nail to hang a wish on."],
		"crown":["Hammer the crown into a blade","Last heat   •   +4 weapon damage",{"damage":4.0},
			"The ice holds for one more breath. Then the little shoes slide into the water. At your hip, an edge that will never cool."]
	},
	"dungeon10":{
		"name":"The Drowned Queen",
		"opening":"Her ribs are the rafters of a public bath. Inside her lungs people are sleeping in hammocks. “One breath,” she says. “Tell me who ought to have it.”",
		"rule":"An appeal gives one nerve back before pressure lands. No other action restores it.",
		"rounds":["She closes the sluices.","The children begin to stir.","The water has reached their chins.","Someone is blowing bubbles.","Three ships tether a rope to the last pier."],
		"attack":[4,2,4,3,1], "stand":"Hold your breath", "ask":"Share an air pocket", "press":"Turn the wheel",
		"treaty":["Open the sluices to every boat","Open port   •   +10 points of sale value",{"sell":0.1},
			"The first cargo comes in damp. A little salt has got into the sugar. Harold tastes it twice and sends a request for more."],
		"crown":["Bring the brass wheel ashore","Breath of the Queen   •   +15 points of dodge time",{"dodge":0.15},
			"She keeps the port in her keeping. The brass at your wrist is warm with all the breaths she has saved up under the sea."]
	},
	"dungeon11":{
		"name":"The Bone Emperor",
		"opening":"“I have never lost a soldier,” the Emperor says. A column marches through a doorway, turns, and marches in again. One of the soldiers is crying.",
		"rule":"He keeps your last answer. You cannot make the same move twice in a row.",
		"rounds":["A soldier passes you a folded letter.","The drummer plays the order to advance.","You recognise a name on the envelope.","The drummer raises his arm a second time.","A very old man looks in through the door."],
		"attack":[0,4,2,3,1], "stand":"Muffle the drum", "ask":"Read a name aloud", "press":"Break ranks",
		"treaty":["Send the column home","Veterans at the table   •   +10 points of quality chance",{"quality":0.1},
			"They bring the recipes they copied out at camp. Long after the last soldier fades there are still new things to put in the pot."],
		"crown":["Take the baton","Borrowed seconds   •   Imprint cooldown reduced by 12 points",{"imprint":0.12},
			"They march out of the room. The Emperor can no longer give the order that brings them back. The drum plays one last time, under your sleeve."]
	}
}
const RESPONSES := {
	"forgive":"The hinge Grimm repaired is holding open the door behind you.",
	"trial":"The guard has sent a casting of the shoe taken as evidence.",
	"banish":"A tiny print in the ash leads back to Grimm’s empty seat.",
	"guard":"Kael has given you a list of names in order of rank.",
	"seekers":"Mirena has pencilled her own name out of the diving roster.",
	"free":"Voss has opened a kitchen for people who cannot afford the water.",
	"deceit":"All three captains have sworn they own the air above the pier.",
	"unity":"Three captains pass the same mask from hand to hand."
}

static func eligible(s: State, id: String) -> bool:
	return id in THRONES and s.ending != "" and s.flags.beyond.finds.has(id)

static func _near(s: State, id: String) -> bool:
	return eligible(s,id) and s.mode == "dungeon" and s.place == id and s.floor_no == Errands.SITES[id].floors and s.near("stairs") and s.flags.beyond.run.is_empty()

static func history(s: State, id: String) -> String:
	return s.flags.beyond.get("courts",{}).get(id,"")

static func outcome(s: State, id: String) -> String:
	return s.flags.beyond.get("pacts",{}).get(id,"")

# Each transcript has at most five moves. Replaying it is cheap, gives a
# truthful advance preview, and keeps stale row clicks harmless.
static func forecast(id: String, moves: String, trusted: bool) -> Dictionary:
	var limit := 6 if trusted else 5
	var nerve := limit
	var focus := 1
	var chips := 0
	var surge := 0
	var previous := ""
	var possible := ""
	for i: int in range(6):
		var won := nerve > 0 and chips >= 4
		var lost := not won and (nerve <= 0 or i >= 5)
		var pressure: int = 0 if i == 5 else int(THRONES[id].attack[i])+surge
		if won or lost or i == moves.length():
			if not won and not lost:
				possible = "sa" + ("p" if focus >= 2 else "")
				if id == "dungeon11" and previous != "":
					possible = possible.replace(previous,"")
			return {"nerve":maxi(nerve,0),"focus":focus,"chips":chips,"pressure":pressure,"options":possible,"won":won,"lost":lost}
		var move := moves[i]
		var block := 0
		match move:
			"s":
				block = 3
				focus = mini(focus+1,3)
			"a":
				chips += 1
				if id == "dungeon10":
					nerve = mini(nerve+1,limit)
			"p":
				chips += 2
				focus -= 2
				block = 1
		nerve -= maxi(0,pressure-block)
		previous = move
		surge = int(id == "dungeon8" and pressure > block) + 2 * int(id == "dungeon9" and move == "p")
	return {}

static func _trusted(s: State, id: String) -> bool:
	# A returned object brings a witness even if the player took payment.
	# Returning it mid-audience can only help.
	return s.flags.beyond.settled.has(id)

static func act(s: State, command: String) -> String:
	var id := command.get_slice(":",1)
	if not _near(s,id) or not outcome(s,id).is_empty():
		return ""
	var log: Dictionary = s.flags.beyond
	var moves := history(s,id)
	if command.get_slice(":",2) != "r"+moves:
		return ""
	var verb := command.get_slice(":",3)
	var state := forecast(id,moves,_trusted(s,id))
	if state.won and verb in ["treaty","crown"]:
		var result: Array = THRONES[id][verb]
		if not log.has("pacts"):
			log.pacts = {}
		log.pacts[id] = verb
		for key: String in result[2]:
			log.benefits[key] = float(log.benefits.get(key,0)) + float(result[2][key])
		s.sound("victory")
		s.award("social",70)
		return "page:court:" + id
	if state.lost and verb == "retry":
		moves = ""
	elif verb.length() == 1 and state.options.contains(verb):
		moves += verb
		s.sound("mark" if verb=="p" else "ui")
	else:
		return ""
	if not log.has("courts"):
		log.courts = {}
	log.courts[id] = moves
	return ""

static func index(s: State) -> Dictionary:
	var rows: Array = []
	if s.ending != "":
		for id: String in THRONES:
			var hint: String = Errands.SITES[id].name + "   ·   Final landing"
			var resolved := outcome(s,id)
			if resolved:
				hint = THRONES[id][resolved][0]
			rows.append(s.row("page:court:"+id,THRONES[id].name,hint,"quest"))
	rows.append(s.row("back","Back"))
	return {"title":"Four surviving courts","body":"The Gate has spoken. Four Monarchs still keep their thrones. Outlast them in an argument at the final stairs of each side passage. Each lost object returned to its owner earns a witness in that court.","rows":rows}

static func panel(s: State, id: String) -> Dictionary:
	if id not in THRONES or s.ending == "":
		return index(s)
	var court: Dictionary = THRONES[id]
	var record: Dictionary = Errands.SITES[id]
	var rows: Array = []
	var resolved := outcome(s,id)
	var moves := history(s,id)
	var state := forecast(id,moves,_trusted(s,id))
	var command := "court:%s:r%s:" % [id,moves]
	var body := ""
	if resolved:
		body = str(court[resolved][3])+"\n\n"+str(court[resolved][1])
	elif not _near(s,id):
		body = "Descend to the final stairs of %s." % record.name
		if not eligible(s,id):
			body += " Recover %s there to open the audience." % record.object
		if _trusted(s,id):
			body += " You have a witness because you returned the object."
		else:
			body += " Returning the object earns a witness, but you may enter the court alone."
		if s.mode == "field":
			rows.append(s.row("pin:"+id,"Pin the entrance",record.name,"map"))
	elif state.won:
		body = "The Monarch lowers the crown. The next words will hold for the rest of this pilgrimage."
		for option: String in ["treaty","crown"]:
			rows.append(s.row(command+option,court[option][0],court[option][1]))
	elif state.lost:
		body = "The court falls silent. You have lost the floor. No injury, no tribute. The Monarch will hear you again."
		rows.append(s.row(command+"retry","Ask for another hearing","Begin again at no cost."))
	else:
		if moves == "":
			body = court.opening + "\n"
			if id in ["dungeon9","dungeon10"]:
				var event := "betrayal" if id=="dungeon9" else "faction"
				body += str(RESPONSES.get(s.flags.get(event,""),"")) + "\n"
			body += "Reach 4 influence in 5 rounds without losing all nerve. Pressure costs nerve unless blocked. Shield to gain focus. A demand costs 2 focus.\n"
		body += str(court.rule) + "\n\n" + str(court.rounds[moves.length()]) + "\n"
		body += "Round %d/5   ·   Pressure %d   ·   Nerve %d   ·   Focus %d   ·   Influence %d/4" % [moves.length()+1,state.pressure,state.nerve,state.focus,state.chips]
		for verb: String in ["s","a","p"]:
			if verb not in state.options:
				continue
			var next := forecast(id,moves+verb,_trusted(s,id))
			var label: String = {"s":"Shield   ·   "+court.stand,"a":"Appeal   ·   "+court.ask,"p":"Demand   ·   "+court.press}[verb]
			var preview := "Nerve %d   ·   Focus %d   ·   Influence %d" % [next.nerve,next.focus,next.chips]
			if next.won:
				preview += "   ·   Win the floor"
			elif next.lost:
				preview += "   ·   Lose the floor"
			else:
				preview += "   ·   Next pressure %d" % next.pressure
			rows.append(s.row(command+verb,label,preview))
	if _near(s,id):
		rows.append(s.row("do:exit","Return to daylight","The record of this hearing will remain."))
	rows.append(s.row("back","Back"))
	return {"title":court.name,"body":body,"rows":rows}
