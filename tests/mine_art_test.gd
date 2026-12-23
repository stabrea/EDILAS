extends SceneTree
## Test actual presentation against campaign state without a save directory.
const Session = preload("res://core/session.gd")
const Props = preload("res://pilgrimage3d/dungeon.gd")
const Drive = preload("res://pilgrimage3d/dungeon_drive.gd")
const Encounters = preload("res://combat/encounters.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL mine presentation ",label)
		failures+=1

func _initialize() -> void:
	run.call_deferred()

func triangles(scene: Node3D) -> int:
	var count := 0
	for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for i: int in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: int = vertices.size() if arrays[Mesh.ARRAY_INDEX]==null else arrays[Mesh.ARRAY_INDEX].size()
			count+=floori(n/3.0)
			check(n>0 and n%3==0 and part.get_aabb().position.is_finite() and part.get_aabb().size.is_finite(),"bounded mesh")
	return count

func run() -> void:
	var game := Session.new()
	game.begin(1,1927,1)
	var s := game.s
	var adit := game.world.lookup("dungeon0")
	s.story.arrivals.erase(0)
	var door := Props.make(adit,s)
	var outside := triangles(door)
	check(outside<8000 and door.find_children("*","MeshInstance3D",true,false).size()<=6,"gate budget")
	var works := door.get_child(0)
	var frame := works.get_child(0) as MeshInstance3D
	var bounds := frame.get_aabb()
	check(bounds.position.z< -1.7 and bounds.end.z>2.0,"gallery and rails extend on opposite sides of jambs")
	var hot := frame.mesh.surface_get_arrays(1)
	var sets := {}
	for v: Vector3 in hot[Mesh.ARRAY_VERTEX]:
		if v.z<0.0:
			sets[roundi(v.z*2.0)]=true
	check(sets.size()>=3,"lamps recede through tunnel")
	var ground := frame.mesh.surface_get_arrays(0)
	var track_ok := true
	for v: Vector3 in ground[Mesh.ARRAY_VERTEX]:
		if v.z>1.0 and absf(v.x)<0.54 and v.y>0.16:
			track_ok=false
	check(track_ok,"low threshold on approach")
	var wheel := works.get_node("WindingWheel") as MeshInstance3D
	check(wheel.get_aabb().size.z>0.46,"winding drum has depth")
	var weight := works.get_node("Counterweight") as Node3D
	var closed := weight.position.y
	check(works.get_node("Shutter").visible and not works.get_node("Approach").visible,"closed approach")
	s.story.arrivals[0]=true
	s.elapsed=1.0
	Props.sync(door,adit,s,Vector3.ZERO,0.0)
	check(not works.get_node("Shutter").visible and works.get_node("Approach").visible,"story opens passage")
	check(absf(wheel.rotation.z)>0.1 and weight.position.y<closed,"wheel pays rope out")
	var rope := works.get_node("LiftRope") as Node3D
	for j in 40:
		s.elapsed=j*0.23
		Props.sync(door,adit,s,Vector3.ZERO,0.0)
		check(rope.scale.y>0.0 and is_equal_approx(rope.position.y-rope.scale.y,weight.position.y+0.29),"visible cable tracks load")
	s.flags.reduced=true
	Props.sync(door,adit,s,Vector3.ZERO,0.0)
	check(is_zero_approx(wheel.rotation.z) and is_equal_approx(weight.position.y,closed),"still lift")
	var surfaces := door.find_children("*","GeometryInstance3D",true,false)
	for i: int in 16:
		s.elapsed+=0.11
		Props.sync(door,adit,s,Vector3.ZERO,0.0)
		check(wheel.rotation.z==0.0 and is_equal_approx(weight.position.y,closed),"reduced motion stable")
	check(door.find_children("*","GeometryInstance3D",true,false)==surfaces,"no rebuilding entrance")
	door.free()
	for anchor: Dictionary in game.world.anchors:
		if anchor.kind!="dungeon": continue
		var portal := Props.make(anchor,s)
		check(triangles(portal)<8000,"entry budget "+str(anchor.id))
		var index := int(str(anchor.id).trim_prefix("dungeon"))
		var outer := portal.get_child(0)
		s.unlocked=anchor.region
		s.story.arrivals.erase(index)
		Props.sync(portal,anchor,s,Vector3.ZERO,0.0)
		check(outer.get_node("Approach").visible==(index>=7),"optional arrival")
		s.story.arrivals[index]=true
		s.flags.erase("faction")
		Props.sync(portal,anchor,s,Vector3.ZERO,0.0)
		check(outer.get_node("Approach").visible==(index!=3),"regional briefing")
		portal.free()
	s.unlocked=0
	s.flags.reduced=false
	game.move_to("dungeon","dungeon0",0,1)
	var anchor := game.world.lookup("shrine")
	var stairs := game.world.lookup("stairs")
	var gate := Props.make(stairs,s)
	var lift := Props.make(anchor,s) as Drive
	root.add_child(lift)
	s.pos = Vector2(anchor.p)+Vector2(-1,1)
	check(gate.get_node("BladeLatch").visible and gate.get_node("ShrineLatch").visible,"both latches engaged")
	s.difficulty=0
	Props.sync(gate,stairs,s,Vector3.ZERO,0.0)
	check(not gate.get_node("BladeLatch").visible and gate.get_node("ShrineLatch").visible,"story removes combat latch")
	s.difficulty=1
	var start:float=lift.get_node("Basket").position.y
	game.puzzle.act(s,"move:0:3")
	Props.sync(lift,anchor,s,Vector3.ZERO,0.0)
	lift._process(0.18)
	var half:float=lift.get_node("Basket").position.y
	var drive:float=lift.get_node("Drum").rotation.z
	var pinion:float=lift.get_node("Pinion").rotation.z
	check(drive>0 and is_equal_approx(wrapf(pinion-PI/8.0+drive*1.5,-PI,PI),0.0),"gears mesh")
	check(half>start and half<start+0.336,"basket travels visibly")
	check(lift.get_node("ReturnWeight").position.y<1.37,"weight moves opposite")
	lift._process(0.2)
	check(is_equal_approx(lift.get_node("Basket").position.y,start+0.336) and not lift.is_processing(),"stops at brass mark")
	Props.sync(gate,stairs,s,Vector3.ZERO,0.0)
	check(gate.get_node("BladeLatch").visible and not gate.get_node("ShrineLatch").visible,"enemy still required")
	s.battle.cleared[Encounters.route(s)+"0/0"]=true
	Props.sync(gate,stairs,s,Vector3.ZERO,0.0)
	check(gate.get_node("Portal").visible and not gate.get_node("Seal").visible and not gate.get_node("BladeLatch").visible,"both gates cleared")
	gate.free()
	lift.free()
	game.move_to("dungeon","dungeon0",0,2)
	var post := game.world.lookup("mine_valve_0")
	var valve := Props.make(post,s)
	root.add_child(valve)
	await process_frame
	check(not valve.is_processing(),"valve posts never start the fluid tank motor")
	for i: int in 11:
		Props.sync(valve,post,s,Vector3(i*0.1,0,0),0.5)
		check(valve.get_node("Clear").visible==(i>=5),"clear rim")
		check(valve.get_node("Blocked").visible==(i<5),"blocked cross")
		check(valve.get_node("Flow").visible==(i>0),"water over grate")
	valve.free()
	game.move_to("dungeon","dungeon0",0,3)
	anchor = game.world.lookup("shrine")
	var tanks := Props.make(anchor,s) as Drive
	root.add_child(tanks)
	game.puzzle.act_station(s,"mine_tank_fill_big")
	Props.sync(tanks,anchor,s,Vector3.ZERO,0.0)
	tanks._process(0.18)
	check(is_equal_approx(tanks.get_node("Fluid1").scale.y,2.5),"flow follows water")
	game.puzzle.act_station(s,"mine_tank_big_to_small")
	Props.sync(tanks,anchor,s,Vector3.ZERO,0.0)
	tanks._process(0.4)
	check(is_equal_approx(tanks.get_node("Fluid0").scale.y,3.0) and is_equal_approx(tanks.get_node("Fluid1").scale.y,2.0),"rapid pour lands on actual level")
	s.flags.reduced=true
	game.puzzle.act_station(s,"mine_tank_empty_small")
	Props.sync(tanks,anchor,s,Vector3.ZERO,0.0)
	check(not tanks.is_processing() and not tanks.get_node("Fluid0").visible,"immediate drain")
	tanks.free()
	var peak := 0
	for index in range(1,6):
		game.move_to("dungeon","dungeon0",0,index)
		var network := Props.dressing(game.world,s)
		peak = maxi(peak,triangles(network))
		check(network.get_child_count()==2,"two dressing batches")
		network.free()
	print("Headframe ",outside," triangles, busiest dressing ",peak)
	print("Mine art ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
