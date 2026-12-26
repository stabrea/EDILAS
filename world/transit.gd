extends RefCounted
## The passenger, the fare and the moving cars share the saved world clock.
## All positions are in the Skyline concourse, including the inside of the car.
const State=preload("res://core/state.gd")
const RIDE:="skyline_trip"
const CAB:="sky_cab"
const DEST:={"east":Vector2(4,-1),"west":Vector2(-4,-1),"central":Vector2(0,-2)}
const STOPS:={"rail_west":-5,"rail_central":-1,"rail_east":3}
const NAMES:={"rail_west":"Vale’s lab","rail_central":"Skyline transit","rail_east":"Brass Bun"}
const SECONDS:=2.5
const DECK:=1.42+.11*1.76
const LANDING:=-5.16
const BOTTOM:=-3.36
const OPEN:=.44
const SHUT:=.56

static func supper(s:State)->int:
	var stage:Variant=s.flags.get("skyline_supper",0)
	return stage if stage is int and stage in [1,2] else 0

static func fare(s:State)->int:
	if supper(s)==2 or s.flags.get("crossing_tram",0)==s.day:return 0
	return 1 if s.flags.get("skyline_power","")=="rail" else 2

static func _rail_x(cab:Dictionary,now:float)->float:
	var span:=absf(cab.x-cab.to)
	if span<.001:return cab.to
	return lerpf(cab.x,cab.to,smoothstep(SHUT,SHUT+_seconds(span),now-cab.at))

static func _seconds(span:float)->float:
	return 1.45+span*.28

static func _left(cab:Dictionary,now:float)->float:
	return SHUT+_seconds(absf(cab.x-cab.to))+OPEN-(now-cab.at)

static func gap(s:State)->float:
	var cab:Dictionary=s.flags.get(CAB,{})
	if cab.is_empty():return 0.
	var t:float=s.elapsed-cab.at
	if t<SHUT:return 1.-smoothstep(0,SHUT,t)
	return 1.-smoothstep(0.,OPEN,_left(cab,s.elapsed))

static func moving(s:State)->bool:
	if s.flags.has(RIDE):return true
	var cab:Dictionary=s.flags.get(CAB,{})
	return not cab.is_empty() and cab.ride and _left(cab,s.elapsed)>0.

static func train_x(s:State)->float:
	if s.flags.has(CAB):return _rail_x(s.flags[CAB],s.elapsed)+1.81
	var phase:=fposmod((0. if s.flags.get("reduced",false) else s.elapsed)+8.,16.)-8.
	var run:=maxf(0.,absf(phase)-1.75)
	return .81+signf(phase)*run*run*.85

static func height(s:State)->float:
	if s.mode!="room" or s.place!="skyline":return 0.
	if s.flags.has(RIDE):return pose(s,s.flags.get("reduced",false)).y
	if s.pos.y<=LANDING:return DECK
	var x:=roundi(s.pos.x)
	if x not in [-5,-1,3] or s.pos.y>=BOTTOM:return 0.
	return DECK*clampf((BOTTOM-s.pos.y)/(BOTTOM-LANDING),0.,1.)

static func _stop(x:float)->bool:
	return x==-1. or x==-5. or x==3.

static func _glide_position(trip:Dictionary,elapsed:float)->Vector2:
	var u:=smoothstep(.095,.905,(elapsed-trip.at)/SECONDS)
	var point:Vector2=trip.start.lerp(trip.end,u)
	point.y+=4.*u*(1.-u)*1.36
	return point

static func valid(data:Dictionary)->bool:
	var flags:Dictionary=data.flags
	if not flags.has(CAB) and not flags.has(RIDE):return true
	if flags.has(RIDE):
		var t:Variant=flags[RIDE]
		if data.mode!="room" or data.place!="skyline" or not t is Dictionary or t.size()!=3:return false
		if t.get("start") is not Vector2 or t.get("end") is not Vector2 or t.get("at") is not float:return false
		if t.end not in DEST.values() or t.at>data.elapsed or t.at<0. or t.at+SECONDS+.001<data.elapsed:return false
		if not t.start.is_finite() or t.start.y< -4.5 or t.start.y>1. or absf(t.start.x)>6.5:return false
		if not _glide_position(t,data.elapsed).is_equal_approx(data.pos):return false
	if not flags.has(CAB):return true
	var c:Variant=flags[CAB]
	if not c is Dictionary or c.size()!=5 or c.get("ride") is not bool:return false
	for key in ["x","to","at","seat"]:
		if c.get(key) is not float or not is_finite(c[key]):return false
	if c.at>data.elapsed or c.at<0. or not _stop(c.to) or absf(c.x)>38. or absf(c.seat)>1.30:return false
	if c.ride:
		if flags.has(RIDE) or not _stop(c.x) or data.mode!="room" or data.place!="skyline":return false
		if data.pos.y> -5.6 or data.pos.y< -6.3:return false
		if absf(data.pos.x-_rail_x(c,data.elapsed)-c.seat)>.001:return false
	return true

# The row behind the sliding doors is a moving floor. Until the train has
# stopped and the door is clear, players can wait safely on the final tread.
static func blocked(s:State,p:Vector2i)->bool:
	# The brass handrails bound the narrow lane from the first tread
	# onward. A sideways step across the other side of a rail used to
	# raise or drop the player by nearly a metre. Existing saves wedged
	# across a rail can still step out towards the concourse.
	if p.y==-4 and s.pos.y<BOTTOM and s.pos.y>LANDING:
		var lane:=roundf(s.pos.x)
		if absf(lane-s.pos.x)<=.275:
			return _stop(float(p.x))!=_stop(lane)
	if p.y!=-6:return false
	var cab:Dictionary=s.flags.get(CAB,{})
	if cab.is_empty():return true
	if cab.ride:return absf(p.x-_rail_x(cab,s.elapsed))>1.50
	return _left(cab,s.elapsed)>0. or absf(p.x-cab.to)>1.

