extends RefCounted

const Party = preload("res://community/party.gd")
const Post = preload("res://community/porch_post.gd")
const ForgeTrade = preload("res://community/forge_trade.gd")
const Stock = preload("res://craft/stock.gd")
const State = preload("res://core/state.gd")
const Coppice = preload("res://community/coppice.gd")
const TableTalk = preload("res://community/table_talk.gd")
const Voices = preload("res://community/voices.gd")
const Memories = preload("res://community/memories.gd")
const Market = preload("res://community/market.gd")
const Guestbook = preload("res://community/guestbook.gd")
const Tavern = preload("res://community/tavern.gd")
const Refuges = preload("res://community/refuges.gd")
signal served(patron: int, table: int, dish: String)

const FESTIVALS := {
	4:["Bloom Festival","seed","We tuck a wish into each furrow."],
	12:["Lantern Night","wood","Up they go. The whole valley answers."],
	18:["Harvest Feast","carrot","They save the first place for the missing."],
	26:["Star Festival","berry","One little red light for each house on the hill."]
}
const BUNDLES := {
	"kiln":["Rebuild the kiln",{"stone":6,"ore":3,"wood":4},"+1 armor"],
	"pantry":["Open the pantry",{"carrot":3,"fish":2,"berry":4},"+1 stamina recovery"],
	"inn":["Host a supper",{"stew":2,"ale":1,"fish_pie":1},"+5% sale price"]
}

func start(s: State) -> void:
	var bonds: Dictionary = {}
	for id: String in Voices.PEOPLE:
		bonds[id] = 0
	s.social = {
		"bonds":bonds, "talk":{}, "gift":{}, "heard":{}, "story_day":{}, "done":{}, "decisions":{},
		"partner":"", "married":false, "declined":{}, "injury":{}, "festival":0,
		"market":Market.initial(), "inn":Tavern.initial(), "sites":{},
		"projects":{}, "day":s.day, "healed":0
	}

func day(s: State) -> void:
	var v: Dictionary = s.social
	if s.day <= v.day:
		return
	v.day = s.day
	v.market.volume.clear()
	v.market["return"] = {}
	v.market.rev += 1
	Tavern.dawn(v.inn)
	Refuges.dawn(s)
	var date := (s.day-1)%28+1
	if FESTIVALS.has(date):
		s.notify("%s today. Bring a %s to the hall or Thomas." % [FESTIVALS[date][0], FESTIVALS[date][1]])

func death(s: State) -> void:
	if not s.companion.is_empty():
		s.social.injury[s.companion] = s.day + 1
		s.notify(s.companion.capitalize() + " will rest in Haven until tomorrow.")
		s.companion = ""

func bonus(s: State, key: String) -> float:
	var projects: Dictionary = s.social.get("projects", {})
	match key:
		"armor":
			return 1.0 if projects.has("kiln") else 0.0
		"stamina":
			return 1.0 if projects.has("pantry") else 0.0
		"sell":
			return 0.05 if projects.has("inn") else 0.0
	return 0.0

static func reward(s: State, id: String, points: int) -> void:
	var v: Dictionary = s.social
	if points < 1 or not Voices.PEOPLE.has(id) or not Voices.present(s,id):
		return
	var old: int = v.bonds.get(id,0)
	var limit := 1000
	if v.partner == id:
		limit = 1200 if v.married else 1100
	v.bonds[id] = mini(limit, old + points)
	if floori(v.bonds[id]/100.0) > floori(old/100.0):
		s.sound("quest")

static func can_spar(s: State) -> bool:
	return s.mode=="field" and s.region==0 and s.hp>0 and not s.battle.get("aggro",false) \
		and s.near("marcus") and not Party.travelling(s,"marcus") and not Voices.resting(s,"marcus")

func _together(s: State, id: String) -> bool:
	if id == "wanderer":
		return Voices.present(s,id) and s.mode == "room" and s.place == "tavern"
	if Party.travelling(s,id):
		return s.mode in ["field","room","dungeon"]
	return s.near(id)

