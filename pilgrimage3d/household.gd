extends RefCounted
## Family members use the room's normal character pool and do not add combat
## anchors or collision. The escort remains the only copy of a companion.
const State = preload("res://core/state.gd")
const Family = preload("res://community/household.gd")
const Story = preload("res://community/hearth_evenings.gd")
const Clockbird = preload("res://pilgrimage3d/wren_bird.gd")
const Lantern = preload("res://pilgrimage3d/hearth_lantern.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")

static func draw(s: State,clock: float,still: bool,person: Callable,bodies: Dictionary,panel_dt: float=0.0,evening:bool=false) -> void:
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
		var partner:=_guest(s,person,bodies,"kin_partner",spouse,Vector2(1.90,-1.03),t,still,duty,1.0,panel_dt)
		var body:Dictionary=bodies.get("kin_partner",{})
		var lamp:Lantern=body.get("lamp")
		var scene:=""
		if evening and partner and s.hp>0:
			var pair:=Story._read(s,spouse)
			if pair.visit!=s.day and not Story._invited(s,pair) and Story._years(s,pair)<=pair.year:
				scene=Story.Light.stage(s,pair)
				if scene=="remember":scene=Story.Light.read(s,pair).path
		if scene!="":
			if not lamp:
				lamp=Lantern.new(spouse)
				partner.add_child(lamp)
				body.lamp=lamp
			lamp.play(partner,scene,still,panel_dt)
		elif lamp:lamp.hide()
		if evening and partner and scene=="":
			# The conversation faces the viewer. Glance at the token, then
			# open a palm toward the viewer. No elapsed world time is spent.
			var moment:=float(bodies.kin_partner.get("family_time",0.0))
			var glance:=0.0 if still else smoothstep(.45,.99,cos(moment*1.5+2.3))
			var lift:=0.75 if still else smoothstep(-.9,.91,sin(1.84*moment))
			partner.occupation("",0,true)
			partner.rotation.y=.63-.21*glance
			partner._head.rotation=Vector3(-.23+.49*glance,-.10+.18*lift,.06-.07*lift)
			partner._reach(Vector3(.27+.085*lift,-.19+.27*lift,.224+.18*lift))
			partner._reach(Vector3(-.276,-.231,.116+.12*glance),-1)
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
			var body: Dictionary=bodies.kin_wren
			var bird: Clockbird=body.get("bird")
			var post:=Family.Post.read(s,d)
			if post and panel_dt>0.0 and not evening:
				if not bird or bird.kind!=post.wing:
					if bird:bird.queue_free()
					bird=Clockbird.new(post.wing)
					child.add_child(bird)
					body.bird=bird
				bird.play(child,panel_dt,still,not post.sent or post.sent<s.day and not post.answered)
			elif bird:
				bird.hide()
				bird.time=0.0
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
