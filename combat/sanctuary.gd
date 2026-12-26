extends RefCounted
## Haven's outer lamps weaken if a story dungeon remains open. A rupture
## changes pursuit and attack rules, never the population or raid ledger.
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")
const Nodes = preload("res://journey/nodes.gd")
const FX = preload("res://combat/effects.gd")
const RADIUS := 11.0
const HEART := 6.0
const ESCAPE := 11.75
const ATTACK_SCALE := 0.20
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

static func breached(s: State) -> bool:
	if s.mode != "field" or (s.minute >= 360 and s.minute < 1080) or not s.ending.is_empty():
		return false
	# Local exposure is always zero inside Haven. Use the dungeon itself as
	# the source of pressure, with a grace period before the first intrusion.
	if not s.story.get("arrivals",{}).has(s.unlocked) or s.story.get("clears",{}).has(s.unlocked):
		return false
	if s.unlocked == 0:
		return s.day >= 4 and not s.flags.get("ritual",false)
	return s.unlocked < 6 and Nodes.surge(s.day)

static func inside(p: Vector2) -> bool:
	return p.length_squared() < RADIUS*RADIUS

static func district(s: State, point: Vector2) -> bool:
	# Cover the bend between the orchard and the southernmost Northgate paving.
	if s.flags.get("northgate_life",false) and Rect2(-8.5,-9.,1.,2.5).has_point(point):return true
	if s.flags.get("southbank",false) and preload("res://world/southbank.gd").warded(point):return true
	return s.flags.get("northgate",false)==true and Rect2(preload("res://community/northgate.gd").bounds(s)).has_point(point)

static func warded(s: State, point: Vector2) -> bool:
	return inside(point) or district(s,point)

static func outside(s: State, point: Vector2) -> bool:
	return point.length_squared()>=ESCAPE*ESCAPE and not district(s,point)

static func protected_at(s: State, point: Vector2) -> bool:
	return s.mode == "field" and warded(s,point) and (point.length_squared() < HEART*HEART or not breached(s))

# Impact can precede the AI's turn on the very tick when the lamps relight.
# Check both positions now, then respect the retreat until it has finished.
static func can_target(s: State, mob: Dictionary) -> bool:
	return mob.hp > 0 and not mob.get("fleeing",false) and not protected_at(s,mob.p) and not protected_at(s,s.pos)

static func cancel(mob: Dictionary) -> void:
	mob.active = false
	mob.tell = 0.0
	mob.line = false
	if mob.has("zones"):
		mob.zones.clear()
	mob.target = mob.p
	mob.radius = 0.0

# Search once on retreat. Search the ward and its northern extension, including
# buildings, water and player construction. Store only the remaining waypoints.
static func _exit_path(s: State, start: Vector2) -> Array[Vector2i]:
	var origin := Vector2i(start.round())
	var queue: Array[Vector2i] = [origin]
	var parent := {origin:origin}
	var cursor := 0
	var path: Array[Vector2i] = []
	while cursor < queue.size():
		var here := queue[cursor]
		cursor += 1
		if outside(s,Vector2(here)):
			while here != origin:
				path.append(here)
				here = parent[here]
			if Vector2(origin).distance_squared_to(start) > 0.001:
				path.append(origin)
			return path
		for d: Vector2i in DIRECTIONS:
			var cell := here + d
			if not parent.has(cell) and not s.blocked(cell):
				parent[cell] = here
				queue.append(cell)
	return path

static func _run(s: State, mob: Dictionary, dt: float) -> void:
	cancel(mob)
	mob.warded = false
	mob.cd = maxf(1.2,mob.cd)
	if mob.root > 0 or mob.stun > 0:
		return
	var p: Vector2 = mob.p
	var path: Array = mob.get("ward_path",[])
	if path.is_empty() or s.blocked(path.back()):
		mob.ward_retry = maxf(0.0,mob.get("ward_retry",0.0)-dt)
		if mob.ward_retry > 0:
			return
		path = _exit_path(s,p)
		mob.ward_path = path
		if path.is_empty():
			# Enclosed by construction. Stay harmless and retry if a way opens.
			mob.ward_retry = 1.0
			return
	var to := Vector2(path.back())
	mob.dir = p.direction_to(to)
	mob.p = Space.move_safe(s,p,(to-p).limit_length(3.4*dt))
	mob.moving = not p.is_equal_approx(mob.p)
	if to.distance_squared_to(mob.p) < 0.0001:
		path.pop_back()
	elif not mob.moving:
		mob.ward_path = []
		mob.ward_retry = 0.5

static func retreat(s: State, mob: Dictionary, dt: float) -> bool:
	if s.mode != "field":
		return false
	var p: Vector2 = mob.p
	if mob.get("fleeing",false) and outside(s,p):
		mob.erase("fleeing")
		mob.erase("ward_path")
		mob.erase("ward_retry")
		if warded(s,mob.home):
			mob.home = p
	if mob.get("fleeing",false) or protected_at(s,p):
		if not mob.get("fleeing",false):
			FX.text(s,p,"Repelled",FX.SUN)
		# Clear pending damage rather than storing a lethal tick for the exit.
		# Root and stun still expire on the ordinary movement clock.
		mob.poison = 0.0
		if mob.has("bleed"): mob.bleed = 0.0
		if mob.has("spirit_count"): mob.spirit_count = 0
		mob.fleeing = true
		_run(s,mob,dt)
		return true
	var weakened := warded(s,p)
	if weakened and not mob.get("warded",false):
		FX.text(s,p,"Ward · Weakened",FX.SUN)
		var night := s.day - int(s.minute < 360)
		if s.battle.get("ward_warning",0) != night:
			s.battle.ward_warning = night
			s.notify("The outer lamps flicker. Take shelter by the common fire until dawn.")
	mob.warded = weakened
	return false