func talk(s: State, id: String) -> String:
	if id==Post.ID:return Post.greeting(s)
	if not Voices.PEOPLE.has(id) or not _together(s,id):
		return ""
	if s.social.talk.get(id,0) != s.day:
		s.social.talk[id] = s.day
		reward(s,id,20)
		s.award("social",5)
	var reaction := Voices.reaction_id(s)
	var grove:=Coppice.read(s)
	if Coppice.Witness.thanks(s,grove,id):
		var old:int=s.social.bonds.get(id,0)
		reward(s,id,5)
		if s.social.bonds[id]>old:
			s.notify("%s remembers you tending the roots.   ·   +%d friendship"%[Voices.PEOPLE[id][0],s.social.bonds[id]-old])
	Coppice.Witness.inspect(s,grove,id)
	if not s.social.has("heard"):
		s.social.heard = {}
		s.social.story_day = {}
	if reaction != "" and Voices.story_line(s,id) != "" and s.social.heard.get(id,"") != reaction:
		s.social.story_day[id] = s.day
		s.social.heard[id] = reaction
	if Voices.priority(s,id).is_empty():
		TableTalk.greet(s,id)
	s.sound("talk")
	return ("go:social:companion:" if Party.travelling(s,id) else "go:social:npc:") + id

func _local(s: State) -> bool:
	return (s.mode == "field" and (s.near("thomas") or s.near("town0"))) or (s.mode == "room" and s.place == "tavern")

func _town(s: State) -> Dictionary:
	var v: Dictionary = s.social
	var sites := Refuges.flags(s)
	var rows: Array = []
	var text := "%d / 3 flags   ·   %d / 3 restorations   ·   %d tavern renown\n" % [sites.size(), v.projects.size(), v.inn.rep]
	if sites.is_empty():
		text += "Build a flag outside Haven, then a bed and a workbench to welcome a forester."
	else:
		text += "Visit a flag to sponsor workers and collect their goods."
	for i: int in mini(sites.size(),Refuges.NAMES.size()):
		var at: Vector2i = sites[i]
		var detail := "Manage at %s" % at
		var site: Dictionary = v.sites.get(at,{})
		if site.get("raid",0) > 0:
			detail = "Raid resolves at midnight starting day %d   ·   %s" % [site.raid,at]
		rows.append(s.row("page:site:%d" % i,Refuges.NAMES[i],detail))
	var date := (s.day-1)%28+1
	if FESTIVALS.has(date) and v.festival != s.day:
		rows.append(s.row("festival", FESTIVALS[date][0], "At the hall   ·   Offer 1 " + FESTIVALS[date][1]))
	if s.companion:
		rows.append(s.row("speak:"+s.companion,"Talk to " + Voices.PEOPLE[s.companion][0],Voices.AIDES[s.companion]))
		rows.append(s.row("dismiss","Send " + s.companion.capitalize() + " home", "Part ways for now"))
	if Market.city(s) >= 0:
		rows.append(s.row("page:shop","Visit market", "%dg" % s.gold))
	if s.flags.get("northgate",false)==true:
		rows.append(s.row("go:street:guide","Northgate market","North of the farmhouse · 10 merchants","gold"))
	rows.append(s.row("page:friends","People of Haven","Friendship, birthdays and work"))
	rows.append(s.row("page:repair","Restore Haven","Contribute at the hall, Thomas or the tavern"))
	rows.append(s.row("page:tavern","The Rusty Tankard", "Service and accounts"))
	return {"title":"Community", "body":text, "rows":rows}

func _roster(s: State) -> Dictionary:
	var rows: Array = []
	var date := (s.day - 1) % 28 + 1
	for id: String in Voices.PEOPLE:
		if not Voices.present(s,id):
			continue
		var person: Array = Voices.PEOPLE[id]
		var activity:="Traveling with you" if Party.travelling(s,id) else Voices.activity(s,id)
		var info := "%d   ·   %s" % [s.social.bonds.get(id,0), "Birthday!" if date == person[2] else activity]
		rows.append(s.row("page:friend:" + id, person[0], info))
	var body := "Day %d of 28   ·   Work shifts at 6 and 18.\nEarn one heart every 100 points. Talk and give once daily." % date
	return {"title":"Haven ledger","body":body,"rows":rows}

