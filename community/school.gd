extends RefCounted
## Night school for adults on the road. Read progress directly from the
## expedition, craft and inn ledgers so old accomplishments still count.
const State = preload("res://core/state.gd")
const Social = preload("res://community/social.gd")
const KEY := "haven_school"
const TEACHERS := ["marcus","garrett","elena","eldric","harold"]
const CLASSES := {
	"marcus":["Hold the bridge","shield","Win a spar with Marcus or defeat a foe in the field.",
		"Find Marcus in the square. Guard just before contact, then counter as he recovers.",
		"“She used to sprint across the bridge. Now she looks back to count the people crossing.”"],
	"garrett":["Bend the axle","hammer","Finish smelting one batch of iron at a furnace.",
		"At the forge east of the well. Bring two ore and one wood. Close the menu for ten seconds, then collect.",
		"“That squeak? Tavi filed two names under the axle. Left just enough steel to sing.”"],
	"elena":["Bind a wound","poultice","Make a poultice by hand from two herbs.",
		"Elena works near the farmhouse. In the pack, use a poultice when hurt to regain 30 health.",
		"“A loose knot. The hand under that bandage still has to hold a lantern.”"],
	"eldric":["Light the crossing","mark","Cast a field spell successfully or renew the ward at the altar.",
		"By the altar. Learn a spell from Eldric or Elena, then try it outdoors. The first lesson is free.",
		"“The little lamp keeps a beat. Tavi says a pulse travels further through fog than a shout.”"],
	"harold":["A seat by the stove","stew","Serve one paying guest at the Rusty Tankard.",
		"At the taproom counter. Make stew from a carrot and an herb. Stock the slate, seat a guest and serve.",
		"“I gave her my last clean bowl. She came back with two. I never asked where she found the second.”"]
}
const STAGES := [
	"Tavi unfolds a rain-blurred plan for a rescue cart. “My sister had to walk out of the mines on a broken foot.”",
	"“The wheel’s taller than I am.” Tavi has drawn a much smaller wheel over it.",
	"Two long handles now reach the edge of Tavi’s page. “One for each of us?”",
	"There’s a little bell on the drawing. “So my sister will hear us coming.”",
	"The plans smell of linseed oil. Tavi has left a space beside her name.",
	"Tavi’s sister rings the bell. Tonight, she’s driving the cart."
]

static func record(s: State) -> Dictionary:
	if not s.flags.has(KEY): return {}
	var raw: Variant = s.flags[KEY]
	if raw is not Dictionary or raw.get("credits") is not Dictionary or raw.get("last") is not int or raw.get("gift") is not String:
		return {}
	if raw.last<0 or raw.last>s.day or raw.gift not in ["","guard","carry"]:
		return {}
	var credits: Dictionary = raw.credits
	if credits.size()>TEACHERS.size() or credits.is_empty()!=(raw.last==0) or credits.size()>raw.last:
		return {}
	if raw.gift!="" and credits.size()!=TEACHERS.size(): return {}
	for key: Variant in credits:
		if key is not String or key not in TEACHERS or credits[key] not in ["share","shift"]: return {}
	return raw

static func _here(s: State, id: String) -> bool:
	if s.hp<=0 or s.battle.get("aggro",false): return false
	if id=="harold":
		return s.mode=="room" and s.place=="tavern" and (s.near("bar") or s.near("harold"))
	return s.mode=="field" and s.region==0 and (s.near(id) or s.companion==id)

static func _done(s: State, id: String) -> bool:
	match id:
		"marcus":
			if s.battle.get("kills",0)>0: return true
			for key: Variant in s.claimed:
				if key is String and key.begins_with("duel:marcus:") and s.claimed[key]==true: return true
		"garrett": return s.craft.mastery.get("iron",0)>0
		"elena": return s.craft.mastery.get("poultice",0)>0
		"eldric":
			if s.flags.get("ritual",false): return true
			for n: Variant in s.mark.get("field_art",{}).get("casts",{}).values():
				if n is int and n>0: return true
		"harold": return s.social.inn.total>0
	return false

static func _ticket(s: State, record_data: Dictionary, verb: String, id: String) -> String:
	var revision: int = record_data.credits.size() if not record_data.is_empty() else -1
	return "school:%d:%d:%s:%s"%[s.day,revision,verb,id]

static func _friend(d: Dictionary) -> int:
	return d.credits.values().count("share")

static func _title(d: Dictionary) -> String:
	var shared := _friend(d)
	if shared>=3: return "Tavi  ·  Friend"
	if shared>0: return "Tavi  ·  Study partner"
	return "Tavi  ·  Classmate"

