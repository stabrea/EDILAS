extends Node3D
## The second player's lantern has its own rig. The little green bead means
## the mend is ready. Folding wings and the growing gem mark a charged bolt.
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const INK := Color("#15313e")
const BRASS := Color("#ffcf79")
const ICE := Color("#84f7ff")
var _body := Node3D.new()
var _wings: Array[MeshInstance3D] = []
var _eye: MeshInstance3D
var _spark: MeshInstance3D

func _part(g: Geometry, host: Node3D, lit: bool = false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = g.finish()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lit:
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		glow.vertex_color_is_srgb = true
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		part.material_override = glow
	host.add_child(part)
	return part

func _ready() -> void:
	name = "LanternAlly"
	add_child(_body)
	var g := Geometry.new()
	g.loft([[-0.33,0.025,0.025,0,0],[-0.13,0.19,0.19,0,0],[0.14,0.20,0.20,0,0],[0.21,0.055,0.055,0,0]],INK,8)
	for sign_y: int in [-1,1]:
		g.loft([[0.13*sign_y-0.02,0.23,0.23,0,0],[0.13*sign_y+0.02,0.23,0.23,0,0]],BRASS,8)
	for i in 8:
		var r := Vector3(cos(i*PI/4),0,sin(i*PI/4))
		g.tube([r*0.19+Vector3.DOWN*0.13,r*0.22,r*0.2+Vector3.UP*0.13],[0.014,0.024,0.014],BRASS,4)
	g.tube([Vector3(0,0.15,0),Vector3(0,0.29,0)],[0.08,0.03],BRASS)
	g.tube([Vector3(0,-0.25,0),Vector3(0,-0.39,0)],[0.095,0.012],BRASS)
	_part(g,_body)
	g.loft([[-0.15,0.075,0.075,0,0],[0,0.218,0.218,0,0],[0.15,0.075,0.075,0,0]],ICE,8)
	g.ell(Vector3(0,0.01,0.222),Vector3(0.045,0.07,0.038),Color.WHITE,Vector3.ZERO,8)
	_eye = _part(g,_body,true)
	g.loft([[-0.108,0.006,0.006,0,0],[0,0.078,0.078,0,0],[0.112,0.006,0.006,0,0]],Color("#b1ff99"),5)
	_spark = _part(g,_body,true)
	_spark.position.y = 0.36
	for sign_x: int in [-1,1]:
		for j in 3:
			var a := Vector3(0,0.07-j*0.035,0.0)
			var tip := Vector3(sign_x*(0.418-j*0.066),0.31-j*0.19,-0.165)
			g.tube([a,a.lerp(tip,0.51),tip],[0.028,0.070,0.005],Color("#1e94a7").lerp(ICE,j*0.4),5)
			g.tube([a+Vector3.UP*0.05,tip],[0.017,0.002],BRASS,5)
		var wing := _part(g,_body)
		wing.position.x = 0.169*sign_x
		_wings.append(wing)
	for i in 2:
		var points := []
		var radii := []
		for j in 13:
			var a := float(i)*PI+j*0.185+0.42
			points.append(Vector3(cos(a),0,sin(a))*0.34)
			radii.append(0.016)
		g.tube(points,radii,ICE,4)
	_part(g,self,true).position.y=0.056

func present(p: Vector2, facing: Vector2, seconds: float, moving: bool, quiet: bool, charge: float, mending: bool, ready_to_mend: bool) -> void:
	position = Vector3(p.x,0,p.y)
	rotation.y = atan2(facing.x,facing.y)
	var t := 0.0 if quiet else seconds
	var blink := 0.0 if quiet else sin(PI*charge)
	_body.position.y = 1.03+0.066*sin(t*2.7)+0.086*blink
	_body.rotation.x = 0.14 if moving and not quiet else 0.0
	for i in 2:
		_wings[i].rotation.z = (i*2-1)*(0.13+0.32*sin(t*(14.0 if moving else 8.0))-0.54*blink)
	_eye.scale = Vector3.ONE*(1.0+0.49*blink)
	_spark.visible = ready_to_mend or mending
	_spark.scale = Vector3.ONE*(1.64 if mending else 1.0)
