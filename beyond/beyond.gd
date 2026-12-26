extends RefCounted
## Optional expeditions and their home consequences. Story gates, generated
## rooms, actual shrines, hits, pauses and transitions remain session-owned.
const State = preload("res://core/state.gd")
const Courts = preload("res://beyond/courts.gd")
const Book = preload("res://beyond/errands.gd")
const Rift = preload("res://beyond/rift.gd")
const Memory = preload("res://beyond/memories.gd")
const Shadow = preload("res://beyond/shadow.gd")
const Names = preload("res://craft/stock.gd")
const REGIONS := ["Haven", "Rotwood", "Ashlands", "Drowned Depths", "Bone Wastes", "Void"]
const DUELS := {"harvest":"Harvest Horror", "blight":"Blight Mother", "stone":"Stone Titan",
	"kraken":"Kraken", "wyrm":"Sand Wyrm", "sovereign":"Void Sovereign", "source":"The Source"}

func start(s: State) -> void:
	s.flags["rift_tier"] = 1
	s.flags["beyond"] = {
		"run":{}, "ticket":{}, "pass_day":0, "high":0, "fast":false, "seals":{},
		"finds":{}, "settled":{}, "stock":{}, "receipt":{}, "badges":{},
		"dream":"", "dream_choice":"", "answer":"", "benefits":{}
	}

func slept(s: State) -> void:
	Memory.slept(s)

func visit(s: State, id: String) -> String:
	if s.mode != "field" or not s.near(id):
		return ""
	if id == "rift":
		return "go:beyond:rift"
	if id in Book.SITES and s.unlocked >= Book.SITES[id].region:
		return "go:beyond:site:" + id
	return ""

func bonus(s: State, key: String) -> float:
	var amount := 0.0
	if key in ["enemy_power","enemy_armor"] and s.cycle > 0:
		amount = [0.0,0.30,0.60,1.0][mini(s.cycle,3)] + minf(1.0, maxf(0.0, (s.cycle-3) * 0.25))
	if not s.flags.has("beyond"):
		return amount
	var log: Dictionary = s.flags.beyond
	amount += float(log.benefits.get(key,0))
	if log.answer != "" or log.dream_choice != "":
		amount += Memory.bonus(s,key)
	if s.mode != "dungeon" or log.run.is_empty() or s.place != log.run.id:
		return amount
	if s.place == "rift":
		return amount + Rift.bonus(log.run,key,s.hp/s.max_hp,s.stamina/s.max_stamina)
	if s.place in Book.SITES:
		amount += float(Book.SITES[s.place].strain.get(key,0))
	return amount

func tick(s: State, dt: float) -> void:
	if s.mode == "dungeon" and s.place == "rift" and dt > 0 and is_finite(dt):
		var run: Dictionary = s.flags.beyond.run
		if run.get("id","") == "rift":
			Rift.tick(s,run,dt)

func status(s: State) -> String:
	if s.mode != "dungeon":
		return ""
	var run: Dictionary = s.flags.beyond.run
	if run.get("id","") != s.place:
		return ""
	if s.place == "rift":
		return Rift.status(run)
	if s.place == "shadow" and Shadow.available(s) and not Shadow.choices(s).has(str(s.floor_no - 1)):
		return "Shadow echo nearby • Open Chronicle"
	return Book.SITES[s.place].name

func retreat(s: State) -> void:
	var log: Dictionary = s.flags.beyond
	if log.run.get("id","") == "rift":
		# Keep the original boon and the time spent. Restarting cannot reroll
		# a paid attempt, recharge the bell or farm the same rooms.
		log.ticket = log.run.duplicate(true)
	log.run = {}

func _begin(s: State, id: String) -> String:
	if visit(s,id).is_empty() or id not in Book.SITES or not s.flags.beyond.run.is_empty():
		s.notify("Go to the marked entrance to set out.")
		return ""
	s.flags.beyond.run = {"id":id}
	return "do:enter:" + id