static func advance(s:State,_delta:float)->bool:
	if s.mode!="room" or s.place!="skyline":return false
	if s.flags.has(RIDE):
		var trip:Dictionary=s.flags[RIDE]
		s.pos=_glide_position(trip,s.elapsed)
		if s.elapsed>=trip.at+SECONDS:
			s.pos=trip.end
			s.flags.erase(RIDE)
		return true
	var cab:Dictionary=s.flags.get(CAB,{})
	if not cab.is_empty() and cab.ride:
		s.pos.x=_rail_x(cab,s.elapsed)+cab.seat
		if _left(cab,s.elapsed)<=0.:
			cab.ride=false
			s.notify("Doors open. Walk down the brass steps.")
		return true
	# A runner on the stair calls the next train. Keep the previous position
	# as the new departure point even when changing stairs mid-approach.
	if s.pos.y<=BOTTOM and s.pos.y> -5.5:
		var x:=roundf(s.pos.x)
		if _stop(x) and absf(s.pos.x-x)<.48 and (cab.is_empty() or cab.to!=x):
			var start:=train_x(s)-1.81
			s.flags[CAB]={"x":start,"to":x,"at":s.elapsed,"ride":false,"seat":0.}
			s.notify("Tram called. Walk through the open doors.")
	return false

static func applies(s:State,id:String)->bool:
	if moving(s):return false
	if STOPS.has(id):
		return s.pos.y< -5.6 and s.flags.has(CAB) and s.flags[CAB].to==STOPS[id] and gap(s)>.99
	return s.pos.y>=-4.45

static func append(s:State,rows:Array[Dictionary],station:String,prefix:String)->void:
	var amount:=fare(s)
	var label:="Free pass" if amount==0 else "%dg"%amount
	var stage:=supper(s)
	if STOPS.has(station):
		for target:String in STOPS:
			if target!=station:
				rows.append(s.row(prefix+target,"Ride to "+NAMES[target],label,"waystone"))
	elif station=="tram":
		if stage==1:rows.append(s.row(prefix+"deliver","Hand over the supper tin","Piri’s mother is on the last tram.","heart"))
		rows.append(s.row(prefix+"west","Glide to Vale’s lab",label,"waystone"))
		rows.append(s.row(prefix+"east","Glide to Brass Bun",label,"waystone"))
	elif station=="diner":
		if stage==0:
			rows.append(s.row(prefix+"pack","Pack Piri’s supper tin","One apple for the conductor at the tram.","apple"))
		rows.append(s.row(prefix+"central","Glide to the tram",label,"waystone"))

static func select(s:State,verb:String)->String:
	if s.mode!="room" or s.place!="skyline" or moving(s):return ""
	if verb=="pack":
		if not s.trade({"apple":1},{}):
			s.notify("Bring one apple to Brass Bun.")
			return ""
		s.flags.skyline_supper=1
		s.notify("Piri packs two buns. Bring the tin to the tram.")
		s.sound("pick")
	elif verb=="deliver":
		s.flags.skyline_supper=2
		s.notify("“Tell Piri I kept her seat.”   ·   Free rides")
		s.sound("quest")
	elif DEST.has(verb) or STOPS.has(verb):
		var cab:Dictionary=s.flags.get(CAB,{})
		var rail:=STOPS.has(verb)
		if rail:
			if cab.is_empty() or s.pos.y>=-5.6 or absf(s.pos.x-cab.to)>1.3 or STOPS[verb]==cab.to or _left(cab,s.elapsed)>0.:return ""
		elif s.pos.y< -4.45 or s.blocked(Vector2i(DEST[verb])):return ""
		var cost:=fare(s)
		if cost>0 and not s.trade({},{},-cost):
			s.notify("The fare is %d gold. Conduct a shift to ride free."%cost)
			return ""
		if rail:
			s.flags[CAB]={"x":cab.to,"to":float(STOPS[verb]),"at":s.elapsed,"ride":true,"seat":s.pos.x-cab.to}
			s.facing=Vector2.DOWN
		else:
			s.flags[RIDE]={"at":s.elapsed,"start":s.pos,"end":DEST[verb]}
			s.facing=s.pos.direction_to(DEST[verb])
		s.battle.roll=0.
		s.sound("travel")
		var title:String=NAMES[verb] if rail else {"east":"Brass Bun","west":"Vale’s lab","central":"Skyline transit"}[verb]
		s.notify(title+("   ·   −%dg"%cost if cost else "   ·   Pass"))
	else:return ""
	return "close"

static func pose(s:State,reduced:bool)->Vector3:
	if not s.flags.has(RIDE):return Vector3.INF
	var trip:Dictionary=s.flags[RIDE]
	var t:float=clampf((s.elapsed-trip.at)/SECONDS,0.,1.)
	var u:=smoothstep(.095,.905,t)
	var rise:=.38*(smoothstep(0,.15,t)-smoothstep(.85,1.,t))
	return Vector3(s.pos.x,rise+(.0 if reduced else 2.16*u*(1.-u)),s.pos.y)
