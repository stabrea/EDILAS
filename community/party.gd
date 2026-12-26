extends RefCounted
## The original companion still handles attacks. A second friend supports
## the party without killing, granting XP or running another loot pass.
const State = preload("res://core/state.gd")
const Voices = preload("res://community/voices.gd")
const Space = preload("res://combat/space.gd")
const FX = preload("res://combat/effects.gd")
const Intent = preload("res://community/party_intent.gd")
const KEY := "party_support"
const MOTION := &"support_motion"
const ROLES := {
	"marcus":"Interrupts the next strike aimed at you",
	"lily":"Restores 12 stamina when you tire",
	"elena":"Treats 6 HP after a hit",
	"garrett":"Exposes the foe you face for two seconds",
	"eldric":"Slows a pursuer for two seconds"
}
const STEPS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]

static func _ready_friend(s: State,id: String) -> bool:
	return ROLES.has(id) and s.social.bonds.get(id,0)>=1000 and not Voices.resting(s,id)

static func _record(s: State) -> Dictionary:
	var data: Variant = s.flags.get(KEY)
	if data is Dictionary and data.get("rev") is int and data.rev>=0 and data.rev<2147483647 and data.get("mate") is String and data.get("lead") is String and data.get("ready") is float and is_finite(data.ready):
		return data
	return {"mate":"","lead":"","rev":0,"ready":0.0}

static func second_id(s: State) -> String:
	if s.companion.is_empty() or not s.flags.has(KEY):
		return ""
	var d:=_record(s)
	if d.lead!=s.companion or d.mate==s.companion or not _ready_friend(s,s.companion):
		return ""
	return d.mate if _ready_friend(s,d.mate) else ""

static func travelling(s: State,id: String) -> bool:
	return not id.is_empty() and (id==s.companion or id==second_id(s))

static func release(s: State) -> void:
	Intent.Scout.reset(s)
	if s.has_meta(&"support_post"):
		s.remove_meta(&"support_post")
	if s.has_meta(MOTION):
		s.remove_meta(MOTION)
	if not s.flags.has(KEY):
		return
	var d:=_record(s)
	if d.mate!="":
		d.mate=""
		d.lead=""
		d.rev+=1

func death(s: State) -> void:
	var id:=second_id(s)
	if id:
		s.social.injury[id]=s.day+1
		s.notify(id.capitalize()+" will rest in Haven until tomorrow.")
	release(s)

static func _haven(s: State) -> bool:
	if s.mode=="field":return s.region==0 and (s.pos.length_squared()<144.0 or preload("res://combat/sanctuary.gd").district(s,s.pos))
	return s.mode=="room" and s.region==0 and s.place in ["home","shop","tavern"]

func panel(s: State,_page: String) -> Dictionary:
	var rows: Array=[]
	var text: String
	var mate:=second_id(s)
	var d:=_record(s)
	var lead:=s.companion
	var suffix: String=":%s:%d:%d"%[lead,s.day,d.rev]
	if s.mode=="arena":
		text="Your friends wait outside duels."
	elif not _ready_friend(s,lead):
		text="First, ask a ten-heart friend to travel with you. Meet them in Haven."
		if lead:
			text="Your lead companion needs ten hearts and a clean bill of health."
		elif _haven(s):
			for id: String in ROLES:
				if _ready_friend(s,id) and s.near(id):
					rows.append(s.row("go:social:npc:"+id,"Speak to "+Voices.PEOPLE[id][0],"Choose Travel together.","heart"))
		rows.append(s.row("go:social:friends","See friendships","","heart"))
	elif mate:
		text="%s leads. %s travels beside you.\n%s. Eight seconds between assists."%[Voices.PEOPLE[lead][0],Voices.PEOPLE[mate][0],ROLES[mate]]
		rows.append(s.row("go:social:friend:"+mate,"About "+Voices.PEOPLE[mate][0],"Friendship and birthdays","heart"))
		rows.append(s.row("send:"+mate+suffix,"Send "+mate.capitalize()+" home","Your first companion stays.","door"))
	elif not _haven(s):
		text="Return to Haven with %s to invite a second friend."%Voices.PEOPLE[lead][0]
	else:
		text="Travel with "+lead.capitalize()+" and one other friend. Duels stay solo."
		for id: String in ROLES:
			if id!=lead and _ready_friend(s,id):
				rows.append(s.row("join:"+id+suffix,"Invite "+Voices.PEOPLE[id][0],ROLES[id],"heart"))
		if rows.is_empty():
			text+="\nYou need another rested friend with ten hearts."
			rows.append(s.row("go:social:friends","See friendships","","heart"))
	rows.append(s.row("back","Return"))
	return {"title":"Travel together","body":text,"portrait":mate,"rows":rows}