static func _class(s: State, d: Dictionary, id: String) -> Dictionary:
	var info: Array = CLASSES[id]
	var rows: Array[Dictionary] = []
	var body: String = info[2]+"\n"+info[3]
	var near := _here(s,id)
	if d.credits.has(id):
		body = info[4]
		body += "\nYou taught Tavi." if d.credits[id]=="share" else "\nYou worked a paid shift."
	elif _done(s,id):
		if d.last==s.day: body = "Practice complete. Your next credit is available tomorrow."
		elif not near: body = "Practice complete. Return to "+id.capitalize()+" for your credit.\n"+str(info[3])
		else:
			body = "Fieldwork complete. "+id.capitalize()+" will sign today’s page."
			rows.append(s.row(_ticket(s,d,"share",id),"Show Tavi how","Build trust with Tavi  ·  +20 with "+id.capitalize(),"heart"))
			rows.append(s.row(_ticket(s,d,"shift",id),"Take a paid shift","+8 gold  ·  +10 with "+id.capitalize(),"gold"))
	else:
		match id:
			"marcus":
				if near and s.companion!="marcus" and not s.flags.get("injured",false):
					rows.append(s.row(_ticket(s,d,"spar",id),"Spar with Marcus","First to two guard breaks.","sword"))
			"garrett":
				if s.mode=="field" and s.near("furnace"):
					rows.append(s.row("go:craft:recipes:furnace","Use the furnace","","furnace"))
			"elena": rows.append(s.row("go:craft:recipe:poultice","Open the recipe","","herb"))
			"eldric": rows.append(s.row("go:mark:lessons","Field magic","","mark"))
			"harold":
				if near: rows.append(s.row("go:social:tavern","Step behind the bar","","stew"))
	rows.append(s.row("close","Return to the world","","return"))
	return {"title":info[0],"body":body,"portrait":id,"rows":rows}

func panel(s: State, page: String) -> Dictionary:
	var d := record(s)
	var rows: Array[Dictionary] = []
	if d.is_empty():
		if s.flags.has(KEY):
			return {"title":"Haven Academy","body":"This school record could not be read.","rows":[s.row("close","Return")]}
		rows.append(s.row(_ticket(s,d,"join","roll"),"Sign the roll","Free  ·  Five practical lessons, in any order","book"))
		rows.append(s.row("close","Another time"))
		return {"title":"Haven Academy","body":"A night school for working adults. Meet your classmate Tavi and help build a rescue cart.","rows":rows}
	if page.begins_with("lesson:") and page.trim_prefix("lesson:") in TEACHERS:
		return _class(s,d,page.trim_prefix("lesson:"))
	var count: int = d.credits.size()
	var body := "%s  ·  %d/5 credits\n%s"%[_title(d),count,STAGES[count]]
	if count==TEACHERS.size():
		if d.gift.is_empty():
			body += "\nMarcus offers one piece of training to keep."
			rows.append(s.row(_ticket(s,d,"graduate","guard"),"Brace the frame","+1 armor for this journey","shield"))
			rows.append(s.row(_ticket(s,d,"graduate","carry"),"Carry in rhythm","+1 stamina recovery per second","lightning"))
		else:
			body += "\n"+("Tavi painted both your names under the seat." if _friend(d)>=3 else "Your pay slips are tucked under the seat.")
			body += "\nGraduate  ·  "+("+1 armor" if d.gift=="guard" else "+1 stamina recovery")
	else:
		body += "\nAnother credit tomorrow." if d.last==s.day else "\nEarn one credit per day with a teacher."
	for id: String in TEACHERS:
		var info: Array = CLASSES[id]
		var status := "Signed" if d.credits.has(id) else ("Ready" if _done(s,id) else "Practice")
		rows.append(s.row("page:lesson:"+id,info[0],id.capitalize()+"  ·  "+status,info[1]))
	return {"title":"Haven Academy","body":body,"rows":rows}

func act(s: State, id: String) -> String:
	if id.length()>90 or id.count(":")!=4 or s.hp<=0 or s.mode=="arena" or s.battle.get("aggro",false): return ""
	var d := record(s)
	var verb := id.get_slice(":",3)
	var key := id.get_slice(":",4)
	if id!=_ticket(s,d,verb,key): return ""
	if d.is_empty():
		if s.flags.has(KEY) or verb!="join" or key!="roll": return ""
		s.flags[KEY] = {"credits":{},"last":0,"gift":""}
		s.sound("quest")
		return ""
	if d.gift!="": return ""
	if verb=="graduate":
		if key not in ["guard","carry"] or d.credits.size()!=TEACHERS.size(): return ""
		d.gift = key
		var stat := "armor" if key=="guard" else "stamina"
		s.modifiers[stat] = float(s.modifiers.get(stat,0.0))+1.0
		s.sound("level")
		return ""
	if key not in TEACHERS or d.credits.has(key) or not _here(s,key): return ""
	if verb=="spar" and key=="marcus" and s.companion!="marcus" and not s.flags.get("injured",false) and not _done(s,key):
		return "do:rematch:marcus"
	if verb not in ["share","shift"] or d.last==s.day or not _done(s,key): return ""
	if verb=="shift" and not s.trade({}, {}, 8): return ""
	d.credits[key] = verb
	d.last = s.day
	Social.reward(s,key,20 if verb=="share" else 10)
	s.sound("quest")
	s.notify(CLASSES[key][4])
	return "page:campus"
