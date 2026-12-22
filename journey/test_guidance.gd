extends SceneTree
const Session = preload("res://core/session.gd")
const Route = preload("res://journey/path_guidance.gd")
const Body = preload("res://combat/space.gd")
var checks := 0
var failures := 0
func check(v: bool, text: String) -> void:
	checks += 1
	if not v:
		failures += 1
		printerr("GUIDANCE FAIL ",text)
func _initialize() -> void:
	var g := Session.new()
	for seed: int in [1,42,1927,7744]:
		g.begin(1,seed,1)
		for floor_id: int in range(1,6):
			g.move_to("dungeon","dungeon0",0,floor_id)
			var shrine: Vector2i = g.world.lookup("shrine").p
			var route: Dictionary = Route.search(g.s,g.world,shrine)
			check(route.status == "route", "reachable mine shrine seed %d floor %d" % [seed,floor_id])
			if route.status != "route": continue
			var previous: Vector2i = Vector2i(g.s.pos.round())
			for p: Vector2i in route.path:
				check(absi(p.x-previous.x)+absi(p.y-previous.y)==1,"cardinal path")
				check(Body.fits(g.s,Vector2(p)),"footprint fits")
				previous = p
			check(Vector2(previous).distance_to(Vector2(shrine)) <= 1.01,"adjacent shrine")
			if floor_id == 4:
				var first: Vector2i = route.path[0]
				var direct: Vector2i = (shrine - Vector2i(g.s.pos.round())).sign()
				check(not (direct.x != 0 and direct.y != 0) or first != Vector2i(g.s.pos.round()) + direct,"does not cut corners")
	g.move_to("dungeon","dungeon0",0,4)
	var goal: Vector2i = g.world.lookup("shrine").p
	var original: Dictionary = g.world.interior.cells.duplicate(true)
	for p: Vector2i in [goal+Vector2i.UP,goal+Vector2i.DOWN,goal+Vector2i.LEFT,goal+Vector2i.RIGHT]:
		if g.world.interior.cells.has(p): g.world.interior.cells[p].solid = true
	check(Route.search(g.s,g.world,goal).status == "unreachable","sealed goal safe fallback")
	g.world.interior.cells = original
	g.s.pos = Vector2(goal + Vector2i.DOWN)
	if Body.fits(g.s,g.s.pos): check(Route.search(g.s,g.world,goal).status == "arrived","adjacent arrival")
	# Following a cached route advances the first waypoint without a fresh search.
	g.move_to("dungeon","dungeon0",0,4)
	var follower := Route.new()
	goal = g.world.lookup("shrine").p
	var active: Dictionary = follower.guidance(g.s,g.world,goal,0.0)
	if active.status == "route" and active.path.size() > 1:
		var expected: Vector2i = active.path[1]
		var before := g.s.pos
		var first := Vector2(active.path[0])
		g.s.pos = before.lerp(first,0.51)
		var near_boundary: Dictionary = follower.guidance(g.s,g.world,goal,0.0)
		check(near_boundary.status == "route" and near_boundary.path[0] == Vector2i(first),"do not cut corner at rounded-cell boundary")
		g.s.pos = first
		var progressed: Dictionary = follower.guidance(g.s,g.world,goal,0.0)
		check(progressed.status == "route" and progressed.path[0] == expected,"following route advances waypoint")
	# Cached routes must react to a newly blocked waypoint without movement.
	g.move_to("dungeon","dungeon0",0,4)
	goal = g.world.lookup("shrine").p
	var guide := Route.new()
	var first_route: Dictionary = guide.guidance(g.s,g.world,goal,0.0)
	check(first_route.status == "route", "cached initial route")
	if first_route.status == "route":
		var first_step: Vector2i = first_route.path[0]
		g.world.interior.cells[first_step].solid = true
		var revised: Dictionary = guide.guidance(g.s,g.world,goal,0.0)
		check(revised.status != "route" or revised.path[0] != first_step, "blocked next step invalidates cache")
	g.move_to("dungeon","dungeon0",0,2)
	var another: Vector2i = g.world.lookup("shrine").p
	check(guide.guidance(g.s,g.world,another,0.0).status == "route", "floor change invalidates cache")
	# An L-shaped corridor with blocked inner corner must finish the current
	# waypoint before aiming at the turn, even after cell rounding changes.
	g.move_to("dungeon","dungeon0",0,4)
	var hall: Dictionary = {}
	for p: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(2,1),Vector2i(2,2)]:
		hall[p] = {"region":0,"ground":"stone","object":"","solid":false,"protected":false}
	g.world.interior.cells = hall
	g.s.pos = Vector2(1,0)
	var turn_guide := Route.new()
	var turn: Dictionary = turn_guide.guidance(g.s,g.world,Vector2i(2,3),0.0)
	check(turn.status == "route" and turn.path[0] == Vector2i(2,0),"L corridor route")
	g.s.pos = Vector2(1.51,-0.24)
	check(Body.fits(g.s,g.s.pos),"L corridor off-center position is valid")
	turn = turn_guide.guidance(g.s,g.world,Vector2i(2,3),0.0)
	check(turn.status == "route" and turn.path[0] == Vector2i(2,0),"L corridor holds waypoint before turn")
	g.s.pos = Vector2(2,0)
	turn = turn_guide.guidance(g.s,g.world,Vector2i(2,3),0.0)
	check(turn.status == "route" and turn.path[0] == Vector2i(2,1),"L corridor turns after centering")
	print("Guidance checks %d failures %d" % [checks,failures])
	quit(0 if failures == 0 else 1)
