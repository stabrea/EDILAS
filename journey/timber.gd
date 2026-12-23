extends RefCounted
## One interaction, two hatchet strokes or one axe stroke. The last contact
## uses the regular harvest transaction, including collision, XP and forage.
## An unfinished swing is transient, never part of a record or its inventory.
const Nodes = preload("res://journey/nodes.gd")
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const ACTION := &"timber_action"
const CONTACT := 0.55
const FALL_SECONDS := 0.74
const IMPACT_SECONDS := 0.2

static func _armed(s: State) -> bool:
	return s.weapon == "axe" and s.count("axe") > 0

static func _busy(s: State) -> bool:
	var b := s.battle
	return s.hp <= 0 or b.get("swing",0.0) > 0 or b.get("roll",0.0) > 0 or b.get("hurt",0.0) > 0 or b.get("guard",false)

static func frame_for(s: State) -> Dictionary:
	if s == null or not s.has_meta(ACTION):
		return {}
	var action: Dictionary = s.get_meta(ACTION)
	if s.mode != action.mode or s.place != action.place or s.floor_no != action.floor:
		return {}
	return action

func label(s: State) -> String:
	var action := frame_for(s)
	if action and not action.cut:
		return "Chopping  ·  %d/%d" % [action.hits,action.needed]
	return "Chop tree  ·  Axe" if _armed(s) else "Chop tree  ·  Hatchet"

func use(run: RefCounted, target: Dictionary) -> String:
	var s: State = run.s
	if target.get("kind") != "resource" or target.get("id") != "tree":
		if s.has_meta(ACTION):
			s.remove_meta(ACTION)
		return run.interact(target)
	var p: Vector2i = target.p
	var action := frame_for(s)
	# Touch emulation and a held button can both produce a second press.
	if action and (action.p == p or action.chopping):
		return ""
	var reason := Nodes.error(s,p,"tree")
	if _busy(s):
		reason = "Finish your move before chopping."
	elif reason.is_empty():
		reason = Stock.change(s.bag,{},Nodes.harvest(s,p,"tree"),Stock.CAPACITY,false)
	if not reason.is_empty():
		s.notify(reason)
		return ""
	var axe := _armed(s)
	s.facing = s.pos.direction_to(Vector2(p))
	s.set_meta(ACTION,{
		"p":p, "mode":s.mode, "place":s.place, "floor":s.floor_no, "origin":s.pos,
		"hits":0, "needed":1 if axe else 2, "duration":0.58 if axe else 0.72,
		"weapon":s.weapon, "direction":s.facing, "time":0.0, "phase":0.0,
		"chopping":true, "progress":0.0, "cut":false, "fall":0.0, "impact":0.0
	})
	return ""

func step(run: RefCounted, dt: float) -> void:
	var s: State = run.s
	if s == null or not s.has_meta(ACTION) or dt <= 0:
		return
	var a := frame_for(s)
	if a.is_empty():
		s.remove_meta(ACTION)
		return
	var interrupted: bool = _busy(s) or s.pos.distance_squared_to(a.origin) > 0.04 or s.weapon != a.weapon
	if interrupted and not a.cut:
		s.remove_meta(ACTION)
		return
	a.time += dt
	var swing: float = a.time / a.duration
	var final_hit: float = a.needed - 1 + CONTACT
	a.chopping = not interrupted and swing < a.needed
	a.phase = fposmod(swing,1.0) if a.chopping else 1.0
	a.progress = minf(1.0,swing / final_hit)
	if a.chopping:
		s.facing = a.direction
	# Crossing the contact threshold fires a strike even at a low frame rate.
	while a.hits < a.needed and swing >= a.hits + CONTACT:
		var reason := Nodes.error(s,a.p,"tree")
		if not reason.is_empty():
			s.notify(reason)
			s.remove_meta(ACTION)
			return
		a.hits += 1
		if a.hits < a.needed:
			s.sound("chop")
			continue
		run.interact({"id":"tree","kind":"resource","p":a.p})
		if not Nodes.depleted(s,a.p):
			s.remove_meta(ACTION)
			return
		a.cut = true
	if a.hits > 0:
		var age: float = a.time - (a.hits - 1 + CONTACT) * a.duration
		a.impact = clampf(1.0 - age / IMPACT_SECONDS,0.0,1.0)
		if a.cut:
			a.fall = clampf(age / FALL_SECONDS,0.0,1.0)
			if a.fall >= 1.0:
				s.remove_meta(ACTION)
