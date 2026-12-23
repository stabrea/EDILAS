extends SceneTree
## In-memory service, using the same transaction, clock and rig as the taproom.
const Session = preload("res://core/session.gd")
const Cast = preload("res://pilgrimage3d/ensemble.gd")
const Field = preload("res://view/field.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
var game := Session.new()
var field := Field.new()
var cast := Cast.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<10: printerr("FAIL ",message)

func tick(frames: int, quiet := false) -> void:
	for i in frames:
		field.update_service(game.s,0.05)
		cast.sync(field,game.s,0,quiet,{})

func order(cmd: String, item := "") -> void:
	game.social.act(game.s,"bar:%d:%s:%s"%[game.s.social.inn.rev,cmd,item])

func run() -> void:
	root.add_child(cast)
	game.begin(1,1927,1)
	game.enter("tavern")
	game.social.served.connect(field.show_service)
	field._world = game.world
	field._grid.frame(Vector2.ZERO,true,Vector2(1280,720))
	var s := game.s
	var inn: Dictionary = s.social.inn
	s.minute = 1140
	s.pos = Vector2(0,0)
	var actors: Dictionary = cast._bodies
	var before := var_to_bytes([inn,s.bag,s.gold])
	tick(18)
	check(actors.has("harold") and actors.has("local_florist") and actors.has("local_woodman"),"evening company before stocking")
	var local: Figure = actors.local_florist.actor
	var sip := local._joints.cup.global_position
	tick(32)
	check(sip.distance_to(local._joints.cup.global_position)>0.15,"drinking over the paused counter")
	check(before==var_to_bytes([inn,s.bag,s.gold]),"locals never modify the ledger")
	s.trade({},{"stew":3,"ale":1})
	order("list","stew")
	order("list","ale")
	order("seat")
	tick(1)
	check(actors.patron0.pos.y>4.5,"guest walks in from entrance")
	for i in 80:
		tick(1)
		var p: Vector2 = actors.patron0.pos
		check(not game.world.tile(Vector2i(p.round())).solid,"aisle clear")
	check(actors.patron0.pos.is_equal_approx(Vector2(-3,1.36)),"Nell reaches her chair")
	var gold := s.gold
	order("serve","stew")
	tick(24)
	check(inn.today.covers==1 and s.gold>gold and inn.dirty==1,"real service settles")
	var nell: Figure = actors.patron0.actor
	check(nell._joints.spoon.visible,"Nell takes a spoonful")
	before = var_to_bytes([inn,s.bag,s.gold])
	tick(85)
	check(actors.has("patron0") and not nell._joints.spoon.visible,"Nell rises after her meal")
	tick(80)
	check(not actors.has("patron0"),"Nell leaves")
	check(before==var_to_bytes([inn,s.bag,s.gold]),"animation cannot pay again")
	order("server")
	order("seat")
	tick(1,true)
	check(actors.has("server") and not actors.has("local_woodman"),"Pip frees third table")
	var id := "patron%d"%inn.table
	check(actors[id].pos.is_equal_approx(Vector2(-3,1.36)),"reduced motion skips the walk")
	order("serve","ale")
	tick(1,true)
	var guest: Figure = actors[id].actor
	check(guest._joints.cup.visible and not guest._joints.spoon.visible,"ale uses a tankard")
	for action: String in ["eat","drink"]:
		for step: int in 31:
			guest.pose(0.1*step,0,action,step/30.0)
			var tool: MeshInstance3D = guest._joints.spoon if action=="eat" else guest._joints.cup
			var grip: Vector3 = guest._joints.wrist_r.global_transform*Figure.GRIP
			check((tool.global_transform*Figure.GRIP).distance_to(grip)<0.01,action+" hand contact")
			if step==15:
				var tip := tool.global_transform*(Figure.SPOON_POINT if action=="eat" else Figure.CUP_LIP)
				check(tip.distance_to(guest._head.global_transform*Vector3(0,-0.077,0.208))<0.01,"lip contact")
	order("list","stew")
	order("list","stew")
	order("seat")
	order("seat")
	order("seat")
	check(inn.waiting.size()==2,"three accepted orders")
	before = var_to_bytes([inn,s.bag,s.gold])
	var east := "patron%d"%inn.waiting[0].patron
	var window := "patron%d"%inn.waiting[1].patron
	for i in 100:
		tick(1)
		if actors.has(east) and actors.has(window):
			check(actors[east].pos.distance_to(actors[window].pos)>0.59,"staggered arrivals")
	check(actors[window].pos.is_equal_approx(Vector2(5,1.36)),"window table available")
	check(actors[east].pos.is_equal_approx(Vector2(3,1.36)),"east table available")
	check(before==var_to_bytes([inn,s.bag,s.gold]),"arrivals never change pending orders")
	order("attend","1")
	order("serve","stew")
	tick(1)
	check(actors[window].actor._joints.spoon.visible,"switch service keeps window guest")
	s.chapter = 3
	s.cycle = 1
	tick(1,true)
	check(actors.has("wanderer") and not actors.has("local_florist"),"Wanderer claims the far seat")
	var second := Session.new()
	second.begin(2,1447,1)
	second.enter("tavern")
	field.update_service(second.s,0.1)
	check(field._diners.is_empty() and field._service_clock==0.1,"no meals cross records")
	game.leave()
	field.update_service(s,0.1)
	check(field._diners.is_empty() and field._service_clock==0.0,"leaving clears the room")
	field.free()
	cast.free()
	print("Taproom ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
