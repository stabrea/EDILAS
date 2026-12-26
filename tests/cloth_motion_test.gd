extends SceneTree
## Check the actual centre lines sent to the garment shader. No save needed.
const Cloth = preload("res://pilgrimage3d/hero_drape.gd")
const MeshBuilder = preload("res://pilgrimage3d/hero_mesh.gd")

var checks := 0
var failures := 0
var holder := Node3D.new()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<=12: printerr("FAIL cloth ",label)

func rig(indoor: bool, rain: float = 0.0) -> Cloth:
	var shape := MeshBuilder.new()
	var cape := MeshInstance3D.new()
	var scarf := MeshInstance3D.new()
	cape.position = Vector3(0,1.432,-0.097)
	scarf.position = Vector3(0.052,1.468,-0.108)
	holder.add_child(cape)
	holder.add_child(scarf)
	Cloth.cape(shape,{},false)
	cape.mesh = shape.finish()
	Cloth.tails(shape,false)
	scarf.mesh = shape.finish()
	var cloth := Cloth.new()
	cloth.bind_garments(cape,scarf)
	cloth.set_climate(indoor,rain)
	cloth.pose(0.0,0.0,"idle",0.0,Vector3.ZERO,false)
	return cloth

func sample(cloth: Cloth, i: int = 8) -> Vector3:
	var knots: PackedVector3Array = cloth._silk.get_shader_parameter(&"knots")
	return cloth._ribbon.basis*knots[i]

func lengths(cloth: Cloth) -> void:
	var points: PackedVector3Array = cloth._silk.get_shader_parameter(&"knots")
	for layer in 2:
		var start := layer*9
		var length: float = Cloth.TAIL_LENGTH[layer]/8
		for i in 8:
			check(absf(points[start+i].distance_to(points[start+i+1])-length)<0.00001,"link remains inextensible")

func stride(cloth: Cloth, pace: float, hz: int) -> Vector3:
	for i in range(1,hz+1):
		var t := float(i)/hz
		var travel := Transform3D(Basis.IDENTITY,Vector3.BACK*pace*t)
		cloth.pose(t,1.0,"walk",0.0,Vector3.ZERO,false,travel)
		lengths(cloth)
	return sample(cloth)

func _initialize() -> void:
	var home := rig(true)
	var rest := sample(home)
	var neck := sample(home,0)
	check(rest.y < -0.67 and absf(rest.x)<0.25,"long tail hangs behind shoulder indoors")
	check(sample(home,17).y < -0.42 and sample(home,17).x>rest.x+0.035,"separate short tail")
	check((sample(home,1)-neck).normalized().dot((rest-sample(home,7)).normalized())<0.85,"drape changes direction")
	for i in range(1,61):
		home.pose(i/60.0,0.0,"idle",0.0,Vector3.ZERO,false)
	check(sample(home).is_equal_approx(rest) and home._uniform.w==0.0,"no draft in a still room")
	var damp := rig(true,1.0)
	for i in range(1,9):
		var local := damp._mantle.transform.affine_inverse()*(sample(damp,i)+damp._ribbon.position)
		check(local.z< -0.048-0.207*pow(maxf(0.0,-local.y/1.12),0.68),"wet silk rests outside cape")
	var road := rig(false)
	var wet := rig(false,1.0)
	var stroll := stride(rig(false),1.1,60)
	var run := stride(road,4.10,60)
	var soaked := stride(wet,4.10,60)
	print("Cloth tips, room ",rest,", walk ",stroll,", run ",run,", wet run ",soaked)
	check(sample(road,0).is_equal_approx(neck),"fastening remains pinned")
	check(run.z<stroll.z-0.1 and stroll.z<rest.z-0.1,"travel speed pulls the scarf back")
	check(soaked.y<run.y-0.1 and wet._mantle.rotation.x<road._mantle.rotation.x-0.1,"wet silk and wool hang heavier")
	check(wet._uniform.w<road._uniform.w*0.6,"wet fibres resist ripples")
	check(run.distance_to(stride(rig(false),4.10,30))<0.02,"consistent at thirty and sixty frames per second")
	var finish := Transform3D(Basis.IDENTITY,Vector3.BACK*4.1)
	road.pose(1.0,0.0,"idle",0.0,Vector3.ZERO,false,finish)
	check(sample(road)==run,"paused clock")
	road.pose(1.05,0.0,"idle",0.0,Vector3.ZERO,false,finish)
	check(sample(road).z<stroll.z and road._pull.x>0.7,"momentum survives braking")
	var lag: Vector2 = road._wool.get_shader_parameter(&"hem_lag")
	check(lag.x>0.08,"wool hem continues moving after shoulders brake")
	var left := rig(true)
	var right := rig(true)
	for i in range(1,20):
		for cloth: Cloth in [left,right]:
			var yaw := i*0.096*(1.0 if cloth==left else -1.0)
			cloth.pose(i/60.0,0.0,"idle",0.0,Vector3.ZERO,false,Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO))
			lengths(cloth)
	check(sample(left).x>sample(right).x+0.18 and left._uniform.y< -0.5 and right._uniform.y>0.5,"hem trails a turn to either side")
	left.pose(0.34,0.0,"idle",0.0,Vector3.ZERO,false,Transform3D(Basis.IDENTITY,Vector3.RIGHT*18.0))
	check(sample(left).is_equal_approx(rest) and left._pull==Vector3.ZERO,"room transition resets momentum")
	right.pose(0.35,0.0,"idle",0.0,Vector3.ZERO,true)
	check(sample(right).is_equal_approx(rest) and right._uniform==Vector4.ZERO,"reduced effects")
	check(right._wool.get_shader_parameter(&"hem_lag")==Vector2.ZERO,"reduced effects settle wool hem")
	holder.free()
	print("Cloth motion ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
