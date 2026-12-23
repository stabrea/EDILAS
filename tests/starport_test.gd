extends SceneTree
## Geometry, orientation, accessibility and record isolation, no archive access.
const Port = preload("res://pilgrimage3d/starport.gd")
const State = preload("res://core/state.gd")
var checks := 0
var failed := 0

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",why)
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d=true
	viewport.size=Vector2i(1280,720)
	root.add_child(viewport)
	var camera:=Camera3D.new()
	viewport.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=11.6
	camera.far=86.0
	var focus:=Vector3(0,1.48,1.35)
	camera.look_at_from_position(focus+Vector3(.584,.565,.584)*32.0,focus)
	camera.make_current()
	var now:=Time.get_ticks_usec()
	var port := Port.new()
	viewport.add_child(port)
	var s:=State.new()
	s.mode="room"
	s.place="starport"
	s.pos=Vector2(0,3)
	var original := s.flags.duplicate(true)
	port.sync(s,false)
	print("Build: ",Time.get_ticks_usec()-now," us")
	check(s.flags==original and s.pos==Vector2(0,3),"view does not change records")
	check(port._panels.size()==3 and port._bodies.size()==3,"three instruments and three globes")
	check(port._panels[0].position==Vector3(0,0,-3) and port._panels[1].position==Vector3(-4,0,-2) and port._panels[2].position==Vector3(4,0,-2),"instruments match legal anchors")
	var surface := port.get_node("Masonry") as MeshInstance3D
	var span := surface.mesh.get_aabb()
	check(span.position.x<=-6.5 and span.end.x>=6.5 and span.position.z<=-4.5 and span.end.z>=4.5,"no missing floor")
	var pieces:=port.find_children("*","MeshInstance3D",true,false)
	var triangles:=0
	for mesh: MeshInstance3D in pieces:
		check(mesh.mesh!=null and mesh.mesh.get_surface_count()==1,"one batch per surface")
		for i: int in mesh.mesh.get_surface_count():
			var data:=mesh.mesh.surface_get_arrays(i)
			var count: int = data[Mesh.ARRAY_INDEX].size() if data[Mesh.ARRAY_INDEX]!=null else data[Mesh.ARRAY_VERTEX].size()
			triangles+=floori(count/3.0)
			check(count%3==0 and count>0,"indexed triangle count")
			for point: Vector3 in data[Mesh.ARRAY_VERTEX]:
				check(point.is_finite(),"valid vertices")
	print("Budget: ",triangles," triangles, ",pieces.size()," surfaces")
	check(triangles<26000 and pieces.size()<=20,"mobile budget")
	var styles := []
	var sun_positions := []
	for stop in 3:
		s.flags.sky_destination=stop
		for shape: Vector2i in [Vector2i(1280,720),Vector2i(1680,720),Vector2i(1280,1150)]:
			viewport.size=shape
			port.sync(s,false)
			for body: MeshInstance3D in port._bodies:
				var at:=camera.unproject_position(body.global_position)/Vector2(shape)
				check(Rect2(0,0,1,.5).has_point(at),"sky framing "+str([shape,at]))
				check(not camera.is_position_behind(body.global_position),"valid depth")
		styles.append(port._beacon.light_color)
		sun_positions.append(port._bodies[2].position)
	check(styles[0]!=styles[1] and styles[1]!=styles[2] and styles[0]!=styles[2],"distinct location lighting")
	check(sun_positions[0]!=sun_positions[1] and sun_positions[2]!=sun_positions[0],"destination changes sky")
	s.flags.sky_destination="invalid"
	port.sync(s,false)
	check(port._stop==0,"malformed destination falls back")
	for stationary in [false,true]:
		var start := Time.get_ticks_usec()
		port.sync(s,stationary)
		var before := [port._axis.transform,port._lens.transform,port._dish.transform,port._visitor.transform]
		for i: int in 180:
			s.elapsed += 1.0/60
			port.sync(s,stationary)
		var after := [port._axis.transform,port._lens.transform,port._dish.transform,port._visitor.transform]
		for k in before.size():
			check((before[k]==after[k])==stationary,"reduced motion "+str(k))
		print("sync mean ",(Time.get_ticks_usec()-start)/180.0," us")
	for item in port._panels:
		s.pos = Vector2(item.position.x-1,item.position.z-1)
		port.sync(s,false)
		check(not item.visible,"actor behind instrument")
		s.pos += Vector2(2,2)
		port.sync(s,false)
		check(item.visible,"actor at front")
	check(port.find_children("*","MeshInstance3D",true,false).size()==pieces.size(),"no growth across flights")
	viewport.queue_free()
	await process_frame
	print("Starport ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
