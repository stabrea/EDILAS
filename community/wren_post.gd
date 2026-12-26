extends RefCounted
## The bird carries a question to a neighbour. There is no deadline for the
## answer and a long trip away never creates a backlog of missed errands.
const State = preload("res://core/state.gd")
const KEY := "wren_post_v1"
const NEIGHBOURS := {
	"martha":{
		"name":"Martha", "where":"in Haven square",
		"why":"“Martha let me weigh my stones when I was new. Can we ask her who else just arrived?”",
		"note":"“A girl counted out three buttons for a loaf today. I took the blue one. Can your bird find her?”",
		"reply":"“Her name’s Nellie. She’s got a red button left. I told her to keep it.”"
	},
	"harold":{
		"name":"Harold", "where":"at the Rusty Tankard",
		"why":"“Harold saved me a chair before he knew my name. I want to know who sits there now.”",
		"note":"“A boy with a hole in his boot. He asks for the price of supper, then leaves before I can say.”",
		"reply":"“He came back. His name’s Finch. He wants to bring his sister.”"
	}
}
const SEASONS := [
	["Spring","“The ferry’s in early. Can we get there before the passengers scatter?”"],
	["Summer","“There’s a new tent under the alder. I counted two shadows.”"],
	["Autumn","“The last picker sleeps in the orchard. We should leave a light on.”"],
	["Winter","“Somebody swept our step. Their footmarks go all the way to the gate.”"]
]

static func _season(day: int) -> int:
	return floori(float(day-1)/7.0)

static func eligible(s: State, d: Dictionary) -> bool:
	return d.joined>0 and s.day>d.joined and s.hp>0

static func read(s: State, d: Dictionary) -> Dictionary:
	var raw: Variant = s.flags.get(KEY)
	if raw is not Dictionary or raw.size()!=7:
		return {}
	for key: String in ["joined","made","sent","answered","shared"]:
		if raw.get(key) is not int or raw[key]<0 or raw[key]>s.day:
			return {}
	if raw.joined==0 or raw.joined!=d.joined or raw.made<=raw.joined:
		return {}
	if raw.get("wing") not in ["wood","cloth"] or raw.get("tradition") not in ["","table","parcel"]:
		return {}
	if raw.sent and raw.sent<raw.made:
		return {}
	if raw.answered and (not raw.sent or raw.answered<=raw.sent):
		return {}
	if (raw.answered==0)!=(raw.tradition=="") or (raw.shared and (not raw.answered or _season(raw.shared)<=_season(raw.answered))):
		return {}
	return raw

static func recipient(s: State,d: Dictionary) -> String:
	# Persist the address through the seed and adoption date. Later changes
	# to Wren's studies, the garden or the household cannot redirect a letter.
	return "harold" if (s.seed_value+d.joined)%2 else "martha"

static func _near(s: State, who: String) -> bool:
	return s.near(who) and ((who=="harold" and s.mode=="room" and s.place=="tavern") or (who=="martha" and s.mode=="field" and s.region==0))

static func add_topic(s: State,who: String,rows: Array) -> void:
	if who not in NEIGHBOURS or not s.flags.has(KEY):
		return
	var d: Variant=s.flags.get("household_v1")
	if d is not Dictionary or d.get("joined") is not int or not eligible(s,d):
		return
	var r:=read(s,d)
	if r and not r.sent and who==recipient(s,d) and _near(s,who):
		rows.push_front(s.row("go:family:bird","Wren’s letter","Open the little brass clasp.","journal"))

static func stage(s: State, d: Dictionary, r: Dictionary) -> String:
	if r.is_empty():
		return "repair" if s.flags.has(KEY) else "make"
	if not r.sent:return "deliver"
	if r.sent==s.day:return "wait"
	if not r.answered:return "answer"
	if _season(s.day)>_season(maxi(r.shared,r.answered)):return "share"
	return "memory"

static func entry(s: State,d: Dictionary) -> Dictionary:
	var r:=read(s,d)
	var title:="Wren’s clockwork bird"
	var detail:="A loose spring and a question"
	match stage(s,d,r):
		"deliver":detail="Take the letter to "+str(NEIGHBOURS[recipient(s,d)].name)
		"wait":detail="Come home tomorrow"
		"answer":detail="A reply waits by the fire"
		"share":detail="Wren found a new arrival"
		"memory":detail="Our spare chair" if r.tradition=="table" else "Our travelling parcels"
		"repair":detail="Letter unavailable"
	return s.row("page:bird",title,detail,"book")

