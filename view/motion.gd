extends RefCounted
## One locomotion clock per moving actor. Distance, not elapsed time, drives
## foot contact. The NPC schedule supplies cell destinations at minute ticks.

const State = preload("res://core/state.gd")
const Grid = preload("res://view/grid.gd")
const Entry = Grid.Entry
const Air = preload("res://view/air.gd")

var _walkers: Dictionary = {}
var _location: String = ""
var _session_id: int = 0
var _last: float = 0.0
var _delta: float = 0.0
var _sweep: float = 0.0

func advance(s: State) -> void:
	var location := "%s/%s/%d" % [s.mode, s.place, s.floor_no]
	if _session_id != s.get_instance_id() or _location != location:
		_session_id = s.get_instance_id()
		_location = location
		_walkers.clear()
	_delta = clampf(s.elapsed - _last, 0.0, 0.1)
	_last = s.elapsed
	_sweep += _delta
	if _sweep > 5.0:
		_sweep = 0.0
		for id: String in _walkers.keys():
			if float(_walkers[id].seen) < _last - 1.0:
				_walkers.erase(id)

func stride(grid: Grid, id: String, p: Vector2, scheduled: bool = false) -> Dictionary:
	var body: Dictionary = _walkers.get(id, {"pos":p, "phase":0.0, "facing":Vector2.DOWN, "moving":false})
	var previous: Vector2 = body.pos
	var next := p
	if scheduled and previous.distance_to(p) < 1.1:
		next = previous.move_toward(p, _delta * 1.5)
	var offset := grid.raw(next - previous)
	var walked := (offset / Vector2(24, 12 if grid.iso else 24)).length()
	body.pos = next
	body.seen = _last
	if _delta > 0.0:
		body.moving = walked > 0.0001 and walked < 2.0
	if body.moving:
		body.phase = fposmod(float(body.phase) + walked, 1.0)
		if not offset.is_zero_approx():
			body.facing = offset.normalized()
	_walkers[id] = body
	return body

static func hurt_phase(remaining: float, duration: float, gentle: bool) -> float:
	# Frame 0 of both hit strips is the flat impact silhouette. Reduced
	# effects begin on recoil, preserving the pose without a bright flash.
	var u := 1.0 - clampf(remaining / duration, 0.0, 1.0)
	return 0.34 + u * 0.66 if gentle else u

