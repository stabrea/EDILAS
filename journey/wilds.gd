extends RefCounted
## The patrol follows the saved expedition clock. Its visible snout and
## collision check use the same pose, including in reduced motion.
const State = preload("res://core/state.gd")
const Frontier = preload("res://world/frontier.gd")
const CONTACT := &"narrows_touch"
const DELAY := 0.62

static func nearby(s: State) -> bool:
	return s.mode=="field" and s.flags.get("world_generation",1) in [4,5] and s.pos.x<=-21 and s.pos.x>=-59 and absf(s.pos.y)<=29

static func location(s: State) -> Vector2:
	var phase := s.elapsed*0.64+float(s.seed_value&31)*0.19
	return Vector2(Frontier.reef(s.seed_value))+Vector2(1.08*cos(phase),2.05*sin(phase))

static func heading(s: State) -> Vector2:
	var phase := s.elapsed*0.64+float(s.seed_value&31)*0.19
	return Vector2(-1.08*sin(phase),2.05*cos(phase)).normalized()

static func hazard(s: State) -> String:
	if not nearby(s) or s.unlocked<1: return ""
	var p := Vector2i(s.pos.round())
	if s.blocks.has(p): return ""
	var tile := s.tile(p)
	if tile.get("ivy",false): return "ivy"
	if int(tile.get("depth",0))>=2 and s.pos.distance_squared_to(location(s)+heading(s)*0.54)<0.88:
		return "shark"
	return ""

static func status(s: State) -> String:
	if not nearby(s) or s.unlocked<1: return ""
	var p := Vector2i(s.pos.round())
	var tile := s.tile(p)
	if tile.has("bridge"): return "Moonwash Narrows  ·  Cross on the planks"
	if s.blocks.has(p): return ""
	if tile.get("ivy",false): return "Poison ivy  ·  Step off the red leaves"
	if tile.has("depth"):
		if hazard(s)=="shark": return "Reef shark  ·  Swim to the pale shallows"
		return ["","Shallows  ·  0.8 m","River  ·  2 m","Deep channel  ·  5 m"][int(tile.depth)]
	return ""

static func tick(s: State,delta: float) -> void:
	if delta<=0.0 or not is_finite(delta): return
	if not nearby(s):
		if s.has_meta(CONTACT): s.remove_meta(CONTACT)
		return
	var kind := hazard(s)
	var contact: Dictionary = s.get_meta(CONTACT,{})
	if kind=="" or s.hp<=0.0:
		if not contact.is_empty(): s.remove_meta(CONTACT)
		return
	if contact.get("kind","")!=kind:
		contact = {"kind":kind,"age":0.0,"hit":false}
		s.set_meta(CONTACT,contact)
		if not s.flags.get("wild_seen_"+kind,false) and s.flags.get("hints",true):
			s.flags["wild_seen_"+kind] = true
			s.notify(status(s))
	if contact.hit: return
	contact.age+=minf(0.1,delta)
	if contact.age<DELAY: return
	contact.hit=true
	# A warning and one nonlethal setback per contact. No poison timer or
	# drowning while the player is looking at a map, reading or standing still.
	var loss := 6 if kind=="shark" else 3
	if s.difficulty==0:
		s.stamina = maxf(0.0,s.stamina-loss)
	else:
		s.hp -= minf(maxf(0.0,s.hp-1.0),loss*(1.5 if s.difficulty==2 else 1.0))
	s.notify("A glancing bite. Head for shore." if kind=="shark" else "Ivy sting. Stay on the raised path.")
	s.sound("hurt")
