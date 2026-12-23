extends RefCounted
## A fare and its arrival are one checkpoint. The last few metres play out
## in the renderer only, so a resume cannot buy a second ticket or strand us.
const State = preload("res://core/state.gd")
const RIDE := &"skyline_trip"
const DEST := {"east":Vector2(4,-1),"west":Vector2(-4,-1),"central":Vector2(0,-2)}
const SECONDS := 2.5

static func supper(s: State) -> int:
	var stage: Variant = s.flags.get("skyline_supper",0)
	return stage if stage is int and stage in [1,2] else 0

static func fare(s: State) -> int:
	if supper(s)==2 or s.flags.get("crossing_tram",0)==s.day: return 0
	return 1 if s.flags.get("skyline_power","")=="rail" else 2

static func append(s: State, rows: Array[Dictionary], station: String, prefix: String) -> void:
	var amount := fare(s)
	var label := "Free pass" if amount==0 else "%dg"%amount
	var stage := supper(s)
	if station=="tram":
		if stage==1:
			rows.append(s.row(prefix+"deliver","Hand over the supper tin","Piri’s mother is on the last tram.","heart"))
		rows.append(s.row(prefix+"west","Glide to Vale’s lab",label,"waystone"))
		rows.append(s.row(prefix+"east","Glide to Brass Bun",label,"waystone"))
	elif station=="diner":
		if stage==0:
			rows.append(s.row(prefix+"pack","Pack Piri’s supper tin","One apple for the conductor at the tram.","apple"))
		rows.append(s.row(prefix+"central","Glide to the tram",label,"waystone"))

# Commands have already passed Crossings' station, day and visible-row checks.
static func select(s: State, verb: String) -> String:
	if verb=="pack":
		if not s.trade({"apple":1},{}):
			s.notify("Bring one apple to Brass Bun.")
			return ""
		s.flags.skyline_supper=1
		s.notify("Piri packs two buns. Bring the tin to the tram.")
		s.sound("pick")
	elif verb=="deliver":
		s.flags.skyline_supper=2
		s.notify("“Tell Piri I kept her seat.”   ·   Free glidecar rides")
		s.sound("quest")
	elif DEST.has(verb):
		var to: Vector2 = DEST[verb]
		var cost := fare(s)
		if s.blocked(Vector2i(to)):return ""
		if cost>0 and not s.trade({},{},-cost):
			s.notify("The fare is %d gold. Conduct a shift to ride free."%cost)
			return ""
		s.set_meta(RIDE,{"at":s.elapsed,"start":s.pos,"end":to})
		s.pos=to
		s.facing=Vector2.UP
		s.sound("travel")
		s.notify({"east":"Brass Bun","west":"Vale’s lab","central":"Skyline transit"}[verb]+("   ·   −%dg"%cost if cost else "   ·   Pass"))
	else:return ""
	return "close"

static func pose(s: State, reduced: bool) -> Vector3:
	if not s.has_meta(RIDE):return Vector3.INF
	var trip:Dictionary=s.get_meta(RIDE)
	var t:float=(s.elapsed-trip.at)/SECONDS
	if s.mode!="room" or s.place!="skyline" or s.pos!=trip.end or reduced or t<0 or t>=1 or s.battle.get("swing",0)>0 or s.battle.get("roll",0)>0:
		s.remove_meta(RIDE)
		return Vector3.INF
	var u:=smoothstep(.095,.905,t)
	var point:Vector2=trip.start.lerp(trip.end,u)
	var arc:=4.0*u*(1.0-u)
	point.y+=arc*1.36
	return Vector3(point.x,.38*(smoothstep(0,.15,t)-smoothstep(.85,1,t))+.54*arc,point.y)
