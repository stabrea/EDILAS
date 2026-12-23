extends RefCounted
## The paddock is a household, separate from combat companions and coops.
## One token per action and one ration per animal per day. Going away pauses
## trust and growth. It never deletes an animal or raids the pantry.
const State = preload("res://core/state.gd")
const Swimming = preload("res://journey/swimming.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const YARD := Vector2i(0,5)
const KEY := "valeharts"
const NAMES := ["Copper","Rill","Bracken"]
const RIDE := 1.35
const MAX_TRUST := 6
const GROWTH := 3

static func near_yard(s: State) -> bool:
	return s.mode=="field" and s.region==0 and s.pos.distance_squared_to(Vector2(YARD))<=2.1*2.1

static func _new() -> Dictionary:
	return {"rev":0,"count":0,"chosen":0,"out":false,"ride":false,"due":0,"growth":0,"grown_at":0,
		"trust":[0,0,0],"fed":[0,0,0],"groomed":[0,0,0]}

static func herd(s: State) -> Dictionary:
	var raw: Variant = s.flags.get(KEY)
	if raw is not Dictionary: return {}
	for k: String in ["rev","count","chosen","due","growth","grown_at"]:
		if raw.get(k) is not int or raw[k]<0 or raw[k]>2147483646: return {}
	if raw.count<1 or raw.count>3 or raw.chosen>=raw.count or raw.growth>GROWTH: return {}
	if raw.get("out") is not bool or raw.get("ride") is not bool: return {}
	for k: String in ["trust","fed","groomed"]:
		var arr: Variant = raw.get(k)
		if arr is not Array or arr.size()!=3: return {}
		for v: Variant in arr:
			if v is not int or v<0 or v>(MAX_TRUST if k=="trust" else 2147483646): return {}
	return raw

static func adult(h: Dictionary, i: int) -> bool:
	return i<2 or h.growth>=GROWTH

static func calm(s: State) -> bool:
	return s.mode=="field" and s.hp>0 and not s.battle.get("aggro",false) and not Swimming.active(s)

static func riding(s: State, h: Dictionary) -> bool:
	if h.is_empty() or not h.out or not h.ride or not adult(h,h.chosen) or h.trust[h.chosen]<2: return false
	if not calm(s) or s.battle.get("guard",false) or Nutrition.eat_phase(s)>=0.0: return false
	for key: String in ["swing","hurt","windup","roll","recover"]:
		if float(s.battle.get(key,0))>0.0: return false
	return not s.has_meta(&"timber_action")

static func pace(s: State) -> float:
	if not s.flags.has(KEY) or s.mode!="field": return 1.0
	return RIDE if riding(s,herd(s)) else 1.0

static func day(s: State) -> void:
	var h := herd(s)
	if h.is_empty(): return
	if h.count==2 and h.due>0 and s.day>=h.due:
		h.count = 3
		h.due = 0
		h.grown_at = s.day
		h.rev += 1
		s.notify("Bracken is here! Meet the new calf at Penny’s paddock.")
	elif h.count==3 and h.growth<GROWTH and h.grown_at<s.day and h.fed[2]>=h.grown_at and h.fed[2]<s.day:
		h.growth += 1
		h.grown_at = s.day
		h.rev += 1
		if h.growth==GROWTH: s.notify("Bracken is grown and ready for the road.")

static func _ration(s: State) -> String:
	for kind: String in ["berry","carrot","apple"]:
		if s.count(kind)>0: return kind
	return ""

static func _row(s: State,h: Dictionary,verb: String,label: String,detail := "",icon := "heart") -> Dictionary:
	return s.row("herd:%d:%d:%s"%[h.rev,s.day,verb],label,detail,icon)

static func _description(h: Dictionary,i: int) -> String:
	if not adult(h,i): return "Calf  ·  %d/%d nourished nights"%[h.growth,GROWTH]
	return "Trust %d/%d"%[h.trust[i],MAX_TRUST]

static func _can_breed(s: State,h: Dictionary) -> bool:
	return h.count==2 and h.due==0 and h.trust[0]>=2 and h.trust[1]>=2 and h.fed[0]==s.day and h.fed[1]==s.day

func panel(s: State, _page: String) -> Dictionary:
	var h := herd(s)
	var yard := near_yard(s)
	var rows: Array[Dictionary] = []
	var title := "Penny’s paddock"
	var info := "Find the antlered valehart south of Haven’s common fire."
	if h.is_empty():
		if yard:
			info = "Copper nudges your sleeve. One torn blanket, two warm ears."
			rows.append(_row(s,_new(),"adopt","Take Copper in","Offer a home. He’ll follow you outside.","heart"))
	else:
		var i: int = h.chosen
		title = NAMES[i]
		var here: bool = yard or (h.out and calm(s))
		var traveling := "Resting at home"
		if h.out: traveling = "In the saddle" if riding(s,h) else ("Following" if calm(s) else "Waiting for safety")
		info = _description(h,i)+"  ·  "+traveling
		if h.due: info += "\nA calf is due at dawn."
		if here and calm(s):
			if h.groomed[i]!=s.day:
				rows.append(_row(s,h,"groom","Brush "+title,"Gain trust once a day."))
			if h.fed[i]!=s.day:
				var food := _ration(s)
				rows.append(_row(s,h,"feed","Feed "+title,"One "+food+"  ·  Gain trust" if food else "Bring berries, an apple or a carrot.",food if food else "berry"))
			if not h.ride and adult(h,i) and h.trust[i]>=2:
				rows.append(_row(s,h,"ride","Ride "+title,"35% faster outdoors. Dismounts for water and danger.","lightning"))
			if not h.out:
				rows.append(_row(s,h,"follow","Travel together","Leaves your companion slot free."))
		if h.ride: rows.append(_row(s,h,"walk","Dismount","Travel side by side."))
		if h.out: rows.append(_row(s,h,"home","Return to the paddock","Penny will keep watch.","town"))
		if yard and calm(s):
			if h.count==1 and h.trust[0]>=2:
				rows.append(_row(s,h,"pair","Adopt Rill","20 gold for a second stall.","gold"))
			elif h.count==2 and h.due==0:
				info += "\nFeed both today and reach trust 2 each to raise a calf."
				if _can_breed(s,h):
					rows.append(_row(s,h,"breed","Prepare a nest","Two herbs. Meet their calf at dawn.","herb"))
			for other in h.count:
				if other!=i: rows.append(_row(s,h,str(other),"Visit "+NAMES[other],_description(h,other)))
		elif not here: info += "\nReturn to the path or Penny’s paddock."
	rows.append(s.row("close","Return","","return"))
	return {"title":title,"body":info,"rows":rows}

func act(s: State, id: String) -> String:
	var h := herd(s)
	if h.is_empty():
		if s.flags.has(KEY): return ""
		h = _new()
	var prefix := "herd:%d:%d:"%[h.rev,s.day]
	if not id.begins_with(prefix): return ""
	var verb := id.trim_prefix(prefix)
	var yard := near_yard(s)
	var i: int = h.chosen
	if h.count==0 and verb!="adopt": return ""
	if verb not in ["home","walk"] and (not calm(s) or (not yard and not h.out)): return ""
	var result := ""
	var given := ""
	match verb:
		"adopt":
			if not yard or h.count!=0: return ""
			h.count = 1
			h.out = true
			s.notify("Copper follows you. Brush and feed him to ride.")
		"groom":
			if h.groomed[i]==s.day: return ""
			h.groomed[i] = s.day
			h.trust[i] = mini(MAX_TRUST,h.trust[i]+1)
			s.notify(NAMES[i]+" leans into the brush.")
		"feed":
			var ration := _ration(s)
			if h.fed[i]==s.day: return ""
			if ration.is_empty() or not s.trade({ration:1},{}):
				s.notify("Bring a berry, apple or carrot.")
				return ""
			given = ration
			h.fed[i] = s.day
			h.trust[i] = mini(MAX_TRUST,h.trust[i]+1)
			s.notify(NAMES[i]+" takes the "+ration+" gently.")
		"ride":
			if h.ride or not adult(h,i) or h.trust[i]<2: return ""
			h.out = true
			h.ride = true
			result = "close"
		"walk","follow","home":
			if verb=="follow" and (not yard or h.out): return ""
			if verb=="walk" and not h.ride: return ""
			if verb=="home" and not h.out: return ""
			h.out = verb!="home"
			h.ride = false
			result = "close"
		"pair":
			if not yard or h.count!=1 or h.trust[0]<2: return ""
			if not s.trade({}, {},-20):
				s.notify("A second stall costs 20 gold.")
				return ""
			h.count = 2
			h.chosen = 1
			h.out = false
			h.ride = false
		"breed":
			if not yard or not _can_breed(s,h): return ""
			if not s.trade({"herb":2},{}):
				s.notify("Bring two herbs for the nest.")
				return ""
			h.due = s.day+1
		"0","1","2":
			if not yard or int(verb)>=h.count or int(verb)==i: return ""
			h.chosen = int(verb)
			h.out = false
			h.ride = false
		_: return ""
	h.rev += 1
	s.flags[KEY]=h
	s.set_meta(&"valehart_care",[s.elapsed,verb,h.rev,given])
	s.sound("pick")
	return result
