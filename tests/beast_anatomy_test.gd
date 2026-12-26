extends SceneTree
## Sample the actual articulated figures. Give the planted half of the trot a
## floor-contact budget and verify the loaded jaw swings with the head.
const Figure = preload("res://pilgrimage3d/figures.gd")
const Monsters = preload("res://pilgrimage3d/figure_monsters.gd")
const Anatomy = Monsters.Mammal
var checks:=0
var failures:=0

func _initialize()->void:
	_run.call_deferred()

func check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=8:printerr("FAIL anatomy ",tag)

func _sole(node:MeshInstance3D,points:PackedVector3Array)->float:
	var y:=INF
	var t:=node.global_transform
	for point:Vector3 in points:
		y=minf(y,(t*point).y)
	return y

func examine(animal:Figure,species:String)->void:
	var id:String=Monsters.FORMS[species][0]
	animal.configure(id,true,species)
	var count:=0
	var meshes:={}
	var points:={}
	var palette:={}
	for key:String in animal._joints:
		var part:MeshInstance3D=animal._joints[key]
		count+=int(part.mesh.surface_get_array_index_len(0)/3.0)
		meshes[key]=part.mesh
		var arrays:=part.mesh.surface_get_arrays(0)
		points[key]=arrays[Mesh.ARRAY_VERTEX]
		for color:Color in arrays[Mesh.ARRAY_COLOR]:
			palette[color.to_rgba32()]=true
	check(count<7600 and count>1300,species+" triangle budget")
	check(palette.size()>=45,species+" coat shading")
	var reach:float=0
	var lowest:float=INF
	var highest:float=-INF
	var rate:=15.1 if id=="rabbit" else (9.8 if id=="bear" else 12.2)
	var cycle:=TAU/rate
	for tick:int in 61:
		var time:=cycle*tick/60.0-animal._offset
		animal.pose(time,1.0,"walk",0)
		var low:float=INF
		for key:String in ["wrist_l","wrist_r","shin_l","shin_r"]:
			var leg:MeshInstance3D=animal._joints[key]
			low=minf(low,_sole(leg,points[key]))
			check(leg.global_transform.is_finite(),species+" leg")
		lowest=minf(lowest,low)
		highest=maxf(highest,low)
		reach=maxf(reach,absf(animal._joints.shin_l.rotation.x))
	print(species," ",count," triangles, stance range ",lowest," to ",highest,", bend ",reach)
	check(lowest>-.020,species+" hoof or paw above deep clipping")
	check(highest<(.126 if id=="rabbit" else .042),species+" at least one planted paw during trot")
	check(reach>.16,species+" active elbow or stifle")
	var origin:=Vector3(0,-.092,.086)*Vector3(Anatomy.HEAD_SCALE[id])
	var baseline:=Transform3D.IDENTITY
	for state:String in ["idle","windup","attack","hit","death"]:
		animal.pose(0,0,state,.57)
		var jaw:MeshInstance3D=animal._joints.jaw
		var head:MeshInstance3D=animal._joints.head
		var hinge:Transform3D=head.global_transform.affine_inverse()*jaw.global_transform
		check(hinge.origin.distance_to(origin)<.0001,species+" jaw hinge "+state)
		if state=="idle":baseline=hinge
		if id in ["wolf","bear"] and state=="attack":
			check(hinge.basis.get_euler().x>baseline.basis.get_euler().x+.1,species+" bite")
		for key:String in meshes:
			check(meshes[key]==animal._joints[key].mesh,species+" stable part "+key)

func _run()->void:
	var animal:=Figure.new()
	root.add_child(animal)
	for species:String in Monsters.FORMS:
		if Monsters.FORMS[species][0] in Anatomy.HEIGHT:
			examine(animal,species)
	animal.free()
	print("Animal anatomy ",checks," checks, ",failures," failures")
	quit(int(failures>0))