func _npc(s: State, id: String, card: bool) -> Dictionary:
	var v: Dictionary = s.social
	var person: Array = Voices.PEOPLE[id]
	var name_text: String = person[0]
	var points: int = v.bonds.get(id,0)
	var quest: Array = Voices.ERRANDS[id]
	var body := "%d hearts   ·   %d points   ·   %s\n" % [floori(points/100.0),points,Voices.activity(s,id)]
	var rows: Array = []
	if Party.travelling(s,id):
		body = "%d hearts   ·   %d points   ·   Traveling with you\n" % [floori(points/100.0),points]
	if card or not _together(s,id):
		body += "Birthday on day %d. Loves %s.\n" % [person[2],Market.title(person[1])]
		if v.done.has(id):
			body += quest[4]
		elif points >= 100:
			body += "%s   ·   Bring %d %s." % [quest[0],quest[2],Market.title(quest[1])]
		else:
			body += "Earn one heart to hear a personal request."
		if Voices.AIDES.has(id):
			body += "\nAt ten hearts, can travel with you. " + Voices.AIDES[id] + "."
		if _together(s,id):
			rows.append(s.row("speak:"+id,"Speak"))
		rows.append(s.row("back","Return"))
	else:
		var reply:=Voices.line(s,id)
		if Voices.priority(s,id).is_empty() and TableTalk.line(s,id).is_empty():
			var changed:=Coppice.line(s,id)
			if changed:reply=changed
			if id=="garrett":
				reply=preload("res://community/daily_lives.gd").smith_line(s,reply)
		body += "“" + reply + "”"
		match id:
			"martha":
				rows.append(s.row("page:shop","Browse wares","Seeds, provisions and hide"))
				if s.chapter >= 2 and int(s.story.get("care",0)) < 5:
					rows.append(s.row("go:story:martha","A cough behind the counter"))
			"harold":
				rows.append(s.row("page:tavern","Run the bar"))
				rows.append(s.row("go:story:ballad","Hear the ballad"))
				if Voices.present(s,"wanderer"):
					rows.append(s.row("speak:wanderer","Join the Wanderer"))
			"thomas":
				rows.append(s.row("page:town","Open the town ledger"))
			"rosalind","eldric":
				rows.append(s.row("go:story:journal","Compare notes"))
			"elena":
				if v.healed != s.day and (s.hp < s.max_hp or s.exposure > 0.0):
					rows.append(s.row("mend:elena","Treat wounds","1 Herb   ·   Restore health and clear exposure"))
			"lily":
				rows.append(s.row("page:gardening","Ask about planting"))
			"garrett":
				ForgeTrade.add_topic(s,rows)
				rows.append(s.row("go:craft:recipes","Compare patterns"))
		if id in ["eldric","elena"] and s.near(id):
			rows.append(s.row("go:mark:lessons","Study the Mark","Learn a field spell","mark"))
		Memories.add_topics(s,id,rows)
		Coppice.add_topic(s,id,rows)
		preload("res://community/wren_post.gd").add_topic(s,id,rows)
		if points >= 100:
			rows.append(s.row("page:errand:" + id,quest[0], "Remember" if v.done.has(id) else "Personal request"))
		if v.gift.get(id,0) != s.day and points < (1200 if v.married and v.partner == id else (1100 if v.partner == id else 1000)):
			rows.append(s.row("page:gift:" + id, "Offer a gift", "Birthday today!" if Voices.birthday(s,id) else "Loves " + Market.title(person[1])))
		if Voices.AIDES.has(id) and points >= 1000 and not _injured(s,id):
			if s.companion == id:
				rows.append(s.row("dismiss","Rest here for now"))
			elif s.companion.is_empty():
				rows.append(s.row("ally:"+id,"Travel together",Voices.AIDES[id] + "   ·   Solo arenas excluded"))
		if id in Voices.ROMANCE and v.done.has(id) and points >= 800 and not v.declined.has(id):
			if v.partner == "":
				rows.append(s.row("page:promise:"+id, "Ask for a private moment","Romance is optional"))
			elif v.partner == id and not v.married and points >= 1100:
				rows.append(s.row("page:promise:"+id,"Ask to marry","Forge a ring with 1 iron and 1 crystal"))
		rows.append(s.row("close","Until next time"))
	return {"title":name_text,"body":body,"rows":rows,"portrait":id}

