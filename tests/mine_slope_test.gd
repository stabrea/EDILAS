extends SceneTree
## Sample the actual mesh, with no player state and no editor resources.
const Slope=preload("res://pilgrimage3d/mine_slope.gd")
var checks:=0
var issues:=0
var rays:=0

func expect(ok:bool,message:String)->void:
	checks+=1
	if ok:return
	if issues<8:printerr("FAIL ",message)
	issues+=1

func _initialize()->void:
	var model:=Slope.new()
	model.build()
	var count:=model.get_child_count()
	model.build()
	expect(model.get_child_count()==count,"building twice would duplicate the deck")
	var floor_mesh:=TriangleMesh.new()
	var bed:=model.get_node("Grade") as MeshInstance3D
	expect(floor_mesh.create_from_faces(bed.mesh.get_faces()),"grade has triangles")
	var panels:Dictionary={}
	var triangles:=bed.mesh.get_faces().size()/3
	for piece in model._panels:
		var faces:=piece.mesh.get_faces()
		for child:MeshInstance3D in piece.get_children():faces.append_array(child.mesh.get_faces())
		var shape:=TriangleMesh.new()
		expect(shape.create_from_faces(faces),"barrier "+str(piece.name))
		panels[piece]=shape
		triangles+=faces.size()/3
	expect(triangles<15000,"shaft triangle budget")
	var gap:=0.
	var previous:=.14
	for n in 357:
		var z:=lerpf(-1.615,-10.495,n/356.)
		var height:=Slope._level(z)
		var c:=Vector3(0,height,z)
		for side:int in [-1,1]:
			var rail:=c+Vector3.RIGHT*side*Slope.RAIL
			var hit:=floor_mesh.intersect_segment(rail+Vector3.UP*.3,rail-Vector3.UP*.3)
			expect(not hit.is_empty(),"missing rail at "+str(rail))
			if not hit.is_empty():
				gap=maxf(gap,absf(hit.position.y-(height+Slope._head(z))))
				expect(hit.position.y<previous+.0001,"rail slope reversal")
				previous=hit.position.y
		for x:float in [-.82,0.,.82]:
			var pt:=c+Vector3.RIGHT*x
			var hit:=floor_mesh.intersect_segment(pt+Vector3.UP*.3,pt-Vector3.UP*.3)
			expect(not hit.is_empty() and absf(hit.position.y-height)<.145,"missing stair support "+str(pt))
	for n in 90:
		for side:int in [-1,1]:
			var axis:=Vector3(side*Slope.RAIL,-4.,-10.505-n*.01)
			var hit:=floor_mesh.intersect_segment(axis+Vector3.UP*.3,axis-Vector3.UP*.3)
			expect(not hit.is_empty() and absf(hit.position.y+3.91)<.001,"missing flat rail at "+str(axis))
	expect(gap<.005,"rail and curve differ by "+str(gap))
	for station in 17:
		var z:=lerpf(-1.605,-10.43,station/16.)
		var feet:=Vector3(0,Slope._level(z),z)
		for x:float in [-.65,0.,.65]:
			var pt:=feet+Vector3.RIGHT*x
			for shape:TriangleMesh in panels.values():
				expect(shape.intersect_segment(pt,pt+Vector3.UP*2.7).is_empty(),"insufficient clearance at "+str(pt))
		for angle in 24:
			for pitch:float in [.16,.48,.78]:
				var direction:=Vector3(sin(angle*PI/12.)*cos(pitch),sin(pitch),cos(angle*PI/12.)*cos(pitch))
				var eye:=feet+Vector3.UP*1.18+direction*4.1
				eye.y=maxf(eye.y,Slope._level(eye.z)+.65)
				model.update_view(eye,feet,station*.37,false)
				for h:float in [.74,1.24,1.72]:
					rays+=1
					for section:MeshInstance3D in panels:
						if not section.visible:continue
						var point:=feet+Vector3.UP*h
						var hit:Dictionary=panels[section].intersect_segment(eye,point)
						if not hit.is_empty():
							expect(false,"blocked "+str([section.name,feet,eye,point,hit.position]))
							break
	var old:=model._lights[1].light_energy
	model.update_view(Vector3(0,1,-6),Vector3(0,-2,-6),3.,true)
	var quiet:=model._lights[1].light_energy
	model.update_view(Vector3(0,1,-6),Vector3(0,-2,-6),5.,true)
	expect(quiet>0. and quiet==model._lights[1].light_energy,"steady lighting under reduced motion")
	model.update_view(Vector3(0,1,-6),Vector3(0,-2,-6),5.,false)
	expect(model._lights[1].light_energy!=quiet and old>0.,"torch flame")
	model.free()
	print("Descent ",triangles," triangles, ",rays," lens rays, ",gap," m peak rail error, ",checks," checks, ",issues," failures")
	quit(int(issues>0))
