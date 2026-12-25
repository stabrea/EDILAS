extends RefCounted
## Private adult conversations. The household's shared meal, adoption and
## birthday actions keep their own clocks and never gate these invitations.
const State = preload("res://core/state.gd")
const Voices = preload("res://community/voices.gd")
const Social = preload("res://community/social.gd")
const Light = preload("res://community/hearth_lights.gd")
const KEY := "hearth_pair_v1"
const YEAR := 28
const DUSK := 1080
const DEFAULTS := {"partner":"","first":0,"choice":"","kept":"","year":0,"ritual":"","visit":0}

# The second decision belongs to the next day, even if the pilgrim was away.
# Two ways to accept the invitation carry exactly the same opportunities.
const STORIES := {
	"lily":{
		"title":"A flower after dark","plate":"grove","icon":"seed","item":"seed",
		"ask":"“My grandmother said this one only opens when nobody’s looking. Want to close our eyes and kiss?”",
		"quiet":"Turn away and listen together",
		"kiss":"When you open your eyes, a yellow petal clings to Lily’s cheek. Neither of you saw the flower open.",
		"listen":"A dry little click. You both heard it. Lily slips her hand out of her cuff and writes down the hour.",
		"letter":"A packet bears two muddy fingerprints. “Where should we plant its first seeds?”",
		"keep":"Plant them at home","give":"Send them to Elena’s clinic","neighbor":"elena",
		"own":"A little green hook is pushing up through the soil on your sill.",
		"shared":"A yellow petal falls out of a thank-you note from the infirmary.",
		"year":"“Close your eyes. Can you still hear what a flower sounds like?”",
		"again":"Wait for the next bloom","skill":"farming","reminder":"You count the clicks. This time there are seven."
	},
	"marcus":{
		"title":"Off watch","plate":"gate","icon":"wood","item":"wood",
		"ask":"“Listen. That’s somebody else’s key in the gate. For once I’m off duty. May I kiss you?”",
		"quiet":"Carve the spare key together",
		"kiss":"You kiss as the last watch bell fades. Marcus laughs. “I lost count.” A shaving of cedar catches in his beard.",
		"listen":"You turn a scrap of cedar in the lamplight. Marcus carves a key that fits no lock in Haven.",
		"letter":"A wooden key hangs from a red thread. “For whoever needs a night off first.”",
		"keep":"Keep the cedar for your door","give":"Put Garrett on the night-off list","neighbor":"garrett",
		"own":"When the cedar key is on the hook, the watch knows to knock next door.",
		"shared":"The forge closes at sundown for once. Garrett sends a little iron key in return.",
		"year":"“One bell or twelve? I thought we might lose count again.”",
		"again":"Carve another cedar key","skill":"crafting","reminder":"A row of impossible keys hangs in the warm light."
	},
	"elena":{
		"title":"Two cups","plate":"harbor","icon":"herb","item":"herb",
		"ask":"“I left my bag at the clinic. I’d like an evening with you. A kiss before the tea goes cold?”",
		"quiet":"Put the kettle on together",
		"kiss":"You kiss. The kettle boils over, then falls silent. For once neither of you gets up to see who needs help.",
		"listen":"You ask how her day went. Halfway through her answer Elena remembers to take her own seat.",
		"letter":"A sprig of mint rests on your saucer. “There’s time to make one more cup. Who gets it?”",
		"keep":"Save the mint for your next pot","give":"Send it to Silas on the early boat","neighbor":"silas",
		"own":"Elena keeps a second cup by the kettle. A leaf curls inside it like a question mark.",
		"shared":"A shell the colour of milk arrives from Silas. Elena uses it to measure the tea.",
		"year":"“Tell me about the most ordinary thing you did today. I want the long version.”",
		"again":"Brew the first pot again","skill":"cooking","reminder":"One pot becomes two before either of you notices."
	},
	"wanderer":{
		"title":"A road with no name","plate":"letter","icon":"carrot","item":"carrot",
		"ask":"“I keep drawing the same house on every map. May I kiss you here, where the roads finally agree?”",
		"quiet":"Draw a map together instead",
		"kiss":"The kiss ends. A drop of ink runs across the map, joining two roads that never met before.",
		"listen":"You draw the house. The Wanderer adds a crooked path between the garden and the kitchen door.",
		"letter":"A carrot holds the map flat. “My brother always got the bigger half. He would have liked this garden.”",
		"keep":"Save the carrot for supper","give":"Share it with Harold at the inn","neighbor":"harold",
		"own":"The Wanderer draws a tiny carrot beside the house on every new map.",
		"shared":"Harold names a soup after a road that only the two of you can find.",
		"year":"“We’ve been here a whole year longer than I dared to draw.”",
		"again":"Add another bend to the road","skill":"exploration","reminder":"This year you draw the house first."
	}
}

