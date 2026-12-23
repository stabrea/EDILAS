extends RefCounted
## Temporary exploration posture. Field collision, gate checks and combat
## targeting still use the ordinary simulation body at all times.
const State = preload("res://core/state.gd")
const Swim = preload("res://journey/swimming.gd")
const Stable = preload("res://community/stable.gd")
const Meals = preload("res://journey/nutrition.gd")
const Timber = preload("res://journey/timber.gd")
const KEY := &"trail_stance"
const JUMP := 0.62
const COST := 8.0
const DRAIN := 13.0
const RUN := 1.32

static func reset(s: State) -> void:
	if s and s.has_meta(KEY):
		s.remove_meta(KEY)

static func _ready_for(s: State) -> bool:
	if not s or s.mode not in ["field","room","dungeon","shadow_field"] or s.hp<=0:
		return false
	var b := s.battle
	if b.get("guard",false) or b.get("swing",0)>0 or b.get("roll",0)>0 or b.get("hurt",0)>0 or b.get("windup",0)>0:
		return false
	if Swim.active(s) or Stable.pace(s)>1.0 or Meals.eat_phase(s)>=0.0:
		return false
	return not Timber.frame_for(s).get("chopping",false)

static func current(s: State) -> String:
	if not s or not s.has_meta(KEY):
		return "stand"
	var trail: Dictionary = s.get_meta(KEY)
	if trail.mode!=s.mode or trail.place!=s.place or trail.floor!=s.floor_no or not _ready_for(s):
		reset(s)
		return "stand"
	return trail.id

static func choose(s: State,id: String) -> bool:
	if not s or id not in ["jump","sprint","crouch","prone","stand"] or s.mode=="arena":
		return false
	var prior := current(s)
	if prior=="jump":
		return false
	if id=="stand" or prior==id:
		reset(s)
		return true
	if not _ready_for(s):
		s.notify("Finish your move on foot first.")
		return false
	if id in ["jump","sprint"] and s.stamina<COST:
		s.notify("Recover 8 stamina first.")
		return false
	var trail := {"mode":s.mode,"place":s.place,"floor":s.floor_no,"id":id,"age":0.0}
	if id=="jump":
		s.stamina-=COST
		s.battle.recover = maxf(s.battle.get("recover",0.0),JUMP)
		s.sound("jump")
	s.set_meta(KEY,trail)
	return true

static func step(s: State, dt: float, input: Dictionary) -> void:
	if dt<=0 or not is_finite(dt) or not s or not s.has_meta(KEY):
		return
	var action := current(s)
	if action=="stand": return
	if input.get("attack",false) or input.get("heavy",false) or input.get("guard",false) or input.get("dodge",false) or input.get("imprint",false):
		reset(s)
		return
	var trail: Dictionary = s.get_meta(KEY)
	trail.age += dt
	if action=="jump":
		if trail.age>=JUMP-0.000001:
			reset(s)
	elif action=="sprint" and not Vector2(input.get("move",Vector2.ZERO)).is_zero_approx():
		var cost := dt*DRAIN
		if cost>=s.stamina:
			reset(s)
			s.notify("Out of breath. Walk to recover.")
			return
		s.stamina -= cost
		s.battle.recover = maxf(s.battle.get("recover",0.0),0.48)

static func pace(s: State) -> float:
	match current(s):
		"sprint": return RUN
		"jump": return 1.12
		"crouch": return 0.56
		"prone": return 0.27
		_: return 1.0

static func notice(s: State) -> float:
	match current(s):
		"crouch": return 0.70
		"prone": return 0.45
		_: return 1.0

static func jump_phase(s: State) -> float:
	if current(s)!="jump": return 0.0
	return clampf(s.get_meta(KEY).age/JUMP,0.0,1.0)
