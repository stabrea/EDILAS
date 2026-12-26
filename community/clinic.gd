extends RefCounted
## The reedlight feeds on the Mark in deep water. Only a settled condition
## is saved. A swimmer can always leave the channel before contact.
const State = preload("res://core/state.gd")
const Social = preload("res://community/social.gd")
const Voices = preload("res://community/voices.gd")
const Swim = preload("res://journey/swimming.gd")
const Wilds = preload("res://journey/wilds.gd")
const KEY := "haven_clinic_v1"
const CONTACT := &"reedlight_contact"
const DELAY := 8.0
const BASE := {"rev":0,"sprain":0,"reed":0,"ward":0,"shift":0,"wrong":0,"rounds":0}
const PLACES := ["ward_bed","clinic_desk","apothecary"]
const CALLS := [
	["Nell","“I slipped on the last rung. Can you find me a sling for the lamp arm?”","bed","Nell leaves the tower key with the night watch. For once she takes the stairs slowly."],
	["Cor","“A blue star swam up my sleeve at Moonwash. Now it’s drinking the light out of my Mark.”","jar","A reedlight hums inside the jar. Cor asks if it can come along as a reading lamp."],
	["Mira","“I’m well. The tide took my delivery note, and there are six blankets outside with no names.”","ledger","You match each blanket to a bed. Mira has stitched a tiny fish under every chin."]
]
const JOBS := {"bed":["Prepare a ward bed","Set out the sling","bed"],"jar":["Open a silver jar","Catch a reedlight","tonic"],"ledger":["Check the ward roll","Match names and supplies","book"]}

static func _data(s: State) -> Dictionary:
	if not s.flags.has(KEY): return BASE.duplicate()
	var raw: Variant = s.flags[KEY]
	if raw is not Dictionary: return {}
	for field: String in BASE:
		if raw.get(field) is not int or raw[field]<0 or raw[field]>2147483646: return {}
		if field!="rev" and raw[field]>s.day: return {}
	if raw.rounds>raw.shift: return {}
	return raw

static func _save(s: State,d: Dictionary) -> void:
	d.rev += 1
	s.flags[KEY] = d

static func _active(s: State) -> bool:
	return s.flags.get("world_generation",1) in [4,5] and s.difficulty!=0

static func _sick(s: State,d: Dictionary) -> bool:
	return not d.is_empty() and (d.sprain==s.day or d.reed==s.day)

static func bonus(s: State,key: String) -> float:
	if key!="stamina" or s.mode=="arena" or not s.flags.has(KEY) or not _active(s): return 0.0
	return -2.0 if _sick(s,_data(s)) else 0.0

# Sleeping after midnight advances only to 07:00 on the same date.
# The injury clears on sleep too, without refreshing a paid shift or ward.
static func rest(s: State) -> void:
	if s.has_meta(CONTACT): s.remove_meta(CONTACT)
	if not s.flags.has(KEY): return
	var d := _data(s)
	if d.is_empty() or not (_sick(s,d) or d.get("dressed",0)==s.day): return
	d.sprain=0
	d.reed=0
	d.erase("dressed")
	_save(s,d)

static func fallen(s: State) -> void:
	if not _active(s) or s.mode=="arena": return
	var d := _data(s)
	if d.is_empty() or d.sprain==s.day: return
	d.sprain = s.day
	_save(s,d)
	s.notify("Sprained wrist  ·  −2 stamina recovery. Rest overnight or visit the ward.")

static func _danger(s: State) -> bool:
	if s.hp<=0 or not _active(s) or s.unlocked<1 or not Wilds.nearby(s) or Swim.equipped(s): return false
	var p := Vector2i(s.pos.round())
	var cell := s.tile(p)
	return cell.get("depth",0)==3 and not cell.get("bridge",false) and Swim.open_water(s,p)