func act(s: State,id: String) -> String:
	if not id.begins_with("join:") and not id.begins_with("send:"):
		return ""
	if not panel(s,"friends").rows.any(func(row: Dictionary)->bool: return row.id==id):
		return ""
	var mate:=id.get_slice(":",1)
	if id.begins_with("send:"):
		release(s)
		s.notify(mate.capitalize()+" heads home.")
	else:
		var d:=_record(s)
		s.flags[KEY]={"mate":mate,"lead":s.companion,"rev":d.rev+1,"ready":maxf(d.ready,s.elapsed+1.0)}
		_move(s,0.0)
		s.notify(mate.capitalize()+" joins the journey.")
	s.sound("talk")
	return "page:friends"

static func _zone(s: State) -> String:
	return "%s/%s/%d/%d"%[s.mode,s.place,s.floor_no,s.cycle]

static func _stand(s: State) -> Vector2:
	# Prefer the opposite shoulder to the leading ally. Try a narrow
	# corridor before falling back to the exact player tile.
	var lead: Vector2=s.battle.get("companion",s.pos)
	var back:=s.pos.direction_to(lead)
	if back.is_zero_approx(): back=-s.facing.normalized()
	if back.is_zero_approx(): back=Vector2.UP
	for offset: Vector2 in [back.rotated(1.16),back.rotated(-1.16),-back,back*1.9]:
		var p:=s.pos+offset
		if Space.fits(s,p) and Space.visible(s,s.pos,p):
			return p
	return s.pos

# Bounded four-way search only when a direct sweep cannot clear a corner.
# Never mutate terrain or retain distant cells between room transitions.
static func _path(s: State,p: Vector2,dest: Vector2) -> Array[Vector2]:
	var origin:=Vector2i(p.round())
	var goal:=Vector2i(dest.round())
	var route: Array[Vector2]=[]
	var queue: Array[Vector2i]=[origin]
	var parent: Dictionary={origin:origin}
	var i:=0
	while i<queue.size() and i<192:
		var cell:=queue[i]
		i+=1
		if cell==goal:
			while cell!=origin:
				route.push_front(Vector2(cell))
				cell=parent[cell]
			return route
		for step: Vector2i in STEPS:
			var next:=cell+step
			if not parent.has(next) and not s.blocked(next):
				parent[next]=cell
				queue.append(next)
	return route