static func _id(s: State,d: Dictionary,verb: String) -> String:
	return "wings:%s:%d:%d:%d"%[verb,s.day,d.joined,s.seed_value]

static func panel(s: State,d: Dictionary,home: bool) -> Dictionary:
	var rows: Array=[]
	var r:=read(s,d)
	var place:=recipient(s,d)
	var n: Dictionary=NEIGHBOURS[place]
	var body:="Meet Wren at the farmhouse."
	var title:="Wren’s bird"
	if eligible(s,d):
		match stage(s,d,r):
			"repair":
				body="The ink has run. Wren’s letter can’t be read."
			"make":
				if home:
					body="Wren fits a spring around a tiny blue stone. “That’s its heart. What should we make the wings from?”"
					rows.append(s.row(_id(s,d,"wood"),"Carve cedar feathers","1 wood   ·   Amber wings","wood"))
					rows.append(s.row(_id(s,d,"cloth"),"Stretch a pair of sails","1 cloth   ·   Blue wings","cloth"))
			"deliver":
				if _near(s,place):
					title=str(n.name)
					body="A letter in Wren’s hand. “Is there anyone new who hasn’t found their way home?”"
					rows.append(s.row(_id(s,d,"deliver"),"Hand over the note","+10 friendship with "+str(n.name),"heart"))
				else:
					body=str(n.why)+"\nFind %s %s."%[n.name,n.where]
			"wait":
				body="%s folds a reply. %s\nVisit Wren tomorrow."%[n.name,n.note]
			"answer":
				if home:
					body=str(n.reply)+"\n“Can we do this every season?”"
					rows.append(s.row(_id(s,d,"table"),"Set an extra place","+3 tavern renown   ·   Cook for newcomers","stew"))
					rows.append(s.row(_id(s,d,"parcel"),"Send food down the road","+15 exploration XP   ·   Pack a parcel","bag"))
			"share":
				if home:
					var season: Array=SEASONS[_season(s.day)%4]
					title="%s post"%season[0]
					body=str(season[1])
					if r.tradition=="table":
						rows.append(s.row(_id(s,d,"share"),"Make room at the table","1 carrot   ·   +1 tavern renown","carrot"))
					else:
						rows.append(s.row(_id(s,d,"share"),"Wrap berries for the road","1 berry   ·   +10 exploration XP","berry"))
			"memory":
				body="Wren left the small chair by the door. Someone’s already hung a coat on it." if r.tradition=="table" else "A paper parcel is missing. In its place, a blue stone just like Wren’s."
				if d.life=="cook":
					body+="\nThe baker stamps a tiny bird on every loaf."
				elif d.life=="cartographer":
					body+="\nWren marks each open door with a wing."
				elif d.legacy=="album":
					body+="\nA paper feather holds the page."
				body+="\nReturn next season."
	rows.append(s.row("back","Return"))
	return {"title":title,"body":body,"rows":rows}

static func act(s: State,d: Dictionary,home: bool,id: String,reward: Callable) -> String:
	if not eligible(s,d) or not panel(s,d,home).rows.any(func(row: Dictionary)->bool:return row.id==id):
		return ""
	var r:=read(s,d).duplicate()
	var verb:=id.get_slice(":",1)
	match verb:
		"wood","cloth":
			if not s.trade({verb:1},{}):
				s.notify("Bring one "+verb+" for the wings.")
				return ""
			r={"joined":d.joined,"made":s.day,"sent":0,"answered":0,"shared":0,"wing":verb,"tradition":""}
		"deliver":
			r.sent=s.day
			reward.call(s,recipient(s,d),10)
		"table","parcel":
			r.tradition=verb
			r.answered=s.day
			if verb=="table":s.social.inn.rep+=3
			else:s.award("exploration",15)
		"share":
			var food: String="carrot" if r.tradition=="table" else "berry"
			if not s.trade({food:1},{}):
				s.notify("Bring one "+food+". Wren can wait.")
				return ""
			r.shared=s.day
			if r.tradition=="table":s.social.inn.rep+=1
			else:s.award("exploration",10)
		_:return ""
	s.flags[KEY]=r
	s.sound("quest")
	return "page:bird"

static func dawn(s: State,d: Dictionary) -> void:
	if not eligible(s,d):return
	var r:=read(s,d)
	if not r and d.joined==s.day-1:
		s.notify("Wren needs wings for a clockwork bird. Visit the farmhouse.")
	elif r and r.sent==s.day-1:
		s.notify("Wren brought a letter to the hearth.")
