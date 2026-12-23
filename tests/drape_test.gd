extends SceneTree
## Garment checks use the same pose clock as the fighter, even when
## rendering is unavailable. Pixel and shadow coverage require rendered QA.
const Cloth = preload("res://pilgrimage3d/hero_drape.gd")
const Shape = preload("res://pilgrimage3d/hero_mesh.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")

var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL drape ",message)

func make_pair(holder: Node3D, detailed: bool) -> Cloth:
	var body := Shape.new()
	var cape := MeshInstance3D.new()
	var scarf := MeshInstance3D.new()
	holder.add_child(cape)
	holder.add_child(scarf)
	Cloth.cape(body,{},detailed)
	cape.mesh = body.finish()
	Cloth.tails(body,detailed)
	scarf.mesh = body.finish()
	var cloth := Cloth.new()
	cloth.bind_garments(cape,scarf)
	cloth.pose(0,0,"idle",0,Vector3.ZERO,false)
	return cloth

func _initialize() -> void:
	var rigs := Node3D.new()
	var first := make_pair(rigs,false)
	var next := make_pair(rigs,true)
	var mantle := first._mantle.mesh
	var ribbon := first._ribbon.mesh
	check(mantle.get_surface_count()==1 and ribbon.get_surface_count()==1,"one surface per garment")
	check(first._silk.shader==first._wool.shader and first._silk.shader==next._silk.shader,"one reusable shader")
	check(first._silk!=next._silk and first._wool!=next._wool,"independent parameters")
	check(first._silk.get_shader_parameter("silk") and not first._wool.get_shader_parameter("silk"),"two fabric weights")
	check(first._ribbon.mesh.get_aabb().end.x>0.8,"extended split tails")
	for i in range(1,61):
		first.pose(i/60.0,1.0,"walk",0,Vector3.ZERO,false)
		next.pose(i/60.0,0.0,"idle",0,Vector3.ZERO,true)
		check(next._uniform==Vector4.ZERO,"reduced stillness")
		check(first._mantle.transform.is_finite() and first._ribbon.transform.is_finite(),"finite")
		check(first._uniform==first._wool.get_shader_parameter("motion") and first._uniform==first._silk.get_shader_parameter("motion"),"consistent time")
	check(first._mantle.rotation.x>0.55 and first._ribbon.rotation.y>1.0,"running airflow")
	var previous := first._uniform
	first.pose(1.0,1.0,"walk",0,Vector3.ZERO,false)
	check(first._uniform==previous,"no advance while paused")
	first.pose(1.02,0.0,"idle",0,Vector3.ZERO,false)
	check(first._pull.x>0.65 and first._pull.x<1.0,"momentum when stopping")
	for i in range(1,61):
		first.pose(1.02+i/60.0,0.0,"idle",0,Vector3.ZERO,false)
	check(first._pull.length()<0.0001,"returns to rest")
	for i in range(1,25):
		first.pose(2.02+i/60.0,0.0,"attack",i/24.0,Vector3.ZERO,false)
	check(first._pull.y<0 and first._pull.z>0.1,"the hem follows through past contact")
	check(first._mantle.mesh==mantle and first._ribbon.mesh==ribbon,"no per-frame mesh replacement")
	first.pose(0.01,0.0,"idle",0.0,Vector3.ZERO,false)
	check(first._pull==Vector3.ZERO and first._velocity==Vector3.ZERO,"new clock clears old momentum")
	first.pose(0.02,0.0,"attack",0.6,Vector3.ZERO,true)
	check(first._uniform.w==0.0 and first._uniform.y==0.0,"reduced effects suppress ripples and lateral whip")
	var player := Hero.new()
	rigs.add_child(player)
	for detail: bool in [false,true]:
		player.configure(Hero.Appearance.preset(0),detail)
		var silk := (player._scarf as MeshInstance3D).material_override as ShaderMaterial
		var wool := (player._cape as MeshInstance3D).material_override as ShaderMaterial
		check(silk!=null and wool!=null,"garments on the playable rig")
		if not silk or not wool: continue
		player.set_exertion(60,100,true,0.1,false,1)
		player.pose(0.1,1.0,"walk",0.0)
		var moving: Vector4 = silk.get_shader_parameter("motion")
		check(moving.w>0.0 and wool.get_shader_parameter("motion")==moving,"pose drives both materials")
		player.set_exertion(60,100,true,0.1,true,1)
		player.pose(0.2,0.0,"idle",0.0)
		check(silk.get_shader_parameter("motion")==Vector4.ZERO,"rig respects reduced effects")
	rigs.free()
	print("Drape ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