func complete(s: State) -> String:
	var log: Dictionary = s.flags.beyond
	var run: Dictionary = log.run
	if s.mode != "dungeon" or not s.near("stairs"):
		return ""
	if run.is_empty():
		if Courts.eligible(s,s.place) and Courts.outcome(s,s.place).is_empty():
			return "go:beyond:court:"+s.place
		return "go:beyond:receipt" if log.receipt.get("place","") == s.place else "do:exit"
	if run.id != s.place or (s.place != "rift" and s.place not in Book.SITES):
		return ""
	var end: int = 3 if s.place == "rift" else Book.SITES[s.place].floors
	if s.floor_no != end:
		return ""
	var report: Dictionary
	if s.place == "rift":
		if run.tier <= log.high or run.tier != s.flags.rift_tier:
			return ""
		report = Rift.record(s,run)
	elif log.finds.has(s.place):
		log.run = {}
		if Courts.eligible(s,s.place) and Courts.outcome(s,s.place).is_empty():
			return "go:beyond:court:"+s.place
		s.notify("The old caches remain empty.")
		return "do:exit"
	else:
		var job: Dictionary = Book.SITES[s.place]
		log.finds[s.place] = true
		s.mark.coins += 50
		report = {"title":job.name, "body":job.find + "\n\n+50 Mark coins. Take %s to %s. Open the Chronicle beside them to choose its future." % [job.object,str(job.who).capitalize()], "gain":job.supplies, "gold":20 + job.region*8}
	# Detach run first. A second click on the stair can only reopen the receipt.
	log.run = {}
	report.place = s.place
	report.body += "\n\n%d gold   •   %s" % [report.gold,Names.list(report.gain)]
	s.gold += int(report.gold)
	if not s.trade({},report.gain):
		for item: String in report.gain:
			log.stock[item] = int(log.stock.get(item,0)) + int(report.gain[item])
		report.body += "\nYour bag is full. The supplies are stored in the Parcels page of the Chronicle."
	log.receipt = report
	s.award("exploration",55)
	s.sound("victory")
	return "go:beyond:receipt"

func _parcel(s: State, id: String) -> String:
	var stock: Dictionary = s.flags.beyond.stock
	if not stock.has(id):
		return ""
	var n := mini(Names.room(s.bag,id,Names.CAPACITY),int(stock[id]))
	if n <= 0 or not s.trade({},{id:n}):
		s.notify("Make space in your pack first.")
		return ""
	stock[id] -= n
	if stock[id] == 0:
		stock.erase(id)
	s.notify("Collected %d %s." % [n,Names.title(id)])
	s.sound("loot")
	return ""

func _return(s: State, id: String, project: bool) -> String:
	var log: Dictionary = s.flags.beyond
	if id not in Book.SITES or not log.finds.has(id) or log.settled.has(id):
		return ""
	var job: Dictionary = Book.SITES[id]
	if not s.near(job.who) or s.mode not in ["field","room"]:
		s.notify("Stand beside %s to complete this errand." % str(job.who).capitalize())
		return ""
	log.settled[id] = project
	if project:
		for key: String in job.bonus:
			log.benefits[key] = float(log.benefits.get(key,0)) + float(job.bonus[key])
	else:
		s.gold += 180
	s.award("social",45)
	s.sound("quest")
	return "page:site:" + id

func _feat(s: State, id: String) -> bool:
	var log: Dictionary = s.flags.beyond
	match id:
		"house":
			var kit := {}
			for pieces: Array in s.blocks.values():
				for piece: String in pieces:
					kit[piece] = true
			return kit.has_all(["bed","stove"]) and (kit.has("lantern") or kit.has("campfire"))
		"guest": return s.social.get("inn",{}).get("rep",0) >= 10
		"road":
			for idx: int in 7:
				if not s.visited.get("town%d" % idx,false):
					return false
			return true
		"guide": return log.settled.size() == Book.SITES.size()
		"rift": return log.high > 0
		"clock": return log.fast
		"shade": return log.finds.has("shadow")
		"gate": return not s.ending.is_empty()
		"answer": return log.high >= Rift.LIMIT
		"dream": return not log.dream_choice.is_empty()
	return false

func _medal(s: State, id: String) -> String:
	var medals: Dictionary = s.flags.beyond.badges
	if not medals.has(id) and _feat(s,id):
		medals[id] = s.day
		s.mark.resolve += 1
		s.sound("mark")
		s.notify("Inscribed   •   %s   •   +1 Resolve Board point" % Book.TITLES[id])
	return ""

func act(s: State, action: String) -> String:
	var verb := action.get_slice(":",0)
	var id := action.get_slice(":",1)
	match verb:
		"shadow": return Shadow.act(s,action)
		"shadow_research":
			var world: Dictionary = s.flags.beyond.get("shadow_world", {})
			if world.get("studied",false) or int(world.get("shards",0)) < 4 or not s.near("eldric") or s.mode not in ["field", "room"]:
				s.notify("Bring all four memory shards to Eldric in Haven.")
				return ""
			world.shards = 0
			world.studied = true
			var effects: Dictionary = s.flags.beyond.benefits
			effects["resistance"] = float(effects.get("resistance",0.0)) + 0.04
			s.award("social",45)
			s.sound("quest")
			s.notify("Eldric studies the reflections. Exposure resistance +4%.")
			return "page:shadow_world"
		"court": return Courts.act(s,action)
		"ring","resume_rift": return Rift.enter(s,action)
		"enter": return _begin(s,id)
		"grant","pay": return _return(s,id,verb=="grant")
		"claim": return _parcel(s,id)
		"medal": return _medal(s,id)
		"answer": return Memory.answer(s,action)
		"fight":
			if id in DUELS and not s.ending.is_empty() and s.mode == "field" and not s.battle.get("aggro",false):
				return "do:rematch:" + id
			s.notify("Reach quiet ground outdoors before calling an echo.")
		"pin":
			if id == "rift" and s.unlocked >= 3 or (id in Book.SITES and s.unlocked >= Book.SITES[id].region):
				s.flags["pin"] = id
				s.notify("Expedition pinned on the map.")
				return "close"
	return ""