static func tick(s: State,dt: float) -> void:
	if dt<=0.0 or not is_finite(dt): return
	if not _danger(s):
		if s.has_meta(CONTACT): s.remove_meta(CONTACT)
		return
	var d := _data(s)
	if d.is_empty() or d.ward==s.day or d.reed==s.day:
		if s.has_meta(CONTACT): s.remove_meta(CONTACT)
		return
	var age := float(s.get_meta(CONTACT,0.0))
	if age<=0:
		s.notify("Reedlight parasites  ·  Reach shallows within 8s or wear fins.")
	age += minf(dt,0.25)
	if age<DELAY:
		s.set_meta(CONTACT,age)
		return
	s.remove_meta(CONTACT)
	d.reed = s.day
	_save(s,d)
	s.sound("warning")
	s.notify("Reedlight  ·  −2 stamina recovery. One herb by Wayglass or free clinic care.")

static func status(s: State) -> String:
	if not _active(s) or s.mode=="arena": return ""
	if s.has_meta(CONTACT) and s.mode=="field":
		return "Reedlights  ·  Reach shallows in %ds"%maxi(1,ceili(DELAY-float(s.get_meta(CONTACT))))
	if not s.flags.has(KEY): return ""
	var d := _data(s)
	if not _sick(s,d): return ""
	var condition := "Reedlight" if d.reed==s.day else "Sprained wrist"
	if d.reed==s.day and d.sprain==s.day: condition = "Reedlight + sprain"
	return condition+"  ·  −2 stamina/s  ·  Clinic"

static func _near(s: State,station: String) -> bool:
	return station in PLACES and s.mode=="room" and s.place=="clinic" and s.near(station)

static func _calm(s: State) -> bool:
	return s.mode!="arena" and s.hp>0 and not s.battle.get("aggro",false)

static func _ticket(s: State,d: Dictionary,station: String,verb: String) -> String:
	return "care:%d:%d:%s:%s"%[s.day,d.rev,station,verb]

static func _case(s: State) -> Array:
	return CALLS[posmod(s.seed_value+s.day,CALLS.size())]

static func _wounded(s: State,id: String) -> bool:
	return id in Voices.AIDES and int(s.social.injury.get(id,0))>s.day and not (id=="marcus" and s.flags.get("injured",false))

static func _needs_bed(s: State) -> bool:
	return s.hp<s.max_hp or s.exposure>0.0 or s.stamina<s.max_stamina

static func _exam(s: State,d: Dictionary) -> String:
	var line := "%d/%d HP  ·  Exposure %d%%"%[ceili(s.hp),ceili(s.max_hp),ceili(s.exposure)]
	if _sick(s,d): line += "\n"+status(s)+"  ·  Clears overnight"
	return line

