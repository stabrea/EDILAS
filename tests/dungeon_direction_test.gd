extends SceneTree
const Game = preload("res://main.gd")
const Route = preload("res://journey/path_guidance.gd")
var g := Game.new()
var failures := 0
var checks := 0
func check(v: bool, what: String) -> void:
	checks += 1
	if not v:
		failures += 1
		printerr("DUNGEON DIRECTION FAIL ", what)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	g.testing = true
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.session.begin(1,1927,0)
	g._activate()
	g.session.move_to("dungeon","dungeon0",0,4)
	var s = g.s
	var shrine: Vector2i = g.session.world.lookup("shrine").p
	var route: Dictionary = Route.search(s,g.session.world,shrine)
	check(route.status == "route", "floor 4 has route")
	g._render(0.1)
	if route.status == "route":
		var expected: Vector2 = (g.field.project(Vector2(route.path[0])) - g.field.project(s.pos)).normalized()
		check(g.hud._goal.normalized().distance_to(expected) < 0.001,"arrow points to passage waypoint")
		check(g.hud._target.contains("passages") and g.hud._target.contains("direct"),"route and distance are labelled")
	for p: Vector2i in [shrine+Vector2i.UP,shrine+Vector2i.DOWN,shrine+Vector2i.LEFT,shrine+Vector2i.RIGHT]:
		if g.session.world.interior.cells.has(p): g.session.world.interior.cells[p].solid = true
	g._render(0.5)
	check(g.hud._target.contains("straight line"),"unreachable direction labelled")
	var direct: Vector2 = (g.field.project(Vector2(shrine)) - g.field.project(s.pos)).normalized()
	check(g.hud._goal.normalized().distance_to(direct) < 0.001,"fallback vector remains direct")
	g.music.shutdown()
	await create_timer(0.3).timeout
	g.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("DUNGEON DIRECTION ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
