extends SceneTree
## Reachability, old records, physical rim contact and camera movement.
const Game=preload("res://main.gd")
const Shore=preload("res://world/stellar_shore.gd")
const Ice=preload("res://pilgrimage3d/lys_surface.gd")
const Walk=preload("res://world/moon_walk.gd")
var checks:=0
var errors:=0
var game:=Game.new()

func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		if errors<8:printerr("FAIL sky route ",note)
		errors+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		game.free()
		quit(2)
		return
	run.call_deferred()

func route(moon:bool)->void:
	var key:="moon_walk" if moon else "starport"
	var s:=game.s
	s.flags.sky_destination=1
	game.session.move_to("room",key,0,1,Vector2(0,3))
	game.field.orbit.reset_view(true)
	game._render(.02)
	var cells:Dictionary=game.session.world.interior.cells.duplicate()
	if moon:
		# The wilderness is sparse. Exercise a finite corridor through its
		# actual tile lookup instead of considering allocated cells only.
		for site:Vector2i in Walk.SITES:
			for z:int in range(site.y,1):
				var p:=Vector2i(0,z)
				cells[p]=game.session.world.tile(p)
			for x:int in range(mini(0,site.x),maxi(0,site.x)+1):
				var p:=Vector2i(x,site.y)
				cells[p]=game.session.world.tile(p)
	var n:=0
	var seen:Dictionary={Vector2i(0,3):true}
	var queue:Array[Vector2i]=[Vector2i(0,3)]
	for p:Vector2i in cells:
		if not cells[p].solid:n+=1
		if moon:
			check(not s.blocked(p) or p in preload("res://world/crossings.gd").TARGETS,"only the instruments block the ice")
		else:
			check(Shore.walkable(p,false),"all floor cells lie on the visible pier")
	for z:int in range(-4,5):
		for x:int in range(-6,7):
			check(cells.has(Vector2i(x,z)),"old footprint retained")
	while queue:
		var p:Vector2i=queue.pop_back()
		for v:Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
			var q:=p+v
			if not seen.has(q) and cells.has(q) and not cells[q].solid:
				seen[q]=true
				queue.append(q)
	print(key," surface ",cells.size()," passable ",n," connected ",seen.size())
	check(n==seen.size() and n>=(340 if moon else 172),"all new tiles reachable")
	var stage:=game.field._scene
	var camera:=stage.camera
	var scenery:=stage._dressing
	var depth:=0.0
	var height:=0.0
	if moon:
		var stone:=scenery.get_node("Highlands") as MeshInstance3D
		var data:=stone.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		check(points.size()>=Ice.SIDE*Ice.SIDE and points.size()<=Ice.SIDE*Ice.SIDE+22*22*6,"bounded ice grid")
		for p:Vector3 in points:
			var d:=Vector2(p.x,p.z)
			if d.length()<=11.0:
				check(p.y<=0 and p.y>-.08,"level landing surface")
			else:
				depth=minf(depth,p.y)
				height=maxf(height,p.y)
				check(p.y> -10 and p.y<10 and p.is_finite(),"traversable relief")
		for site:Vector2i in Walk.SITES:
			check(seen.has(site),"both survey sites connected")
		check(depth< -2.0 and height>1.0,"high ridges and ravine")
		print("Outer relief range ",depth," to ",height)
	var before:=s.flags.duplicate(true)
	for p:Vector2i in seen:
		if absi(p.x)<=6 and absi(p.y)<=4:continue
		s.pos=Vector2(p)
		game._render(.016)
		check(camera.is_position_in_frustum(Vector3(p.x,1.54,p.y)),"rim stays framed "+str(p))
		check(game.field.unproject(game.field.project(s.pos)).distance_to(s.pos)<.001,"all rim positions pickable")
	for i:int in 12:
		game.field.orbit.drag(Vector2(1280.0/12.0,260 if i%2==0 else -260),Vector2(1280,720))
		game.field.orbit.magnify(30.0 if i%2==1 else .01)
		game._render(.05)
		if moon:
			var sky:=scenery.get_node("Haven") as Node3D
			check(sky.global_transform.is_finite(),"astronomical backdrop rotates")
		check(not camera.is_position_behind(Vector3(s.pos.x,1.5,s.pos.y)),"pilot visible on orbit")
	check(before==s.flags,"presentation leaves survey state alone")
	s.pos=Vector2(-8,2) if moon else Vector2(7,1)
	check(game.save(false),"new rim checkpoint")
	var restored:=game.archive.read_slot(1)
	check(restored!=null and restored.place==key and restored.pos.is_equal_approx(s.pos),"shore position survives archive")

func run()->void:
	game.testing=true
	root.add_child(game)
	await process_frame
	game.field.use_3d=true
	game.session.begin(1,1927,1)
	game._activate()
	game.set_process(false)
	game.set_physics_process(false)
	route(false)
	route(true)
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Horizon ",checks," checks, ",errors," failures")
	quit(int(errors>0))
