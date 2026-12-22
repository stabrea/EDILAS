extends RefCounted
## A bounded cardinal path to an interactable dungeon anchor. No world changes.
const State = preload("res://core/state.gd")
const Body = preload("res://combat/space.gd")
const STEPS: Array[Vector2i] = [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]
const LIMIT := 8192
const REFRESH_SECONDS := 0.35
var _world: RefCounted
var _interior: RefCounted
var _mode := ""
var _place := ""
var _floor := -1
var _cell := Vector2i.MAX
var _goal := Vector2i.MAX
var _remaining := 0.0
var _result: Dictionary = {}

func guidance(s: State, world: RefCounted, target: Vector2i, dt: float) -> Dictionary:
	var cell := Vector2i(s.pos.round())
	_remaining -= maxf(0.0,dt)
	var invalid: bool = _world != world or _interior != world.interior or _mode != s.mode or _place != s.place or _floor != s.floor_no or _goal != target or _result.is_empty()
	if not invalid and _cell != cell:
		if _result.get("status","") == "route" and not _result.path.is_empty() and _result.path[0] == cell:
			# Finish centering before a turn. Rounding alone changes cells at the
			# boundary and could point through the inside corner of an L corridor.
			if s.pos.distance_squared_to(Vector2(cell)) <= 0.04:
				_result.path.pop_front()
				_cell = cell
				if _result.path.is_empty():
					_result = {"status":"arrived", "path":[]}
		else:
			invalid = true
	if not invalid and _result.get("status","") == "route":
		var path: Array = _result.path
		invalid = path.is_empty() or not Body.fits(s,Vector2(path[0]))
		if not invalid and _remaining <= 0.0:
			for step: Vector2i in path:
				if not Body.fits(s,Vector2(step)):
					invalid = true
					break
			_remaining = REFRESH_SECONDS
	elif not invalid and _result.get("status","") == "unreachable" and _remaining <= 0.0:
		invalid = true
	if invalid:
		_world = world
		_interior = world.interior
		_mode = s.mode
		_place = s.place
		_floor = s.floor_no
		_cell = cell
		_goal = target
		_remaining = REFRESH_SECONDS
		_result = search(s,world,target)
	return _result

static func search(s: State, world: RefCounted, target: Vector2i) -> Dictionary:
	if s.mode != "dungeon" or world.interior == null:
		return {"status":"unsupported", "path":[]}
	var cells: Dictionary = world.interior.cells
	var start := Vector2i(s.pos.round())
	if not cells.has(start) or not Body.fits(s,Vector2(start)):
		return {"status":"unreachable", "path":[]}
	if Vector2(start).distance_to(Vector2(target)) <= 1.01:
		return {"status":"arrived", "path":[]}
	var pending: Array[Vector2i] = [start]
	var parents: Dictionary = {start:start}
	var cursor := 0
	var found := start
	var reached := false
	while cursor < pending.size() and cursor < LIMIT:
		var current: Vector2i = pending[cursor]
		cursor += 1
		for step: Vector2i in STEPS:
			var next := current + step
			if parents.has(next) or not cells.has(next) or not Body.fits(s,Vector2(next)):
				continue
			parents[next] = current
			if Vector2(next).distance_to(Vector2(target)) <= 1.01:
				found = next
				reached = true
				break
			pending.append(next)
		if reached:
			break
	if not reached:
		return {"status":"unreachable", "path":[]}
	var path: Array[Vector2i] = []
	while found != start:
		path.push_front(found)
		found = parents[found]
	return {"status":"route", "path":path}