# A quiet invitation per season. No catch-up debt for being away.
const SEASONS := {
	"lily":[
		["The crooked row","Plant peas by moonlight","By morning the row will be crooked. Lily draws the curve of it in your palm."],
		["A jar of light","Watch the fireflies","Lily sets down an empty jar. “I thought we could leave the light out here.”"],
		["A pocketful of rain","Gather seed heads","You count seeds into an apron. Raindrops keep pretending to be seeds."],
		["A little thaw","Warm the soil","A brown bulb sits between your mittens. “It knows. Even now it knows.”"]
	],
	"marcus":[
		["A name in the mud","Follow the tracks","Two sets of prints lead to the porch. Marcus sets his heels in yours."],
		["No boots tonight","Wade at the ford","You hang your boots from the same branch. The current carries a shoelace away."],
		["The false alarm","Walk the orchard","The rattling at the latch is a leaf. Marcus salutes it and lets it in."],
		["An extra pair","Mend the cuffs","He knows every stitch by touch. You choose a ridiculous colour for the last patch."]
	],
	"elena":[
		["All clear","Take the bench by the pond","The frogs begin their rounds. Elena solemnly pronounces every one of them well."],
		["The afternoon off","Stretch out on the warm stones","She draws a constellation on your wrist in mint oil. It smells like the clinic on a good day."],
		["An apple a day","Peel an apple together","One unbroken curl of peel. Elena hangs it above the window to dry."],
		["The last appointment","Warm the blankets","She holds a brick by the fire, wraps it in a towel and slips it beneath your cold feet."]
	],
	"wanderer":[
		["A green road","Walk the new grass","The Wanderer knows the spot where the old road used to be. Tonight you walk beside it."],
		["A second verse","Sing on the porch","You invent a verse about a traveller who gets lost halfway between bed and breakfast."],
		["Pressed gold","Choose a leaf to keep","Two leaves, almost identical. The Wanderer pockets the one with the crooked stem."],
		["A blank page","Draw in the snow","Snow covers the last road. Together you draw a door with two handles."]
	]
}

static func _season(day:int) -> int:
	return floori(float(day-1)/7.0)

static func _invited(s:State,r:Dictionary) -> bool:
	return r.kept!="" and _season(s.day)>_season(maxi(r.first,r.visit)) and s.minute>=DUSK

static func _eligible(s: State, spouse: String) -> bool:
	# The pilgrim starts at 23. Only the four adult spouses can enter here.
	return s.mode=="room" and s.place=="home" and s.hp>0 and s.day>=1 and spouse in STORIES and s.social.get("married")==true and s.social.get("partner")==spouse and Voices.present(s,spouse)

