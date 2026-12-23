extends RefCounted
## Family members use the room's normal character pool and do not add combat
## anchors or collision. The escort remains the only copy of a companion.
const State = preload("res://core/state.gd")
const Family = preload("res://community/household.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")

static func draw(s: State,clock: float,still: bool,person: Callable,bodies: Dictionary,panel_dt: float=0.0) -> void:
	if not Family.at_home(s):
		return
	var spouse := Family.partner(s)
	if spouse.is_empty() and not s.flags.has(Family.KEY):
		return
	var d := Family.record(s)
	var friend := Family.best_friend(s,d)
	var age := Family.child_age(s,d)
	var year := Family.age(s)
	var t := 0.0 if still else clock
	var escort := preload("res://community/party.gd").second_id(s)
	if spouse and spouse!=s.companion and spouse!=escort:
		var duty := "ledger" if s.minute>=1080 or s.minute<360 else "flowers" if spouse=="lily" else "polish"
		_guest(s,person,bodies,"kin_partner",spouse,Vector2(1.90,-1.03),t,still,duty,1.0,panel_dt)
	if age>0:
		# Wren grows a little at a time. The head is a larger proportion in
		# childhood, and the clothes and hand props scale with the rig.
		var seasons := floori(float(s.day-d.joined)/7.0)
		var growth := minf(1.0,seasons/40.0)
		var duty := "ledger"
		if d.life=="cook":
			duty="polish"
		elif d.life=="" and d.memory!="":
			duty="lamp" if d.memory=="lamp" else "flowers"
		var child := _guest(s,person,bodies,"kin_wren","worker2",Vector2(0.59,-0.90),t+0.33,still,duty,lerpf(0.66,0.97,growth),panel_dt)
		if child:
			child._head.scale=Vector3.ONE*lerpf(1.18,1.0,growth)
	var birthday := s.day>1 and (s.day-1)%Family.YEAR==0
	if age>Family.WREN_AGE and (s.day-d.joined)%Family.YEAR==0:
		birthday=true
	if friend and friend!=s.companion and friend!=escort and (birthday or d.last==s.day or s.day%7==0):
		_guest(s,person,bodies,"kin_friend",friend,Vector2(-1.35,-1.35),t+0.72,still,"ledger" if year>=60 else "market",1.0,panel_dt)

static func _guest(s: State,person: Callable,bodies: Dictionary,key: String,id: String,p: Vector2,t: float,still: bool,duty: String,scale_factor: float,panel_dt: float) -> Figure:
	person.call(s,key,id,p,"home")
	if not bodies.has(key):
		return null
	var body: Dictionary=bodies[key]
	var actor: Figure=body.actor
	actor.scale=Vector3.ONE*scale_factor
	var facing := Vector2(0.40,1.0) if key!="kin_partner" else Vector2(-0.32,1.0)
	if s.pos.distance_to(body.pos)<1.85:
		facing=body.pos.direction_to(s.pos)
	actor.rotation.y=atan2(facing.x,facing.y)
	# A paused menu can animate the tool without advancing simulation,
	# hunger, birthdays or any other saved clock.
	if not still:
		body.family_time = fposmod(float(body.get("family_time",0.0))+clampf(panel_dt,0.0,0.1),TAU*100.0)
		t+=float(body.family_time)
	actor.occupation(duty,t,still)
	return actor
