extends RefCounted
## Shared judgement for the attacking escort and the support companion.
## Formation is transient. The existing combat clocks still own all actions.
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")
const Scout = preload("res://community/party_scout.gd")
const Ward = preload("res://combat/sanctuary.gd")

# Match the contact geometry in Encounters._resolve, including secondary blasts.
static func _incoming(mob: Dictionary, p: Vector2) -> bool:
	if mob.tell<=0.0:
		return false
	var impact: Vector2=mob.target
	if mob.line and mob.p!=mob.target:
		impact=Geometry2D.get_closest_point_to_segment(p,mob.p,mob.target)
	if p.distance_to(impact)<=mob.radius:
		return true
	for zone: Array in mob.zones:
		if p.distance_to(zone[0])<=zone[1]:
			return true
	return false

static func choose(s: State,id: String,origin: Vector2,support: bool) -> Dictionary:
	var choice: Dictionary={}
	var best: float=-INF
	var facing: Vector2=s.battle.direction if s.battle.swing>0.0 else s.facing
	var crisis:=s.hp<=s.max_hp*0.35
	# Elena and Lily aid the pilgrim, so the lamps need not block their help.
	# Nobody spends an assist on a dead or retreating opponent.
	var aiding := support and id in ["lily","elena"]
	if not aiding and Ward.protected_at(s,origin):
		return choice
	for mob: Dictionary in s.battle.mobs:
		if not mob.active or mob.hp<=0.0 or mob.get("fleeing",false):
			continue
		if not aiding and not Ward.can_target(s,mob):
			continue
		if support:
			if id=="marcus" and (mob.titan or not _incoming(mob,s.pos)): continue
			if id=="eldric" and mob.chill>0.0: continue
			if id=="garrett" and mob.expose>0.0: continue
		var distance:=origin.distance_to(mob.p)
		if distance>4.8 or (support and distance>=4.8):
			continue
		if not Space.visible(s,origin,mob.p) or not Space.visible(s,s.pos,mob.p):
			continue
		var incoming:=_incoming(mob,s.pos)
		var score: float=-distance
		# A lethal wind-up takes precedence over a preferred mark.
		if incoming and (crisis or id=="marcus"):
			score=40.0-mob.tell
		elif not support and crisis and mob.hp<=4+s.level*0.65:
			score+=20.0
		else:
			match id:
				"garrett":
					# A weak point on the current swing is immediately usable.
					score+=6.0*facing.dot(s.pos.direction_to(mob.p))
					if mob.hurt>0.0: score+=3.0
				"eldric":
					if mob.moving and mob.root<=0.0 and mob.stun<=0.0 and mob.dir.dot(mob.p.direction_to(s.pos))>0.5:
						score+=8.0
					if mob.tell>0.0 or mob.root>0.0 or mob.stun>0.0: score-=4.0
				"elena","lily":
					score=-s.pos.distance_to(mob.p)
					if incoming: score+=8.0
					if id=="lily" and facing.dot(s.pos.direction_to(mob.p))<0.0:
						score+=4.0
		if score>best or (score==best and str(mob.id)<str(choice.id)):
			choice=mob
			best=score
	return choice

static func _threatened(s: State, point: Vector2) -> bool:
	for mob: Dictionary in s.battle.mobs:
		if mob.tell>0 and mob.active and mob.hp>0 and not mob.get("fleeing",false) and _incoming(mob,point):
			return true
	return false

static func _flank(s: State, p: Vector2, preferred: Vector2, support: bool) -> Vector2:
	if not preferred.is_finite() or preferred.is_zero_approx():return Vector2.INF
	# Fan away from the telegraph on the companion's own side first.
	# Hold position if every alternate is in danger or behind a wall.
	var side:=1.0 if support else -1.0
	for angle: float in [0.0,0.62,-0.62,1.24,-1.24,1.86,-1.86]:
		var offset:=preferred.rotated(angle*side)
		var point:=s.pos+offset
		if support and point.distance_squared_to(s.battle.companion)<0.5:continue
		if _threatened(s,point):continue
		if Space.fits(s,point) and Space.visible(s,s.pos,point) and Space.visible(s,p,point):
			return offset
	return Vector2.INF

# Pick a short, visible step. Never chase a mark outside the player's reach.
# Re-evaluate at a walking cadence and let the collision sweep handle each frame.
static func post(s: State,id: String,p: Vector2,support: bool) -> Vector2:
	if not s.battle.aggro:
		return Scout.destination(s,id)
	if s.mode=="room" or p.distance_squared_to(s.pos)>4.0:
		return Vector2.INF
	var key:=&"support_post" if support else &"escort_post"
	var plan: Dictionary=s.get_meta(key,{})
	if plan.get("id","")==id and plan.place==s.place and plan.mode==s.mode and plan.floor_no==s.floor_no and s.elapsed<plan.until:
		if plan.offset==Vector2.INF:return Vector2.INF
		var planned: Vector2=s.pos+plan.offset
		# A newly telegraphed attack invalidates the post immediately.
		if not _threatened(s,planned):return planned
	var target:=choose(s,id,p,false)
	var offset:=Vector2.INF
	if not target.is_empty():
		var front:=s.pos.direction_to(target.p)
		var side:=1.0 if support else -1.0
		match id:
			"marcus": offset=front.rotated(side*0.45)*1.12
			"garrett": offset=front.rotated(side*1.25)*1.35
			"eldric": offset=front.rotated(side*2.55)*1.35
			"elena": offset=front.rotated(side*2.25)*(0.78 if s.hp<s.max_hp*0.5 or s.battle.hurt>0.0 else 1.3)
			"lily": offset=front.rotated(side*1.9)*(0.85 if s.stamina<=s.max_stamina-12.0 else 1.35)
		offset=_flank(s,p,offset,support)
	s.set_meta(key,{"id":id,"place":s.place,"mode":s.mode,"floor_no":s.floor_no,"until":s.elapsed+0.22,"offset":offset})
	return s.pos+offset if offset!=Vector2.INF else Vector2.INF

static func escort(s: State,p: Vector2,dt: float) -> Vector2:
	var aim:=post(s,s.companion,p,false)
	if aim==Vector2.INF or not Space.visible(s,p,aim):
		if p.distance_to(s.pos)<=1.05:
			return p
		aim=s.pos
	return Space.move_safe(s,p,(aim-p).limit_length(dt*4.5))

static func strike_target(s: State) -> Dictionary:
	if s.mode in ["room","arena"] or Ward.protected_at(s,s.pos) or not Space.fits(s,s.pos):
		return {}
	var origin: Vector2=s.battle.companion
	if not Space.visible(s,origin,s.pos):
		return {}
	return choose(s,s.companion,origin,false)