static func _read(s: State, spouse: String) -> Dictionary:
	var record: Variant=s.flags.get(KEY)
	if record is not Dictionary or record.size()!=DEFAULTS.size() or record.get("partner")!=spouse:
		return DEFAULTS.duplicate()
	for k: String in DEFAULTS:
		if typeof(record.get(k))!=typeof(DEFAULTS[k]):
			return DEFAULTS.duplicate()
	if record.visit<0 or record.visit>s.day or record.first<0 or record.first>s.day or record.year<0 or record.year>floori(float(s.day-1)/YEAR):
		return DEFAULTS.duplicate()
	if record.choice not in ["","kiss","listen"] or record.kept not in ["","own","shared"] or record.ritual not in ["","together","supper"]:
		return DEFAULTS.duplicate()
	if record.visit>0 and (record.visit<=record.first or record.kept==""):
		return DEFAULTS.duplicate()
	if (record.first==0)!=(record.choice=="") or (record.kept!="" and record.first==0) or (record.year==0)!=(record.ritual==""):
		return DEFAULTS.duplicate()
	return record

static func _anchor(s: State, record: Dictionary) -> int:
	var vows: Variant=s.flags.get("vow_day_v1")
	return vows if vows is int and vows>0 and vows<=s.day else record.first

static func _years(s: State, record: Dictionary) -> int:
	var start:=_anchor(s,record)
	return floori(float(s.day-start)/YEAR) if start>0 else 0

static func entry(s:State,spouse:String) -> Dictionary:
	var r:=_read(s,spouse)
	var title: String=STORIES[spouse].title
	var hint: String=Voices.PEOPLE[spouse][0]
	if _years(s,r)>r.year:
		title="Our anniversary"
	elif r.first and s.day>r.first and r.kept=="":
		title="A note from "+hint
		hint="Read together"
	elif _invited(s,r):
		title=SEASONS[spouse][_season(s.day)%4][0]
	elif r.visit!=s.day and Light.stage(s,r) in ["invite","answer","window","road"]:
		title=Light.LINES[spouse].title
		hint+="   ·   "+("A reply waits" if Light.stage(s,r)=="answer" else "By lamplight")
	elif r.first:
		title="Our keepsake"
		hint+="   ·   Next anniversary in %d days"%(YEAR-(s.day-_anchor(s,r))%YEAR)
	elif s.minute<DUSK:
		hint+="   ·   From 18:00"
	return s.row("page:evening",title,hint,"heart")

static func calendar(s: State, spouse: String) -> void:
	if spouse not in STORIES:return
	var r:=_read(s,spouse)
	if _years(s,r)>r.year and (s.day-_anchor(s,r))%YEAR==0:
		s.notify("Your anniversary with %s   ·   Visit the farmhouse."%Voices.PEOPLE[spouse][0])
	elif Light.read(s,r).get("night",-1)==s.day-1:
		s.notify("%s has a story about last night’s lamp."%Voices.PEOPLE[spouse][0])
	elif r.first==s.day-1 and r.first>0:
		s.notify("%s left you a note at the hearth."%Voices.PEOPLE[spouse][0])

static func _id(s: State, spouse: String, action: String) -> String:
	return "pair:%s:%d:%s"%[spouse,s.day,action]