func _injured(s: State, id: String) -> bool:
	return Voices.resting(s,id)

func _gift(s: State, id: String, item: String) -> int:
	var base := item.get_slice("@",0)
	if Market.value(item) < 1:
		return 0
	var amount := 0
	if base == Voices.PEOPLE[id][1]:
		amount = 80
	elif base in Market.FOODS or base in ["carrot","berry","herb"]:
		amount = 30
	if amount > 0:
		amount += 5 * Market.quality(item)
	return amount * (3 if Voices.birthday(s,id) else 1)

func _gifts(s: State, id: String) -> Dictionary:
	var rows: Array = []
	for item: String in s.bag:
		var points := _gift(s,id,item)
		if points <= 0 or s.count(item) < 1:
			continue
		rows.append(s.row("give:%s:%s:%d" % [id,item,s.day], "Give " + Market.title(item), "+%d points   ·   %d held" % [points,s.count(item)], item))
	var text := "One gift today. Only welcome gifts are shown." if rows.size() else "Bring a cooked dish, fruit, herbs or " + Market.title(Voices.PEOPLE[id][1]) + "."
	return {"title":"For " + Voices.PEOPLE[id][0], "body":text, "rows":rows, "portrait":id}

# Master cooks eventually stop producing plain food. Fulfil requests from
# the lowest available grades, showing the exact variants before spending.
func _bill(s: State, requested: Dictionary) -> Dictionary:
	var use: Dictionary = {}
	for key: String in requested:
		var remaining: int = requested[key]
		for grade: int in (5 if key in Market.FOODS else 1):
			var variant := key if grade == 0 else key + "@" + str(grade)
			var amount := mini(s.count(variant), remaining)
			if amount > 0:
				use[variant] = amount
				remaining -= amount
			if remaining == 0:
				break
		if remaining > 0:
			return {}
	return use

func _errand(s: State, id: String) -> Dictionary:
	var q: Array = Voices.ERRANDS[id]
	var done: bool = s.social.done.has(id)
	var body := "“%s”" % (q[4] if done else q[3])
	var rows: Array = []
	if done:
		if not s.social.decisions.has(id):
			body += "\n“Could you stay another minute?”"
			rows.append(s.row("listen:"+id, "Sit together", "Build trust   ·   +80 points"))
			rows.append(s.row("share:"+id, "Invite the others over","Share the moment   ·   +15 with everyone"))
		else:
			rows.append(s.row("back","Return"))
	elif int(s.social.bonds[id]) >= 100:
		var bill := _bill(s,{q[1]:q[2]})
		var label := "Bring %d %s" % [q[2], Market.title(q[1])] if bill.is_empty() else "Bring " + Stock.list(bill)
		rows.append(s.row("help:"+id,label,"+150 points and 35g", q[1]))
	return {"title":q[0],"body":body,"rows":rows,"portrait":id}

func _proposal(s: State, id: String) -> Dictionary:
	var wedding: bool = s.social.partner == id
	var rows: Array = []
	var body: String = "“" + Voices.PROMISES[id][1 if wedding else 0] + "”\n"
	if wedding:
		body += "Pledge yourselves at the hall. Your ring uses 1 iron and 1 crystal."
		rows.append(s.row("vows:"+id,"Exchange vows","Permanent for this pilgrimage"))
	else:
		body += "Only one romance in this pilgrimage. Friendship offers the same expedition benefits."
		rows.append(s.row("court:"+id,"Offer a keepsake","One crystal   ·   Begin a romance"))
		rows.append(s.row("friends:"+id,"Stay close friends","Permanently decline this romance"))
	rows.append(s.row("back","Take more time"))
	return {"title":"A quiet moment", "body":body,"rows":rows,"portrait":id}