func _chronicle(s: State) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	var rows: Array = []
	if not log.stock.is_empty():
		rows.append(s.row("page:parcels","Parcels","Collect supplies held for you.","bag"))
	if not log.dream.is_empty():
		rows.append(s.row("page:dream","A shared dream",log.dream.capitalize(),"heart"))
	if s.cycle > 0:
		rows.append(s.row("page:cycle",Memory.CYCLES[mini(3,s.cycle)-1].title, "A memory from the previous journey","book"))
	if Shadow.available(s) or not Shadow.choices(s).is_empty():
		rows.append(s.row("page:echoes","Echoes of Haven", "Remember the people on the other side of the glass.","journal"))
	if log.has("shadow_world"):
		rows.append(s.row("page:shadow_world", "The reflected roads", "Memory shards and Eldric’s study.", "crystal"))
	rows.append(s.row("page:jobs","Errands", "%d returned   •   %d waiting for delivery" % [log.settled.size(),log.finds.size() - log.settled.size()],"journal"))
	rows.append(s.row("page:voices","The Moving Rift", "Deepest crossing   •   %d   /   %d" % [log.high,Rift.LIMIT],"crystal"))
	rows.append(s.row("page:badges","Milestones", "%d of %d inscribed" % [log.badges.size(),Book.TITLES.size()],"mark"))
	if s.ending != "":
		rows.append(s.row("page:courts","Four surviving courts","Confront the Monarchs beneath the road.","quest"))
		rows.append(s.row("page:rematch","Echoes of the Gate","Revisit an old fight.","gear"))
	var body := "A record of the roads you chose. Far from the Gate, people still need things brought home."
	if not log.run.is_empty():
		body = Rift.describe(log.run) if log.run.id == "rift" else Book.SITES[log.run.id].rule
		body += "\n" + status(s)
	elif not log.receipt.is_empty():
		rows.append(s.row("page:receipt","Last expedition",log.receipt.title))
	rows.append(s.row("back","Back"))
	return {"title":"The Chronicle","body":body,"rows":rows}

func _site(s: State, id: String) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	if id not in Book.SITES or s.unlocked < Book.SITES[id].region:
		return _chronicle(s)
	var job: Dictionary = Book.SITES[id]
	var who: String = str(job.who).capitalize()
	var rows: Array = []
	var body: String = job.lead + "\n\n" + job.rule
	if log.settled.has(id):
		body = job["return"] + "\n\n" + (job.effect if log.settled[id] else "You took the 180 gold.")
	elif log.finds.has(id):
		body = job.find + "\n\nTake %s to %s%s. Choose payment or a permanent improvement." % [job.object,who," at the Rusty Tankard" if job.who == "harold" else " in Haven"]
		if s.near(job.who):
			rows.append(s.row("grant:"+id,job.project,job.effect))
			rows.append(s.row("pay:"+id,"Take the bounty","180 gold instead of the improvement.","gold"))
	if Courts.eligible(s,id) and Courts.outcome(s,id).is_empty():
		body += "\n\nThe court of %s awaits at the last stair." % Courts.THRONES[id].name
	if id == "shadow" and s.mode == "field" and s.near(id):
		rows.append(s.row("do:shadow_world", "Cross into the Shadow World", "Explore the reflected roads. Return through the gate." , "crystal"))
	if s.mode == "field" and s.near(id):
		var revisit: bool = log.finds.has(id)
		var floor_no: int = s.travel.get("floor:"+id,1)
		rows.append(s.row("enter:"+id, "Revisit" if revisit else "Descend", "Cleared. No repeat bounty." if revisit else "Floor %d of %d   •   Shrines and caches persist." % [floor_no,job.floors]))
	elif not log.finds.has(id):
		rows.append(s.row("pin:"+id,"Pin on map",REGIONS[job.region],"map"))
	rows.append(s.row("back","Back"))
	return {"title":job.name,"body":body,"rows":rows,"portrait":job.who}

