extends SceneTree
## Same blue bowl, in the home and on the street. No reads of player records.
const Game=preload("res://main.gd")
const Water=preload("res://journey/waterworks.gd")
const Body=preload("res://combat/space.gd")
const South=preload("res://world/southbank.gd")
const DT:=1./30.
var game:=Game.new()
var checks:=0
var failures:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	create_timer(22.).timeout.connect(func():quit(1))
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	if failures<8:printerr("FAIL basin ",label)
	failures+=1

func run()->void:
	root.size=Vector2i(1280,720)
	game.testing=true
	game.touch_platform=true
	game.field.use_3d=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	if not game.archive._directory.begins_with("user://test_"):quit(2);return
	game.session.begin(1,1927,0)
	game._activate()
	await household()
	recovery()
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Blue basin ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func household()->void:
	var s:=game.s
	var session:=game.session
	var scene:=game.field._scene
	var art:=scene._waterworks
	session.move_to("field","",0,1,Vector2(3,2))
	session.interact(session.world.lookup("well"))
	game._render(DT)
	for action in ["pail:draw:0","pail:sip:1"]:session.water.act(s,action)
	check(Water.amount(s)==7,"carrying one short of full")
	var peak:=0.
	for i in 12:
		s.pos.x+=.06
		game._render(DT)
		peak=maxf(peak,art._pendulum.length())
		check(art._contents.global_basis.y.is_equal_approx(Vector3.UP),"free surface horizontal")
		check(art._bucket.global_position.y>0.05 and art._bucket.global_position.y<.9,"pail clear of ground")
		check((art._bucket.global_transform*(.357*Vector3.UP)).distance_to(scene._cast.hero._hands[1].global_transform*art.HANDLE)<.001,"moving palm on swinging bail")
	check(peak>.02 and peak<=.15501,"bounded inertial swing")
	s.battle.guard=true
	for i in 8:
		game._render(DT)
		check(art._stowed and art._bucket.is_visible_in_tree() and art._cover.visible,"covered on belt during guard")
		check(Water.amount(s)==7,"stowing preserves volume")
	s.battle.guard=false
	for i in 8:game._render(DT)
	check(art._carry and not art._cover.visible and art._strap==0.,"back in hand")
	game.controls.reduced=true
	s.pos.x+=.08
	game._render(DT)
	check(art._pendulum==Vector2.ZERO,"no swing on reduced motion")
	game.controls.reduced=false
	var porch:=Vector2(South.PLOTS.home)+Vector2(0,2)
	s.pos=porch
	s.facing=Vector2.UP
	for i in 6:game._render(DT)
	var room:Node3D=scene._objects.home.node.room
	var cabinet:=room.get_node_or_null("BlueWashstand") as Node3D
	check(cabinet!=null and cabinet.is_visible_in_tree(),"visible from the street")
	if not cabinet:return
	var bowl:=cabinet.get_node("BasinWater") as MeshInstance3D
	var table:=cabinet.get_node("Basin") as MeshInstance3D
	var fixed:=Vector3(Water.STAND.x,0.,Water.STAND.y)
	check(cabinet.position.is_equal_approx(fixed),"fixed in the floor plan")
	check(not bowl.visible,"nothing poured yet")
	check(table.mesh==art._stand.mesh,"same geometry as closeup")
	for v:Vector3 in table.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var offset:=cabinet.transform*v
		check(Vector2i(Vector2(offset.x,offset.z).round())==Water.BASIN_CELL,"fits the occupied cell")
	session.enter("home")
	game._render(DT)
	check(s.place=="home" and cabinet.is_visible_in_tree(),"cabinet remains at entry")
	check(Body.fits(s,Water.STANCE) and not Body.fits(s,Water.STAND),"walkable stance, solid table")
	check(cabinet.global_position.distance_to(fixed)<.022,"actual location")
	s.pos=Water.STANCE
	game._render(DT)
	check(Water.can_wash(s),"reachable from stance")
	game._open("water:wash")
	game._render(DT)
	check(not cabinet.visible and art._stand.is_visible_in_tree(),"one active stand")
	check(art._stand.global_position.distance_to(cabinet.global_position)<.022,"same focus position")
	game._select("pail:pour:2")
	for i in 54:game._render(DT)
	var height:=art._bowl.position.y
	game._select("close")
	game._render(DT)
	check(cabinet.is_visible_in_tree() and bowl.visible and not art.visible,"blue bowl stays on display")
	check(is_equal_approx(height,bowl.position.y),"same fill level after close")
	var fixed_level:=bowl.global_position
	for i in 24:
		game.field.orbit.drag(Vector2(1280./24.,0),Vector2(1280,720))
		game.field.orbit.advance(DT,true)
		game._render(DT)
		check(cabinet.is_visible_in_tree() and bowl.global_position.is_equal_approx(fixed_level),"does not orbit with the viewer")
	check(game.save(false),"isolated home checkpoint")
	session.restore(game.archive.read_slot(1))
	game._activate()
	game._render(DT)
	var saved:=scene._farm.room.get_node("BlueWashstand/BasinWater") as MeshInstance3D
	check(saved.is_visible_in_tree() and saved.global_position.is_equal_approx(fixed_level),"filled basin restored in place")
	session.leave()
	game._render(DT)
	var outdoor:Node3D=scene._objects.home.node.room.get_node("BlueWashstand/BasinWater")
	check(outdoor.is_visible_in_tree() and is_equal_approx(outdoor.position.y,height),"filled basin visible after leaving")
	session.enter("home")
	game.s.pos=Water.STANCE
	session.water.act(game.s,"pail:wash:3")
	game._render(DT)
	check(not scene._farm.room.get_node("BlueWashstand/BasinWater").visible,"wash empties the visible bowl")
	check(Water.amount(game.s)==0 and game.s.story.water,"ritual flask remains")

func recovery()->void:
	for south in [false,true]:
		for point:Vector2 in [Vector2(-1,-4),Vector2(-1.66,-3.41),Vector2(-1,-3),Vector2(-2,-4)]:
			game.session.begin(2,1927,0,null,south)
			game.session.move_to("room","home",0)
			var old:=game.session.s
			old.pos=point
			var state:Dictionary={}
			for key:String in game.archive._types:state[key]=old.get(key)
			var loaded:=game.archive._hydrate(game.archive._encode(2,1,var_to_bytes(state)),2)
			check(loaded!=null,"legacy position still accepted")
			if not loaded:continue
			game.session.restore(loaded)
			check(Body.fits(loaded,loaded.pos),"unblocked after loading")
			var trapped:bool=south and point.x> -1.7 and point.y< -3.4
			check(loaded.pos==(Water.STANCE if trapped else point),"only release a player covered by the new stand")