func _repair(s: State) -> Dictionary:
	var rows: Array = []
	for id: String in BUNDLES:
		var b: Array = BUNDLES[id]
		var bill := _bill(s,b[1])
		var details := Stock.list(b[1]) if bill.is_empty() else Stock.list(bill)
		var desc: String = ("Complete" if s.social.projects.has(id) else details) + "   ·   " + b[2]
		rows.append(s.row("project:"+id,b[0],desc))
	return {"title":"Restore Haven","body":"Give goods at the hall, the tavern or Mayor Thomas. Lower grades go first.","rows":rows}

func panel(s: State, page: String) -> Dictionary:
	var p := page.split(":")
	match p[0]:
		"post":
			return Post.panel(s)
		"forge":
			return ForgeTrade.panel(s)
		"coppice":
			var stump:=Coppice.panel(s,p)
			if not stump.is_empty():return stump
			return {"title":"A living stump","body":"The grove has changed.","rows":[s.row("close","Return")]}
		"memory":
			if p.size()==3 and Voices.PEOPLE.has(p[1]) and _together(s,p[1]):
				var scene := Memories.panel(s,p[1],p[2])
				if not scene.is_empty():
					return scene
			return _roster(s)
		"town":
			return _town(s)
		"friends":
			return _roster(s)
		"repair":
			return _repair(s)
		"npc","companion","friend","gift","errand","promise":
			if p.size() < 2 or p[1] not in Voices.PEOPLE or not Voices.present(s,p[1]):
				return _roster(s)
			match p[0]:
				"gift":
					return _gifts(s,p[1])
				"errand":
					return _errand(s,p[1])
				"promise":
					if p[1] in Voices.ROMANCE:
						return _proposal(s,p[1])
			return _npc(s,p[1],p[0] == "friend")
		"gardening":
			return {"title":"Lily's garden","body":"Build a garden using two wood. Plant one seed, then water every day. You'll get seed back at harvest. A carrot and an herb make stew at the stove.","rows":[s.row("back","Thank Lily")],"portrait":"lily"}
		"shop","market","sell":
			return Market.panel(s,p[0] == "sell")
		"notes":
			return Guestbook.panel(s,page)
		"tavern","list","take","star","hire","books","pennants","pennant":
			var service := Tavern.panel(s,page if p[0] == "pennant" else p[0])
			if page == "tavern" and s.social.inn.table < 0:
				var line := Memories.inn_line(s)
				if line != "":
					service.body += "\n"+line
			if page == "tavern" and _together(s,"wanderer"):
				service.rows.append(s.row("speak:wanderer", "Join the Wanderer", "A place by the window"))
			return service
		"site","role","route","growth":
			return Refuges.panel(s,p)
	return _town(s)

func _celebrate(s: State) -> void:
	var date := (s.day-1)%28+1
	if not _local(s) or not date in FESTIVALS or s.social.festival == s.day:
		s.notify("Join the festival at the hall, Thomas or Harold's inn.")
		return
	var event: Array = FESTIVALS[date]
	var item: String = event[1]
	if not s.trade({item:1},{}):
		s.notify("Bring one " + item + ".")
		return
	s.social.festival = s.day
	for person: String in Voices.PEOPLE:
		reward(s,person,35)
	s.notify(event[2] + "   +35 with all")
	s.award("social",30)
	s.sound("quest")