static func panel(s: State, spouse: String) -> Dictionary:
	var rows: Array=[]
	if not _eligible(s,spouse):
		return {"title":"By the hearth","body":"Come back to the farmhouse together.","rows":[s.row("back","Return")]}
	var r:=_read(s,spouse)
	var story: Dictionary=STORIES[spouse]
	var title: String=story.title
	var years:=_years(s,r)
	var stage:=Light.stage(s,r)
	var light:Dictionary=Light.LINES[spouse]
	var body: String
	var back:="Return"
	var plate: String=story.plate
	if years>r.year:
		title="Anniversary   ·   %d"%years
		body=story.year
		if stage=="remember":body+="\n"+Light.memory(s,r)
		rows.append(s.row(_id(s,spouse,"together"),story.again,"+15 %s XP"%story.skill,"heart"))
		rows.append(s.row(_id(s,spouse,"supper"),"Invite the neighbours to supper","+2 tavern renown","feast"))
		back="Another day"
	elif r.first==0:
		if s.minute<DUSK:
			body="“Meet me by the fire after six? There’s something I want to share.”"
		else:
			body=story.ask
			if not _anchor(s,r):
				body+="\nChoose this evening as your annual celebration."
			rows.append(s.row(_id(s,spouse,"kiss"),"Yes, share a kiss","","heart"))
			rows.append(s.row(_id(s,spouse,"listen"),story.quiet,"",story.icon))
			back="Another night"
	elif r.first==s.day:
		body=story[r.choice]
	elif r.kept=="":
		body=story.letter
		plate="letter"
		rows.append(s.row(_id(s,spouse,"own"),story.keep,"Take 1 "+story.item,story.icon))
		rows.append(s.row(_id(s,spouse,"shared"),story.give,"+15 friendship with "+Voices.PEOPLE[story.neighbor][0],"town"))
		back="Decide later"
	elif _invited(s,r):
		var season: Array=SEASONS[spouse][_season(s.day)%4]
		title=season[0]
		body="“Could we take a little time together tonight?”"
		rows.append(s.row(_id(s,spouse,"visit"),season[1],"A quiet evening   ·   +20 stamina",story.icon))
		back="Another night"
	elif stage=="invite" and r.visit!=s.day:
		title=light.title
		body=light[r.kept]
		rows.append(s.row(_id(s,spouse,"window"),"Light the window for us","+15 %s XP on your return"%story.skill,"lantern"))
		rows.append(s.row(_id(s,spouse,"road"),"Shine it down the road","+15 friendship with "+Voices.PEOPLE[story.neighbor][0]+" on return","town"))
		back="Another night"
	elif stage in ["window","road"]:
		title=light.title
		body=light[stage]+"\nCome back tomorrow."
	elif stage=="answer" and r.visit!=s.day:
		title=light.title
		var home:bool=Light.read(s,r).path=="window"
		body=light["inside" if home else "outside"]
		var neighbour:String=Voices.PEOPLE[story.neighbor][0]
		rows.append(s.row(_id(s,spouse,"answer"),light.reply if home else "Write back to "+neighbour,
				"+15 %s XP"%story.skill if home else "+15 friendship with "+neighbour,story.icon if home else "town"))
		back="Decide later"
	elif r.visit==s.day:
		body=SEASONS[spouse][_season(s.day)%4][2]
	else:
		body=story[r.kept]
		if stage=="remember":body+="\n"+Light.memory(s,r)
		if r.ritual=="together":body+="\n"+str(story.reminder)
		elif r.ritual=="supper":body+="\nHarold has kept the little table by the window for next year."
	rows.append(s.row("back",back))
	return {"title":title,"body":body,"vignette":plate,"portrait":spouse,"rows":rows}

static func act(s: State, spouse: String, id: String) -> String:
	# Rebuild the options to prevent stale, duplicate or out-of-room choices.
	if not _eligible(s,spouse) or not panel(s,spouse).rows.any(func(row:Dictionary)->bool:return row.id==id):
		return ""
	var r:=_read(s,spouse).duplicate()
	var story: Dictionary=STORIES[spouse]
	r.partner=spouse
	var verb:=id.get_slice(":",3)
	match verb:
		"kiss","listen":
			r.choice=verb
			r.first=s.day
		"own","shared":
			if verb=="own":
				if not s.trade({},{story.item:1}):
					s.notify("Make room in your pack. The note can wait.")
					return ""
			else:
				Social.reward(s,story.neighbor,15)
			r.kept=verb
		"window","road":
			s.flags[Light.KEY]={"partner":spouse,"first":r.first,"kept":r.kept,"night":s.day,"path":verb,"reply":0}
		"answer":
			var d:=Light.read(s,r).duplicate()
			d.reply=s.day
			s.flags[Light.KEY]=d
			if d.path=="window":s.award(story.skill,15)
			else:Social.reward(s,story.neighbor,15)
		"visit":
			r.visit=s.day
			s.stamina=minf(s.max_stamina,s.stamina+20.0)
		"together","supper":
			r.year=_years(s,r)
			r.ritual=verb
			if verb=="together":s.award(story.skill,15)
			else:s.social.inn.rep+=2
		_:
			return ""
	s.flags[KEY]=r
	s.sound("quest")
	return "page:evening"