func draw(c: CanvasItem, s: State, grid: Grid, air: Air, actors: RefCounted, e: Grid.Entry, reach: Vector2 = Vector2.ZERO) -> void:
	var base := e.foot.round()
	var gentle: bool = air.quiet or s.flags.get("reduced", false)
	var pose := "idle"
	var phase := fposmod(air.time * 0.65 + (e.id.hash() % 9) / 9.0, 1.0)
	var tint := air.sun.lerp(Color.WHITE, 0.35)
	var facing := Vector2.DOWN
	var weapon := ""
	var species := ""
	var magnify := 1.0
	var squash := 0.0
	match e.kind:
		Entry.Kind.HERO:
			var b := s.battle
			var hero := stride(grid, "hero", s.pos)
			weapon = s.weapon
			facing = grid.raw(s.facing).normalized()
			tint = Color.WHITE
			if s.ending == "paradise":
				tint = Color("b8f4ffed")
			if s.hp <= 0.0:
				pose = "death"
				phase = 0.99
			elif b.get("hurt", 0.0) > 0.0:
				pose = "hurt"
				phase = hurt_phase(b.hurt, 0.20, gentle)
			elif b.get("roll", 0.0) > 0.0:
				pose = "dodge"
				phase = 1.0 - clampf(b.roll / 0.20, 0.0, 1.0)
			elif b.get("swing", 0.0) > 0.0:
				facing = grid.raw(b.direction).normalized()
				pose = "heavy" if b.get("heavy", false) else "attack"
				var windup := float(b.get("windup_total", 0.0))
				if windup <= 0.0:
					phase = 1.0 - clampf(b.swing / maxf(0.01, b.swing_total), 0.0, 1.0)
				elif b.windup > 0.0:
					phase = 0.5 * (1.0 - clampf(b.windup / windup, 0.0, 1.0))
				else:
					var recovery := maxf(0.01, b.swing_total - windup)
					phase = 1.0 - 0.5 * clampf(b.swing / recovery, 0.0, 1.0)
				if not gentle:
					var weight := -2.0*sin(TAU*phase) if phase < 0.5 else 3.5*(1.0-smoothstep(0.5,0.86,phase))
					base += (facing*weight).round()
					squash = 0.055*sin(phase*TAU)
			elif not reach.is_zero_approx():
				pose = "guard"
				weapon = "fists"
				facing = reach.normalized()
				phase = 0.2
			elif b.get("guard", false):
				pose = "block"
			elif s.elapsed - float(s.flags.get("gather_at", -1.0)) < 0.34:
				pose = "gather"
				phase = clampf((s.elapsed - s.flags.gather_at) / 0.34, 0.0, 1.0)
			elif hero.moving and b.get("moving", false):
				pose = "walk"
				phase = hero.phase
				facing = hero.facing
			# A pool of reflected light, never a second damage cue.
			var golden := Color("ffe198") if s.ending != "paradise" else Color("9af8ff")
			if s.ending != "sacrifice":
				air.glow(c, base - Vector2(0, 14), Vector2(27, 37), Color(golden, 0.24))
				if s.flags.get("awakened", false):
					air.glow(c, base + Vector2(0, 1), Vector2(30, 13), Color(golden, 0.38))
		Entry.Kind.ENEMY:
			var m := e.data
			species = m.name
			facing = grid.raw(m.dir).normalized()
			var cycle := stride(grid, m.id, m.p)
			if m.titan:
				magnify = 1.5
			elif m.elite != "":
				tint = tint.lerp(Color("ffce94"), 0.38)
			if m.stun > 0.0 or (m.hurt > 0.0 and m.tell <= 0.0):
				pose = "hurt"
				phase = hurt_phase(m.hurt, 0.16, gentle) if m.hurt > 0 else 0.55
				tint = tint.lerp(Color("ffd2b6"), 0.25) if gentle else Color("ffb7b1")
				if not gentle and m.hurt > 0:
					var away := grid.raw(Vector2(m.p)-s.pos).normalized()
					base += (away*(1.0-phase)*4.0).round()
					squash = -0.12*sin(PI*phase)
			elif m.tell > 0.0:
				pose = "attack"
				phase = 1.0 - clampf(m.tell / maxf(m.tell_total, 0.01), 0.0, 1.0)
				tint = Color("ffc795")
				var committed := grid.raw(Vector2(m.target)-Vector2(m.p))
				if not committed.is_zero_approx(): facing = committed.normalized()
				if not gentle: squash = 0.11*smoothstep(0,0.6,phase)
			elif m.moving:
				pose = "walk"
				phase = cycle.phase
		Entry.Kind.FRIEND, Entry.Kind.NPC:
			var npc := e.data
			var offset := e.foot - grid.to_canvas(s.pos)
			# Residents yield visually when their walkable position overlaps
			# the protagonist. Their simulation location never moves for this.
			if offset.y > 0.0:
				tint.a = lerpf(0.30, 1.0, maxf(smoothstep(8.0, 21.0, absf(offset.x)),
						smoothstep(17.0, 37.0, offset.y)))
			if npc.moving:
				facing = npc.facing
				phase = npc.phase
				pose = "walk"
			elif e.foot.distance_to(grid.to_canvas(s.pos)) < 83:
				facing = (grid.to_canvas(s.pos) - e.foot).normalized()
			else:
				facing = Vector2(0.58 if e.id.hash() % 2 == 0 else -0.58, 1.0)
	if not is_equal_approx(magnify, 1.0) or not is_zero_approx(squash):
		c.draw_set_transform(base, 0.0, Vector2(1.0+squash,1.0-squash) * magnify)
		actors.draw_actor(c, Vector2.ZERO, e.id, facing, pose, phase, weapon, tint, species)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		actors.draw_actor(c, base, e.id, facing, pose, phase, weapon, tint, species)
