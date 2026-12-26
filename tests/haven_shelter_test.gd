extends SceneTree
const Session=preload("res://core/session.gd")
const Shelter=preload("res://community/rain_shelter.gd")
const Awning=preload("res://pilgrimage3d/haven_awning.gd")
const Terrain=preload("res://world/terrain.gd")
const Jobs=preload("res://pilgrimage3d/job_actions.gd")
var game:=Session.new()
var canvas:=Awning.new()
var camera:=Camera3D.new()
var checks:=0
var errors:=0

func verify(ok:bool,reason:String)->void:
	checks+=1
	if ok:return
	errors+=1
	if errors<12:printerr("FAIL weather ",reason)

func ray(p:Vector2)->bool:
	var a:=Vector3(p.x,1.91,p.y)
	for mesh:MeshInstance3D in canvas.roofs:
		var faces:=mesh.mesh.get_faces()
		for i in range(0,faces.size(),3):
			if Geometry3D.segment_intersects_triangle(a,a+Vector3(0,1.2,0),faces[i],faces[i+1],faces[i+2])!=null:return true
	return false

func reachable()->Dictionary:
	var visited:={Vector2i.ZERO:true}
	var q:Array[Vector2i]=[Vector2i.ZERO]
	var h:=0
	while h<q.size():
		var here:=q[h]
		h+=1
		for dir:Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
			var p:=here+dir
			if not Rect2i(-13,-8,24,16).has_point(p) or visited.has(p) or game.s.blocked(p):continue
			visited[p]=true
			q.append(p)
	return visited

func duty(weather:String)->void:
	var s:=game.s
	s.weather=weather
	canvas.sync(s,camera)
	verify(canvas.visible and canvas.roofs.size()==6,"weather cover built once")
	var seen:=reachable()
	var last:Dictionary={}
	var stations:Dictionary={}
	for t in 1440:
		s.minute=t
		game.world.schedule(s)
		var taken:Dictionary={}
		for actor:Dictionary in game.world.atlas.residents:
			var p:Vector2i=actor.p
			var from:Vector2i=last.get(actor.id,Terrain.ROUTINES[actor.id][1])
			if not seen.has(p) or taken.has(p) or not game.world.tile(p).protected or p.distance_squared_to(from)>1:
				verify(false,"%s %s %s to %s"%[actor.id,t,from,p])
			taken[p]=actor.id
			last[actor.id]=p
			stations[p]=actor.id
		verify(taken.size()==9,"all nine")
	verify(stations.size()==18,"all move between their two posts")
	for id:String in last:
		verify(last[id]==Terrain.ROUTINES[id][1],"dusk return "+id)
	for p:Vector2i in stations:
		for corner:Vector2 in [Vector2(.28,.28),Vector2(-.28,.28),Vector2(.28,-.28),Vector2(-.28,-.28)]:
			verify(ray(Vector2(p)+corner),"roof over shoulders "+str(p))
		verify(Shelter.covered(s,Vector3(p.x,0,p.y)) and not Shelter.covered(s,Vector3(p.x,4,p.y)),"rain cut "+str(p))
	s.minute=480
	game.world.schedule(s)
	for actor:Dictionary in game.world.atlas.residents:
		var adjacent:=false
		for dir:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var where:Vector2i=actor.p+dir
			if not seen.has(where) or stations.has(where):continue
			s.pos=Vector2(where)
			adjacent=s.near(actor.id) and game.candidates().has(actor)
			if adjacent:break
		verify(adjacent,"in reach "+actor.id)
		verify(game.interact(actor)!="","quest or talk "+actor.id)
		verify(Jobs.KITS.has(Shelter.duty(s,actor.id,"")),"duty "+actor.id)
	for spec:Array in Shelter.COVERS:
		for pole:Vector2 in spec[1]:
			verify(game.world.tile(Vector2i(pole.round())).solid,"pole anchored on existing obstacle "+str(pole))
	verify(Shelter.duty(s,"silas","fishing")=="mending" and Shelter.duty(s,"garrett","smith")=="lamp","tools change")

func scene_check()->void:
	game.begin(1,1927,1)
	game.s.weather="rain"
	game.world.schedule(game.s)
	var field:=preload("res://view/field.gd").new()
	field.use_3d=true
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	var scene:=field._scene
	verify(scene._awnings.visible and scene._awnings.roofs.size()==6,"field wet")
	verify(scene._cast._bodies.garrett.actor.work.duty=="lamp" and scene._cast._bodies.silas.actor.work.duty=="mending","live rain jobs")
	for actor:Dictionary in game.world.atlas.vendors+game.world.atlas.neighbors:
		verify(Shelter.covered(game.s,Vector3(actor.p.x,1.6,actor.p.y)),"Northgate rain clip "+actor.id)
	game.s.weather="clear"
	game.world.schedule(game.s)
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	verify(not scene._awnings.visible,"field cleared")
	field.free()

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	call_deferred("run")

func run()->void:
	root.add_child(canvas)
	root.add_child(camera)
	camera.position=Vector3(3,4,2)
	for seed_id:int in [1927,-11,0]:
		game.begin(1,seed_id,1)
		duty("rain")
		duty("storm")
		game.s.mode="room"
		canvas.sync(game.s,camera)
		verify(not canvas.visible,"hide inside")
		game.s.mode="field"
		for weather:String in ["clear","snow","fog","drizzle"]:
			game.s.weather=weather
			game.world.schedule(game.s)
			canvas.sync(game.s,camera)
			verify(not canvas.visible,"no dry tents")
			for actor:Dictionary in game.world.atlas.residents:
				verify(actor.p==Terrain.ROUTINES[actor.id][0],"dry day "+actor.id)
		game.begin(1,seed_id,1,null,false)
		game.s.weather="rain"
		game.world.schedule(game.s)
		canvas.sync(game.s,camera)
		verify(not canvas.visible,"old records")
		for actor:Dictionary in game.world.atlas.residents:
			verify(actor.p==Terrain.ROUTINES[actor.id][0],"legacy "+actor.id)
	scene_check()
	game.begin(1,1927,1)
	game.s.weather="storm"
	game.s.pos=Vector2(4.96,1.0)
	for i in Shelter.COVERS.size():
		var c:Vector2=Shelter.COVERS[i][0].get_center()
		camera.position=Vector3(c.x,2.36,c.y)
		canvas.sync(game.s,camera)
		verify(canvas.roofs[i].cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"clear lens inside roof")
		camera.position=Vector3(c.x,1.72,c.y)
		canvas.sync(game.s,camera)
		verify(canvas.roofs[i].cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"restore after lens leaves roof")
	camera.free()
	canvas.free()
	print("Haven rain ",checks," checks, ",errors," failures")
	quit(int(errors>0))
