extends RefCounted

const State = preload("res://core/state.gd")
const Swimming = preload("res://journey/swimming.gd")
const FOOT := Vector2(0.225, 0.225)

static func fits(s: State, p: Vector2, swimmer: bool = false) -> bool:
	var a := Vector2i((p - FOOT).round())
	var b := Vector2i((p + FOOT).round())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var cell := Vector2i(x,y)
			if s.blocked(cell) and not (swimmer and Swimming.open_water(s,cell)):
				return false
	return true

static func move_safe(s: State, start: Vector2, delta: Vector2, swimmer: bool = false) -> Vector2:
	# Split knockback, rolls and long ticks. Sweep each axis, preserving the
	# tangential component while preventing diagonal corner cutting.
	var count := ceili(maxf(absf(delta.x), absf(delta.y)) / 0.135)
	if count == 0:
		return start
	var step := delta / count
	var pos := start
	for n in count:
		if step.x != 0.0 and fits(s, pos + Vector2(step.x, 0), swimmer):
			pos.x += step.x
		if step.y != 0.0 and fits(s, pos + Vector2(0, step.y), swimmer):
			pos.y += step.y
	return pos

static func visible(s: State, origin: Vector2, target: Vector2) -> bool:
	# Grid DDA, including both cells when the ray grazes a shared corner.
	var a := Vector2i(origin.round())
	var b := Vector2i(target.round())
	var d := target - origin
	var dir := Vector2i(d.sign())
	var tx := INF if dir.x == 0 else (a.x + dir.x * 0.5 - origin.x) / d.x
	var ty := INF if dir.y == 0 else (a.y + dir.y * 0.5 - origin.y) / d.y
	var dx := INF if dir.x == 0 else absf(1.0 / d.x)
	var dy := INF if dir.y == 0 else absf(1.0 / d.y)
	for i in absi(b.x-a.x) + absi(b.y-a.y):
		if a == b:
			break
		if a.x != b.x and a.y != b.y and is_equal_approx(tx, ty):
			if s.blocked(a + Vector2i(dir.x, 0)) or s.blocked(a + Vector2i(0, dir.y)):
				return false
		if a.y == b.y or (a.x != b.x and tx <= ty):
			a.x += dir.x
			tx += dx
		else:
			a.y += dir.y
			ty += dy
		if s.blocked(a):
			return false
	return true

static func nearest(s: State, origin: Vector2, radius: float, ignore: Array = [], eligible: Callable = Callable()) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := radius
	for mob: Dictionary in s.battle.mobs:
		if mob.hp <= 0.0 or mob.id in ignore:
			continue
		var dist := origin.distance_to(mob.p)
		if dist <= best_distance and (eligible.is_null() or eligible.call(s,mob)) and visible(s, origin, mob.p):
			best = mob
			best_distance = dist
	return best
