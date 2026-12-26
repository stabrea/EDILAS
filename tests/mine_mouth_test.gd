extends SceneTree
## Test passage clearance against the model itself. Local +Z points along
## the paved approach, and -Z goes towards the first descending sleeper.
const Session=preload("res://core/session.gd")
const Terrain=preload("res://pilgrimage3d/terrain.gd")
const Mouth=preload("res://pilgrimage3d/dungeon_entrances.gd")
var checks:=0
var errors:=0
var faces:Dictionary={}

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<10:printerr("FAIL adit ",label)

func clear(root:Node3D,a:Vector3,b:Vector3)->bool:
	for part:MeshInstance3D in root.get_children():
		if not part.visible:continue
		var to_local:=part.transform.affine_inverse()
		var p:=to_local*a
		var q:=to_local*b
		if part.get_aabb().intersects_segment(p,q)==null:continue
		var mesh:=part.mesh
		if not faces.has(mesh):faces[mesh]=mesh.get_faces()
		var tris:PackedVector3Array=faces[mesh]
		for i in range(0,tris.size(),3):
			if Geometry3D.segment_intersects_triangle(p,q,tris[i],tris[i+1],tris[i+2])!=null:
				return false
	return true

func exposure(game:Session)->void:
	var street:Dictionary={}
	var nearby:=Vector2i(1,0)
	for cell:Vector2i in [Vector2i(1,-1),Vector2i(1,-2),nearby]:
		var batch:=Terrain.build(game.world,game.s,Rect2i(cell*8,Vector2i(8,8)))
		street[cell]=batch
	var all_same:Mesh=street[Vector2i(1,-1)].mesh
	for weather:String in ["rain","storm","clear","snow"]:
		game.s.weather=weather
		Terrain.apply_climate(street,game.s)
		var cover:ShaderMaterial=street[nearby].get_active_material(0)
		Terrain.expose_mine(street,true)
		for cell:Vector2i in Terrain.ADIT_TILES:
			var cut:ShaderMaterial=street[cell].get_active_material(0)
			expect(cut!=cover and cut.get_meta("ground_paint")==cover,"only affected chunks get aperture")
			expect(cut.get_shader_parameter("open_mine")==true,"opening enabled")
		expect(street[nearby].get_active_material(0)==cover,"approach unchanged")
		Terrain.expose_mine(street,false)
		for cell:Vector2i in Terrain.ADIT_TILES:
			expect(street[cell].get_active_material(0)==cover,"surface returned")
		expect(street[Vector2i(1,-1)].mesh==all_same,"no rebuild or ground loss")
	for tile:MeshInstance3D in street.values():tile.free()

func _initialize()->void:
	var game:=Session.new()
	game.begin(1,1927,0)
	var s:=game.s
	exposure(game)
	var anchor:=game.world.lookup("dungeon0")
	s.story.arrivals.erase(0)
	var root:=Mouth.make(anchor,s)
	var main:=root.get_child(0) as MeshInstance3D
	var full:=main.mesh
	var shape:=root.get_children()
	var down:=Vector3(0,1.2,-2.)
	var up:=Vector3(0,1.2,1.8)
	expect(not clear(root,up,down),"unbriefed shutter is solid")
	s.story.arrivals[0]=true
	Mouth.sync(root,anchor,s)
	for x in [-.78,-.51,-.33,0.,.33,.51,.78]:
		for level in range(2,26):
			var lane:=Vector3(x,level*.1,0.)
			expect(clear(root,lane+Vector3.BACK*1.0,lane+Vector3.FORWARD*1.8),"walk in "+str(lane))
			expect(clear(root,lane+Vector3.FORWARD*1.8,lane+Vector3.BACK*1.0),"walk out "+str(lane))
	for z:int in range(-17,17,2):
		var feet:=Vector3(0,.136,z*.1)
		for heading:Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
			for pitch:float in [.12,.3,.59,.85,1.04]:
				var eye:=feet+Vector3.UP*(1.18+4.55*sin(pitch))+heading*4.55*cos(pitch)
				Mouth.passage_view(root,eye,feet)
				expect(clear(root,eye,feet+Vector3.UP*1.69),"head from "+str(eye)+" to "+str(feet))
				expect(clear(root,eye,feet+Vector3.UP*.92),"body from "+str(eye)+" to "+str(feet))
				expect(root.get_children()==shape,"no rebuild")
	Mouth.passage_view(root,Vector3(0,1.95,7.),Vector3(0,0,3.))
	expect(full==main.mesh and root.get_node("WindingWheel").visible,"headframe restored")
	Mouth.passage_view(root,Vector3(0,5.,.25),Vector3.ZERO)
	expect(main.mesh!=full and not root.get_node("WindingWheel").visible,"overhead cut")
	s.story.arrivals.erase(0)
	Mouth.sync(root,anchor,s)
	expect(full==main.mesh and root.get_node("Shutter").visible,"locked cut reset")
	expect(not clear(root,up,down),"shutter intact")
	root.free()
	print("Mine mouth ",checks," checks, ",errors," failures")
	quit(int(errors!=0))
