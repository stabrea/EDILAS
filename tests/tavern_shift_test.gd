extends SceneTree
## Real shift actions with disposable sessions and the live tavern cast.
const Session = preload("res://core/session.gd")
const Field = preload("res://view/field.gd")
const Cast = preload("res://pilgrimage3d/ensemble.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
var game := Session.new()
var field := Field.new()
var cast := Cast.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<10: printerr("FAIL ",what)

func act(cmd: String, item := "") -> void:
	game.social.act(game.s,"bar:%d:%s:%s"%[game.s.social.inn.rev,cmd,item])

func tick(n := 1, still := false) -> void:
	for i in n:
		field.update_service(game.s,0.05)
		cast.sync(field,game.s,0.0,still,{})

func enter() -> void:
	game = Session.new()
	game.begin(1,1927,1)
	game.enter("tavern")
	game.social.served.connect(field.show_service)
	field._world = game.world
	field._grid.frame(Vector2.ZERO,true,Vector2(1280,720))
	game.s.pos = Vector2.ZERO
	game.s.gold = 100
	game.s.trade({},{"stew":4})
	for i in 4: act("list","stew")
	tick(2)

func snapshot() -> PackedByteArray:
	return var_to_bytes([game.s.social.inn,game.s.bag,game.s.gold,game.s.minute])

func run() -> void:
	root.add_child(cast)
	enter()
	act("server")
	tick(2)
	var pip: Figure = cast._bodies.server.actor
	var bread: MeshInstance3D = pip.get_node("Bread")
	var board: MeshInstance3D = pip.get_node("Board-3")
	check(bread.visible and not board.visible,"ready at counter")
	act("seat")
	var before := snapshot()
	var carried := false
	var dropped := false
	var furthest := 0.0
	for i in 180:
		tick()
		var p: Vector2 = cast._bodies.server.pos
		check(not game.world.tile(Vector2i(p.round())).solid,"Pip avoids furniture "+str(p))
		if bread.visible and p.y>0.0:
			carried = true
			for side: int in [-1,1]:
				var hand: Node3D = pip._joints.wrist_r if side>0 else pip._joints.wrist_l
				var grip := hand.global_transform*Figure.GRIP
				furthest = maxf(furthest,grip.distance_to(bread.global_transform*Vector3(side*0.17,0.05,0)))
		if board.visible:
			if not dropped: print("Bread at ",(i+1)*0.05," seconds")
			dropped = true
			check(board.position.is_finite() and board.global_position.distance_to(Vector3(-2.66,0.785,2.2))<0.01,"board stays on table during return")
	check(carried and furthest<0.01,"two hands hold tray "+str(furthest))
	check(dropped and bread.visible and pip.position.z< -1.7,"served and returned")
	check(snapshot()==before,"no simulated transaction")
	act("serve","stew")
	tick(110)
	check(not board.visible,"table cleared on departure")
	act("seat")
	tick(20)
	act("refuse")
	tick(60)
	check(not board.visible and pip.position.z< -1.7,"canceled order returns")
	act("seat")
	act("seat")
	act("seat")
	tick(1,true)
	check(board.visible and pip.get_node("Board3").visible and pip.get_node("Board5").visible,"still mode places three boards")
	check(pip.position.z< -1.7,"still mode skips route")
	enter()
	check(not cast._bodies.has("server"),"no staff cross records")
	act("server")
	for i in 3: act("seat")
	before = snapshot()
	var safe := true
	for i in 700:
		tick()
		var pos: Vector2 = cast._bodies.server.pos
		safe = safe and not game.world.tile(Vector2i(pos.round())).solid
	pip = cast._bodies.server.actor
	check(safe and snapshot()==before,"all delivery paths avoid furniture and preserve the inn")
	check(pip.get_node("Board-3").visible and pip.get_node("Board3").visible and pip.get_node("Board5").visible,"Pip delivers to every occupied table")
	enter()
	act("seat")
	act("serve","stew")
	tick(3)
	act("cleaner")
	tick(6)
	var ada: Figure = cast._bodies.cleaner.actor
	var cloth: MeshInstance3D = ada.get_node("Cloth")
	check(cloth.visible and game.s.social.inn.dirty==0,"new cleaner handles backlog")
	var start := cloth.position
	before = snapshot()
	tick(8)
	check(cloth.position.distance_to(start)>0.04,"scrubbing motion")
	tick(50)
	check(not cloth.visible and before==snapshot(),"one cycle per dirty dish")
	act("seat")
	act("serve","stew")
	tick(3)
	check(cloth.visible and game.s.social.inn.dirty==0,"automatic washing on next receipt")
	tick(1,true)
	check(not cloth.visible,"still mode skips scrubbing")
	field.free()
	cast.free()
	print("Taproom shift ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