static func _move(s: State,dt: float) -> Dictionary:
	var m: Dictionary=s.get_meta(MOTION,{})
	if not Space.fits(s,s.pos):
		# Wait on the bank during a swim. Regroup once both feet are dry.
		if not m.is_empty():
			m.swam=true
		return {}
	var zone:=_zone(s)
	if m.is_empty() or m.zone!=zone or m.get("swam",false) or s.pos.distance_squared_to(m.p)>144.0 or not Space.fits(s,m.p):
		m={"zone":zone,"p":_stand(s),"walk":false,"route":[],"path_due":0.0,"gesture":0.0}
		s.set_meta(MOTION,m)
		return m
	var lead: Vector2=s.battle.get("companion",s.pos)
	var p: Vector2=m.p
	m.gesture=maxf(0,m.gesture-dt)
	m.walk=false
	var d:=s.pos.distance_squared_to(p)
	var post:=Intent.post(s,second_id(s),p,true)
	if post!=Vector2.INF and Space.visible(s,p,post):
		m.route.clear()
		m.p=Space.move_safe(s,p,(post-p).limit_length(4.6*minf(dt,0.15)))
		m.walk=p.distance_squared_to(m.p)>0.000001
		return m
	if d>=0.65 and d<=2.7 and p.distance_squared_to(lead)>0.59 and Space.visible(s,p,s.pos):
		m.route.clear()
		return m
	var aim:=s.pos if d>2.7 else _stand(s)
	if not m.route.is_empty() and p.distance_squared_to(m.route[0])<0.01:
		m.route.pop_front()
	var direct:=Space.visible(s,p,aim)
	if direct: m.route.clear()
	if not direct and m.route.is_empty() and s.elapsed>=m.path_due:
		m.route=_path(s,p,aim)
		m.path_due=s.elapsed+0.3
	if not m.route.is_empty():
		aim=m.route[0]
	var next:=Space.move_safe(s,p,(aim-p).limit_length(4.6*minf(dt,0.15)))
	if next.is_equal_approx(p) and s.elapsed>=m.path_due:
		m.route=_path(s,p,aim)
		m.path_due=s.elapsed+0.3
	m.p=next
	m.walk=p.distance_squared_to(next)>0.000001
	return m

func tick(s: State,dt: float) -> void:
	if dt<=0 or not is_finite(dt):return
	if s.companion.is_empty() and not s.flags.has(KEY) and not s.has_meta(Intent.Scout.MEMORY):return
	if s.mode=="arena" or s.hp<=0:
		Intent.Scout.reset(s)
		return
	var id:=second_id(s)
	Intent.Scout.tick(s,id)
	if id.is_empty():
		if s.has_meta(MOTION) or (s.flags.has(KEY) and _record(s).mate):release(s)
		return
	var m:=_move(s,dt)
	if m.is_empty() or s.mode=="room" or not s.battle.get("aggro",false):
		return
	var d:=_record(s)
	if s.elapsed<d.ready or s.pos.distance_squared_to(m.p)>16.0 or not Space.visible(s,m.p,s.pos):
		return
	if id=="lily" and s.stamina>s.max_stamina-12.0: return
	if id=="elena" and (s.battle.hurt<=0.0 or s.hp>=s.max_hp): return
	var target:=Intent.choose(s,id,m.p,true)
	if target.is_empty():
		return
	var to: Vector2=target.p
	var hue:=FX.ROOT
	var label: String
	match id:
		"lily":
			s.stamina+=12.0
			to=s.pos
			label="+12 stamina"
		"elena":
			var amount:=minf(6.0,s.max_hp-s.hp)
			s.hp+=amount
			to=s.pos
			label="+%d HP"%roundi(amount)
		"marcus":
			target.stun=maxf(target.stun,0.72)
			target.tell=0.0
			target.zones.clear()
			target.line=false
			target.cd=maxf(target.cd,1.1)
			hue=FX.SUN
			label="Interrupted"
		"garrett":
			target.expose=2.0
			hue=FX.SUN
			label="Exposed"
		"eldric":
			target.chill=2.0
			hue=FX.ICE
			label="Chilled"
		_: return
	d.ready=s.elapsed+8.0
	m.gesture=0.32
	FX.add(s,"bolt",m.p,to,hue,0.18)
	FX.text(s,to,label,hue)

static func draw(s: State,person: Callable) -> void:
	var mate:=second_id(s)
	if not mate or s.mode=="arena" or not s.has_meta(MOTION):
		return
	var m: Dictionary=s.get_meta(MOTION)
	if m.zone!=_zone(s) or m.get("swam",false) or not Space.fits(s,m.p):
		return
	var pose: String="cast" if m.gesture>0 else "walk" if m.walk else "idle"
	person.call(s,"support",mate,m.p,pose,1.0-m.gesture/0.32)