func panel(s: State, page: String) -> Dictionary:
	var log: Dictionary = s.flags.beyond
	var rows: Array = []
	var title := ""
	var body := ""
	var arg := page.get_slice(":",1)
	match page.get_slice(":",0):
		"shadow_world":
			var realm: Dictionary = log.get("shadow_world", {})
			title = "The reflected roads"
			body = "Four caches lie at the ends of the reflected roads. Their fragments show Haven as it might have been. The gate at the crossroads returns you to the entrance in the Void."
			body += "\n\nDiscoveries: %d of 4." % realm.get("claimed",{}).size()
			if realm.get("studied",false):
				body += "\nEldric studied the four fragments and taught Haven to recognize the approach of corruption. Exposure resistance +4%."
			else:
				body += "\nMemory shards: %d of 4. Bring them to Eldric in Haven." % int(realm.get("shards",0))
				if int(realm.get("shards",0)) >= 4 and s.near("eldric") and s.mode in ["field", "room"]:
					rows.append(s.row("shadow_research", "Ask Eldric to study the shards", "+4% exposure resistance", "crystal"))
		"echoes": return Shadow.panel(s)
		"echo_record": return Shadow.record(s,int(arg))
		"courts": return Courts.index(s)
		"court": return Courts.panel(s,arg)
		"rift": return Rift.open_panel(s)
		"boon","burden","bell": return Rift.selection(s,page)
		"site": return _site(s,arg)
		"cycle","cycle_answer","dream","dream_answer": return Memory.panel(s,page)
		"parcels":
			title = "Parcels"
			body = "The porters hold any supplies that won’t fit your pack."
			for item: String in log.stock:
				rows.append(s.row("claim:"+item,Names.title(item),"Collect up to %d" % int(log.stock[item]),Names.base(item)))
		"receipt":
			title = log.receipt.get("title","Expedition")
			body = log.receipt.get("body","")
			# Reopening a historical receipt away from the landing must not
			# silently bypass the pause menu's retreat confirmation.
			if s.mode == "dungeon" and log.run.is_empty() and log.receipt.get("place","") == s.place and s.near("stairs"):
				if Courts.eligible(s,s.place) and Courts.outcome(s,s.place).is_empty():
					rows.append(s.row("page:court:"+s.place,"Seek an audience",Courts.THRONES[s.place].name))
				rows.append(s.row("do:exit","Return to daylight"))
		"jobs":
			title = "Errands"
			body = "Find an entrance, solve the shrines and bring the lost object back. Return it through this page beside its owner."
			for site: String in Book.SITES:
				var job: Dictionary = Book.SITES[site]
				if job.region > s.unlocked:
					continue
				var note := "%s   ·   %d floors" % [REGIONS[job.region], job.floors]
				if log.settled.has(site):
					note = "Returned   ·   " + (str(job.effect) if log.settled[site] else "Paid")
				elif log.finds.has(site):
					note = "Ready   ·   Speak here beside " + str(job.who).capitalize()
				rows.append(s.row("page:site:"+site,job.name,note,"quest"))
		"rematch":
			title = "Echoes of the Gate"
			body = "Recall any guardian on quiet ground outdoors. The first victory against each one each day pays 40 gold. The story stays as you left it."
			if not s.ending.is_empty():
				for boss: String in DUELS:
					rows.append(s.row("fight:"+boss,DUELS[boss]))
		"badges":
			title = "Milestones"
			body = "Inscribe an achievement to bank one Resolve Board point. Spend points from rank B."
			for feat: String in Book.TITLES:
				var label: String = Book.TITLES[feat]
				var ready: bool = _feat(s,feat) and not log.badges.has(feat)
				if log.badges.has(feat):
					label = "Day %d   ·   %s" % [log.badges[feat],label]
				elif ready:
					label = "Inscribe   ·   " + label
				rows.append(s.row("medal:"+feat if ready else "locked:"+feat,label,Book.FEATS[feat],"mark" if ready else ""))
		"voices":
			title = "The Moving Rift"
			body = "At rank B, find the brass bell in the Drowned Depths. Cross each tier or plunge deeper to skip the intervening caches. A fifth tier pays a Board point. At each twenty-fifth, listen."
			if s.unlocked >= 3:
				rows.append(s.row("pin:rift","Pin the Rift","Drowned Depths","map"))
			if not log.ticket.is_empty():
				body += "\n\nWaiting   •   " + Rift.status(log.run if log.run.get("id","") == "rift" else log.ticket)
			for stage: int in Rift.WHISPERS:
				if stage <= log.high:
					rows.append(s.row("page:voice:%d" % stage, "Tier %d" % stage,"Read the message"))
		"voice":
			var stage := int(arg)
			if stage <= log.high and Rift.WHISPERS.has(stage):
				title = "Tier %d" % stage
				body = Rift.WHISPERS[stage]
		_:
			return _chronicle(s)
	rows.append(s.row("back","Back"))
	return {"title":title,"body":body,"rows":rows}
