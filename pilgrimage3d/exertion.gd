extends RefCounted
## Presentation state only. The simulation owns stamina and action timing.
var load_factor := 0.0
var heat := 0.0
var phase := 0.0
var clock := 0.0
var still := false
var owner_id := -1

func step(stamina: float, cap: float, combat: bool, dt: float, reduced: bool, session_id: int) -> void:
	var fraction := clampf(stamina/cap,0.0,1.0) if cap>0.0 else 1.0
	var target := 1.0-smoothstep(0.05,0.72 if combat else 0.63,fraction)
	if owner_id!=session_id:
		load_factor = target
		heat = target*0.43
		phase = 0.0
		clock = 0.0
		owner_id = session_id
	dt = clampf(dt,0.0,0.12)
	load_factor = move_toward(load_factor,target,(2.9 if target>load_factor else 0.78)*dt)
	heat = move_toward(heat,load_factor,(1.1 if load_factor>heat else 0.36)*dt)
	still = reduced
	if not still:
		phase = fposmod(phase+dt*lerpf(2.24,5.8,load_factor),TAU)
		clock += dt

# A lens against the skin with a dark lower rim and a white sky reflection.
# The same tiny mesh is shared by every bead on both arms and the face.
const Geo = preload("res://pilgrimage3d/hero_mesh.gd")
const LIMIT := 9
static var _lens: ArrayMesh
var spray: MultiMeshInstance3D
var _count := 0

static func _drop() -> ArrayMesh:
	if _lens:
		return _lens
	var art := Geo.new()
	var colors := [Color("#224856af"),Color("#68969796"),Color("#c1ebe6bc")]
	for j: int in 8:
		var a := Vector2.from_angle(TAU*j/8)
		var b := Vector2.from_angle(TAU*(j+1)/8)
		var c := Vector3(a.x*(0.86-a.y*0.14),a.y,0)
		var d := Vector3(b.x*(0.86-b.y*0.14),b.y,0)
		var e := c*0.65+Vector3(0,-0.028,0.66)
		var f := d*0.65+Vector3(0,-0.028,0.66)
		art.quad(c,d,f,e,colors[0 if c.y<0 else 1])
		art.tri(e,f,Vector3(0,-0.03,0.87),colors[1 if c.y<0 else 2])
	art.quad(Vector3(-0.58,0.14,0.82),Vector3(-0.09,0.08,0.97),
		Vector3(0.17,0.43,0.91),Vector3(-0.19,0.63,0.81),Color("#fffcf4"))
	art.tri(Vector3(0.25,-0.52,0.84),Vector3(0.47,-0.42,0.77),Vector3(0.27,-0.27,0.96),Color("#aeebeedd"))
	_lens = art.finish()
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lens.surface_set_material(0,glass)
	return _lens

func _attach(body: Node3D) -> void:
	spray = MultiMeshInstance3D.new()
	spray.name = "Perspiration"
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.multimesh = MultiMesh.new()
	spray.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	spray.multimesh.instance_count = LIMIT
	spray.multimesh.mesh = _drop()
	body.add_child(spray)

func _bead(bone: Transform3D, point: Vector3, tilt: float, width: float, height: float) -> void:
	if width<0.00065 or height<0.00065:
		return
	var lens := Basis(Vector3.UP,tilt).scaled_local(Vector3(width,height,width*0.68))
	spray.multimesh.set_instance_transform(_count,bone*Transform3D(lens,point))
	_count+=1

func _cheek(head: Transform3D, side: float, progress: float, radius: float, shield: bool, jaw: float) -> void:
	# Follow the cheekbone contour from outside the eye down to the jaw.
	# The brow and the eye are left unobstructed even under a deep cowl.
	var run := smoothstep(0.18,0.87,progress)
	var density := smoothstep(0.0,0.17,progress)*(1.0-smoothstep(0.78,0.99,progress))
	var x := lerpf(0.086,0.069*jaw,run)
	var y := lerpf(-0.012,-0.077,run)
	var z := 0.098+sin(PI*run)*0.005+run*0.005
	if shield:
		x -= 0.004*run
		z += 0.003
	var width := radius*density
	_bead(head, Vector3(x*side,y,z),0.55*side,width,width*(1.18+sin(PI*run)*0.73))
	# The streak trails the heavier lower droplet as it accelerates.
	if run>0.15 and run<0.93:
		var thin := sin(PI*run)*width
		var trail := minf(-0.012,y+width*1.65)
		_bead(head,Vector3((x+0.003)*side,trail,z-0.001),0.55*side,thin*0.36,thin*1.4)

func draw_beads(body: Node3D, head: Transform3D, shoulders: Array[Node3D], elbows: Array[Node3D], look: Dictionary, detailed: bool, action: String) -> void:
	var amount := smoothstep(0.24,0.80,heat)
	if amount<0.02 or action in ["death","swim","dodge"]:
		if is_instance_valid(spray):
			spray.hide()
		return
	if not is_instance_valid(spray):
		_attach(body)
	_count = 0
	# Keep contact readable at a 120-pixel player height. Close inspection
	# uses smaller beads with the exact same contours and reflection geometry.
	var r := (0.0067 if detailed else 0.016)*sqrt(amount)
	var jaw: float = [1.0,0.93,1.06][look.body]
	var shield: bool = look.hood!=1
	var t := 0.0 if still else clock
	for i in 2:
		var side := 1.0 if i==0 else -1.0
		var progress := fposmod(t*(0.41 if i==0 else 0.33)+(0.13 if i==0 else 0.67),1.0)
		_cheek(head,side,progress,r*(1.0 if i==0 else 0.75),shield,jaw)
		var bead := r*(0.49+0.078*cos(4.0*t+i*1.72))
		var high := 0.034 if look.accessory==3 else 0.043
		var brow_z := (0.1085 if i==0 else 0.1155) if detailed else (0.108 if i==0 else 0.114)
		_bead(head,Vector3(side*(0.062 if i==0 else 0.036),high,brow_z),0.27*side,bead,bead*1.25)
		# Moisture catches a small highlight on the bracer at the wrist.
		var arm := shoulders[i].transform*elbows[i].transform
		var slip := smoothstep(0.12,0.92,progress)
		_bead(arm,Vector3(0.025*side,-0.095-0.107*slip,0.065-0.013*slip),side*0.38,bead*0.85,bead*1.41)
	_bead(head,Vector3(0.01,0.034,0.118 if detailed else 0.116),0.11,r*0.39,r*0.48)
	spray.multimesh.visible_instance_count = _count
	spray.visible = _count>0
