extends SceneTree
## Walk a real Southbank route, including both door crossings and an
## archive restore in the kitchen. No forced positions or zone changes.
const Game = preload("res://main.gd")
const Road = preload("res://world/southbank.gd")
const Water = preload("res://journey/waterworks.gd")
const Stage = preload("res://pilgrimage3d/waterworks.gd")
const Body = preload("res://combat/space.gd")
const DT := 1.0/30.0
var game := Game.new()
var road := Road.new()
var checks := 0
var failures := 0
var frames := 0
var max_gap := 0.0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures < 8: printerr("FAIL pail doorway ",label," at ",game.s.mode," ",game.s.pos)
		failures += 1

func inspect() -> void:
	var scene := game.field._scene
	var pail := scene._waterworks
	var hero: Node3D = scene._cast.hero
	frames += 1
	expect(pail._carry and pail.is_visible_in_tree() and pail._bucket.visible and pail._contents.visible,"visible water and pail")
	expect(not hero._weapon.visible,"sword stowed")
	var palm: Vector3 = hero._hands[1].global_transform * Stage.HANDLE
	var bail: Vector3 = pail._bucket.global_transform * (Vector3.UP*.357)
	var gap := bail.distance_to(palm)
	max_gap = maxf(max_gap,gap)
	expect(gap < .001,"handle at palm")
	expect(Water.stage(game.s)==Water.CARRY and Water.amount(game.s)==7,"carried volume")
	expect(Body.fits(game.s,game.s.pos),"walkable cell")

func step(direction: Vector2, carrying: bool) -> void:
	var reply := game.session.step(DT,{"move":direction})
	expect(reply.is_empty(),"uninterrupted journey")
	if reply.is_empty(): game._threshold(DT,direction)
	game._render(DT)
	if carrying: inspect()

func walk(goal: Vector2i, carrying: bool) -> void:
	var route := road._route(game.s,Vector2i(game.s.pos.round()),goal)
	expect(not route.is_empty(),"route to "+str(goal))
	for cell: Vector2i in route:
		for i in 20:
			var delta := Vector2(cell)-game.s.pos
			if delta.length() < .065: break
			step(delta.normalized()*minf(1.0,delta.length()*7.0),carrying)
		if game.s.pos.distance_to(Vector2(cell)) >= .065:
			expect(false,"stuck en route to "+str(cell))
			return

func cross_door(direction: Vector2, destination: String) -> void:
	for i in 20:
		step(direction,true)
		if game.s.mode == destination: break
	expect(game.s.mode==destination,"crossed into "+destination)
	for i in 9: step(Vector2.ZERO,true)

func journey() -> void:
	walk(Vector2i(game.session.world.lookup("well").p)+Vector2i.DOWN,false)
	if failures: return
	for i in game.targets.size():
		if game.target.get("id")=="well": break
		game._action("next")
	game._action("interact")
	expect(game.stack==["story:water"],"ward comes first")
	if failures: return
	for i in 96: game._render(DT)
	game._select("go:water:well")
	game._render(DT)
	game._select("pail:draw:0")
	for i in 60: game._render(DT)
	expect(Water.amount(game.s)==8,"full household pail")
	game._select("pail:sip:1")
	for i in 80: game._render(DT)
	game._select("close")
	expect(not game.paused(),"free travel")
	if failures: return
	step(Vector2.ZERO,true)
	var porch := Vector2i(game.session.world.lookup("home").p)+Vector2i(0,2)
	walk(porch,true)
	if failures: return
	cross_door(Vector2.UP,"room")
	expect(game.s.place=="home","entered the farmhouse")
	if failures: return
	walk(Vector2i(0,-2),true)
	expect(Water.can_wash(game.s),"carried the water as far as the hearth")
	var position := game.s.pos
	expect(game.save(false),"saved in kitchen")
	var loaded := game.archive.read_slot(game.s.slot)
	expect(loaded!=null,"loaded kitchen save")
	if failures: return
	game.session.restore(loaded)
	game._activate()
	expect(game.s.place=="home" and game.s.pos.is_equal_approx(position),"resumed in place")
	inspect()
	walk(Vector2i(0,4),true)
	if failures: return
	cross_door(Vector2.DOWN,"field")
	expect(game.s.near("home") and game.s.story.get("water",false),"returned to porch with ritual flask")

func run() -> void:
	root.size = Vector2i(1280,720)
	game.testing = true
	game.touch_platform = true
	game.field.use_3d = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	game.session.begin(1,1927,0)
	game._activate()
	game.controls.reduced = false
	expect(game.archive._directory.begins_with("user://test_"),"disposable profile")
	if not failures: journey()
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Pail doorway ",frames," carry frames, maximum grip error ",max_gap," m, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
