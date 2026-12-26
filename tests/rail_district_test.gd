extends SceneTree
## Drive campaign movement along both circuits. A saved pedestrian must
## return to the same pavement and be able to walk home from the far bank.
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Skyline=preload("res://pilgrimage3d/skyline.gd")
const Rainmarket=preload("res://pilgrimage3d/rainmarket.gd")
const Streets=preload("res://pilgrimage3d/district_streets.gd")
const Body=preload("res://combat/space.gd")
var count:=0
var failures:=0

func check(ok:bool,label:String)->void:
	count+=1
	if not ok:
		failures+=1
		if failures<=12:printerr("FAIL streets ",label)

func _initialize()->void:
	run.call_deferred()

func walk(g:Session,target:Vector2)->bool:
	for step in 560:
		var delta:=target-g.s.pos
		if delta.length()<.062:return true
		var previous:=g.s.pos
		g.step(1./60.,{"move":delta.normalized()})
		if previous==g.s.pos:return false
	return false

func survey(scene:Node3D,g:Session,port:bool)->void:
	var paths:=Streets.cells(port)
	var supported:Dictionary={}
	var obstacles:Dictionary={}
	# Check the actual triangles of the road and bridge meshes. A collider
	# without a matching deck would otherwise pass a movement-only test.
	var paths_to_mesh:=["FarBank/Lights","Waterfront/Structure","Paving/Structure"] if port else ["Below/Lights","Concourse/Structure"]
	for key:String in paths_to_mesh:
		var model:=scene.get_node(key) as MeshInstance3D
		var arrays:=model.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for v in verts:
			if v.y<.07 or v.y>1.84:continue
			var xz:=Vector2(v.x,v.z)
			if xz.distance_to(xz.round())<.25:obstacles[Vector2i(xz.round())]=v
		for i in range(0,indices.size(),3):
			var a:=verts[indices[i]]
			var b:=verts[indices[i+1]]
			var c:=verts[indices[i+2]]
			if absf(a.y)>.055 or absf(b.y)>.055 or absf(c.y)>.055:continue
			if absf((b-a).cross(c-a).y)<.001:continue
			var lo:=a.min(b).min(c)
			var hi:=a.max(b).max(c)
			for x in range(ceili(lo.x),floori(hi.x)+1):
				for z in range(ceili(lo.z),floori(hi.z)+1):
					var v:=Vector2(x,z)
					if Geometry2D.point_is_inside_triangle(v,Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)):
						supported[Vector2i(x,z)]=true
	for p in paths:
		check(Body.fits(g.s,Vector2(p)) and g.s.tile(p).protected,"unsafe "+str(p))
		check(supported.has(p),"no paving at "+str(p))
		check(not obstacles.has(p),"intrusion at "+str(p)+" "+str(obstacles.get(p)))
	print(g.s.place," ",paths.size()," extended cells")

func run()->void:
	quit(1)
	for port:bool in [false,true]:
		var g:=Session.new()
		g.begin(1,1927,1)
		var zone:="rainmarket" if port else "skyline"
		check(g.cross(zone),"enter "+zone)
		var scene:Node3D=Rainmarket.new() if port else Skyline.new()
		root.add_child(scene)
		survey(scene,g,port)
		var stops:=[Vector2(0,1),Vector2(14,1),Vector2(14,-4),Vector2(14,18),Vector2(8,18),Vector2(8,11),Vector2(8,18),Vector2(-14,18),Vector2(-8,18),Vector2(-8,11),Vector2(-8,18),Vector2(0,18),Vector2(0,4)] if port else [Vector2(0,1),Vector2(-15,1),Vector2(-15,20),Vector2(15,20),Vector2(15,1),Vector2(0,1),Vector2(0,20),Vector2(0,4)]
		for target:Vector2 in stops:
			var reached:=walk(g,target)
			check(reached,"walk to "+str(target)+" stopped at "+str(g.s.pos))
			if not reached:break
			scene.call("sync",g.s,false)
			var surface:=scene.get_node("FarBank/Lights" if port else "Below/Lights") as MeshInstance3D
			var material:=surface.material_override as ShaderMaterial
			check(material.get_shader_parameter("walker")==g.s.pos,"camera cutaway follows walker")
			if target==stops[3]:
				var db:=Archive.new("district_walk",true)
				var data:Dictionary={}
				for key:String in db._types:data[key]=g.s.get(key)
				var saved:=db._hydrate(db._encode(1,1,var_to_bytes(data)),1)
				check(saved!=null and saved.pos==g.s.pos,"reload on far bank")
				if saved:g.restore(saved)
		check(g.s.near("exit"),"return to Haven gate")
		check(g.s.blocked(Vector2i(3,10) if port else Vector2i(0,22)),"closed edge")
		scene.free()
	print("District walks ",count," checks, ",failures," failures")
	quit(int(failures!=0))