func panel(s: State,page: String) -> Dictionary:
	var d := _data(s)
	var rows: Array[Dictionary] = []
	var body := ""
	var title := "Haven clinic"
	if d.is_empty():
		body = "Elena can’t read this ledger. Your other records are safe."
	elif not _calm(s):
		body = "Finish the fight before seeking care."
	elif page=="field":
		body = _exam(s,d)
		if _sick(s,d):
			rows.append(s.row(_ticket(s,d,page,"wrap"),"Use a field dressing","1 herb  ·  Clear sprain and reedlight","herb"))
		body += "\nElena’s ward treats sprains for free. The apothecary removes reedlights."
	elif not _near(s,page):
		body = "Inside the clinic, approach the west bed, central desk or east apothecary."
	elif page=="clinic_desk":
		title = "Elena’s rounds"
		body = _exam(s,d)+"\nWest for rest and sprains. East for reedlights."
		if d.shift==s.day:
			body += "\n"+str(_case(s)[3])+"\nShifts completed  ·  %d"%d.rounds
		else:
			var patient := _case(s)
			body += "\nApprentice shift  ·  10g\n%s  %s"%[patient[0],patient[1]]
			if d.wrong==s.day: body += "\nElena offers a hint. "+str(JOBS[patient[2]][1])+"."
			for job: String in JOBS:
				rows.append(s.row(_ticket(s,d,page,job),JOBS[job][0],JOBS[job][1],JOBS[job][2]))
	elif page=="ward_bed":
		title = "The quiet ward"
		body = _exam(s,d)
		if d.sprain==s.day:
			rows.append(s.row(_ticket(s,d,page,"sling"),"Fit a sling","Free  ·  Clear sprain","poultice"))
		if s.social.healed!=s.day and _needs_bed(s):
			rows.append(s.row(_ticket(s,d,page,"rest"),"Take the recovery bed","Free once daily  ·  Full health and stamina, clear exposure","bed"))
		elif s.social.healed==s.day:
			body += "\nYou’ve had Elena’s care today. Your own bed still heals overnight."
		for id: String in Voices.AIDES:
			if _wounded(s,id):
				rows.append(s.row(_ticket(s,d,page,id),"Tend "+id.capitalize(),"1 herb  ·  Ready to travel again","heart"))
		if s.flags.get("injured",false):
			body += "\nMarcus needs time on the watch. Ask him about it in Haven."
	elif page=="apothecary":
		title = "The silver jars"
		body = "Reedlights feed on the Mark after eight seconds in the deep Moonwash channel. Wear reed fins or cross on planks."
		if d.reed==s.day:
			rows.append(s.row(_ticket(s,d,page,"lift"),"Lift the reedlight","Free  ·  Protected until tomorrow","tonic"))
		elif not _active(s): body += "\nThese waters spare your Mark."
		elif d.ward!=s.day:
			rows.append(s.row(_ticket(s,d,page,"seal"),"Seal your Mark","1 herb  ·  Repel reedlights until tomorrow","herb"))
		else: body += "\nYour Mark is protected for today."
	rows.append(s.row("close","Return","","return"))
	return {"title":title,"body":body,"portrait":"elena","rows":rows}

func act(s: State,id: String) -> String:
	if not _calm(s) or id.length()>96 or id.count(":")!=4: return ""
	var d := _data(s)
	var station := id.get_slice(":",3)
	var verb := id.get_slice(":",4)
	if d.is_empty() or id!=_ticket(s,d,station,verb): return ""
	if station!="field" and not _near(s,station): return ""
	if station=="field" and verb=="wrap" and _sick(s,d):
		if not _spend(s): return ""
		if d.reed==s.day: d.ward=s.day
		d.dressed=s.day # Optional visual record. Earlier saves have no dressing.
		d.sprain=0
		d.reed=0
		s.notify("Dressing fitted. Your stamina returns at its usual pace.")
	elif station=="clinic_desk" and JOBS.has(verb) and d.shift!=s.day:
		var patient := _case(s)
		if patient[2]!=verb:
			if d.wrong!=s.day:
				d.wrong=s.day
				_save(s,d)
			return ""
		if not s.trade({},{},10): return ""
		d.shift=s.day
		d.rounds+=1
		Social.reward(s,"elena",10)
		s.award("social",5)
		s.notify("Shift complete  ·  +10g  ·  +5 social XP")
	elif station=="ward_bed" and verb=="sling" and d.sprain==s.day:
		d.sprain=0
	elif station=="ward_bed" and verb=="rest" and s.social.healed!=s.day and _needs_bed(s):
		s.hp=s.max_hp
		s.stamina=s.max_stamina
		s.exposure=0.0
		s.social.healed=s.day
	elif station=="ward_bed" and _wounded(s,verb):
		if not _spend(s): return ""
		s.social.injury.erase(verb)
	elif station=="apothecary" and (verb=="lift" or verb=="seal") and d.ward!=s.day and _active(s):
		if verb=="lift":
			if d.reed!=s.day: return ""
		elif d.reed==s.day or not _spend(s): return ""
		d.reed=0
		d.ward=s.day
		if s.has_meta(CONTACT): s.remove_meta(CONTACT)
	else: return ""
	_save(s,d)
	s.sound("quest" if station=="clinic_desk" else "heal")
	return ""

static func _spend(s: State) -> bool:
	if s.trade({"herb":1},{}): return true
	s.notify("Bring one herb or visit the clinic for free care.")
	return false