func _personal(s: State, p: PackedStringArray) -> String:
	if p.size() < 2 or not Voices.PEOPLE.has(p[1]) or not _together(s,p[1]):
		return ""
	var id := p[1]
	var v: Dictionary = s.social
	var points: int = v.bonds.get(id,0)
	match p[0]:
		"speak":
			return talk(s,id)
		"give":
			if p.size() != 4 or int(p[3]) != s.day or v.gift.get(id,0) == s.day:
				return ""
			var amount := _gift(s,id,p[2])
			if amount < 1 or points >= (1200 if v.married and v.partner == id else (1100 if v.partner == id else 1000)):
				s.notify("No gift needed.")
				return ""
			if not s.trade({p[2]:1}, {}):
				return ""
			v.gift[id] = s.day
			reward(s,id,amount)
			s.notify("Gift accepted   ·   +%d with %s" % [int(v.bonds[id]) - points,Voices.PEOPLE[id][0]])
			s.award("social",10)
			s.sound("quest")
			return "back"
		"help":
			if points < 100 or v.done.has(id):
				return ""
			var q: Array = Voices.ERRANDS[id]
			var bill := _bill(s,{q[1]:q[2]})
			if bill.is_empty() or not s.trade(bill, {}, 35):
				s.notify("Bring %d %s for this request." % [q[2],Market.title(q[1])])
				return ""
			v.done[id] = true
			reward(s,id,150)
			s.notify("Request complete   ·   +35g")
			s.award("social",25)
			s.sound("quest")
		"share","listen":
			if not v.done.has(id) or v.decisions.has(id):
				return ""
			v.decisions[id] = p[0]
			if p[0] == "listen":
				reward(s,id,80)
				s.notify("You stay until the lamps go out.")
			else:
				for person: String in Voices.PEOPLE:
					reward(s,person,15)
				s.notify("Word spreads. +15 with everyone.")
			return "back"
		"court","friends","vows":
			if id not in Voices.ROMANCE or v.declined.has(id) or not v.done.has(id) or points < 800:
				return ""
			if p[0] == "vows":
				if v.partner != id or v.married or points < 1100:
					return ""
				if not s.trade({"iron":1,"crystal":1},{}):
					s.notify("Bring 1 iron and 1 crystal for the ring.")
					return ""
				v.married = true
				s.flags.vow_day_v1 = s.day
				reward(s,id,100)
				s.notify("Every bell in Haven rings for your wedding.")
			elif v.partner == "":
				if p[0] == "friends":
					v.declined[id] = true
					s.notify("You promise a lasting friendship.")
				else:
					if not s.trade({"crystal":1},{}):
						s.notify("Bring a crystal for a keepsake.")
						return ""
					v.partner = id
					s.notify("You make plans to meet by the water.")
			s.sound("quest")
			return "back"
		"ally":
			if id in Voices.AIDES and points >= 1000 and s.companion.is_empty() and not _injured(s,id):
				s.companion = id
				s.notify("Joined by " + Voices.PEOPLE[id][0])
		"mend":
			if id == "elena" and v.healed != s.day and (s.hp < s.max_hp or s.exposure > 0.0):
				if s.trade({"herb":1},{}):
					s.hp = s.max_hp
					s.exposure = 0.0
					v.healed = s.day
					s.sound("heal")
				else:
					s.notify("Bring one herb.")
	return ""

func act(s: State, action: String) -> String:
	var p := action.split(":")
	match p[0]:
		"blade":
			return ForgeTrade.act(s,action)
		"coppice":
			return Coppice.act(s,action)
		"remember":
			if p.size()==4 and Voices.PEOPLE.has(p[1]) and _together(s,p[1]) and Memories.choose(s,p[1],p[2],p[3]):
				if p[1] == p[2]:
					reward(s,p[1],15)
				elif p[3] == "private":
					reward(s,p[2],30)
				s.sound("talk")
				return "page:memory:%s:%s" % [p[1],p[2]]
			return ""
		"cash":
			Market.act(s,p)
		"letter":
			Guestbook.reply(s,p)
		"bar":
			if p.size()==4 and p[2]=="serve":
				var inn: Dictionary = s.social.inn
				var patron: int = inn.table
				var table: int = inn.get("seat_slot",0)
				var previous: int = inn.total
				var result := Tavern.act(s,p)
				if inn.total>previous: served.emit(patron,table,p[3].get_slice("@",0))
				return result
			return Tavern.act(s,p)
		"site":
			return Refuges.act(s,p)
		"festival":
			_celebrate(s)
		"project":
			if p.size() != 2 or p[1] not in BUNDLES or s.social.projects.has(p[1]):
				return ""
			if not _local(s):
				s.notify("Bring goods to Thomas, the hall or the inn.")
				return ""
			var bill := _bill(s,BUNDLES[p[1]][1])
			if bill.is_empty() or not s.trade(bill,{}):
				s.notify("Check the quantities. Any quality works.")
				return ""
			s.social.projects[p[1]] = true
			s.award("social",35)
			s.sound("quest")
			s.notify("Haven restored   ·   " + BUNDLES[p[1]][2])
		"dismiss":
			preload("res://community/party.gd").release(s)
			s.companion = ""
		_:
			return _personal(s,p)
	return ""
