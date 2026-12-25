extends Node3D
## One household on the narrow footbridge at a time. All positions are
## local to the court, including the two ends of the handoff.
const Batch = preload("res://pilgrimage3d/figure_mesh.gd")
const PERIOD := 14.0
const GRIP := Vector3(0,.89,.334)
const Y := Vector3.UP
const GOLD := "ffce68"
const LINEN := "fff4d9"
const INK := "392631"
static var _coats: Array[ArrayMesh] = []
static var _walk: Shader
var parent: MeshInstance3D
var child: MeshInstance3D
var parcel := MeshInstance3D.new()
var _house := -1

func _init() -> void:
	name="BriarFamily"
	if _coats.is_empty():
		_walk=Shader.new()
		_walk.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec2 stride;
void vertex(){
	float foot = 1.0 - smoothstep(0.09, 0.46, VERTEX.y);
	float side = sign(VERTEX.x);
	VERTEX.z += foot * side * stride.x * 0.19;
	VERTEX.y += foot * max(0.0, side * stride.y) * 0.102;
}
void fragment(){
	vec3 c = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		c = mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	}
	ALBEDO=c;
	ROUGHNESS=0.83;
}
"""
		for i in 4:
			_coats.append(_mouse(i))
	parent=_visitor("Parent",1.0)
	child=_visitor("Kit",.70)
	parcel.name="Share"
	add_child(parcel)

func _visitor(id:String,k:float) -> MeshInstance3D:
	var who:=MeshInstance3D.new()
	who.name=id
	who.scale=Vector3.ONE*k
	var coat:=ShaderMaterial.new()
	coat.shader=_walk
	who.material_override=coat
	who.extra_cull_margin=.22
	add_child(who)
	return who

static func _mouse(i:int) -> ArrayMesh:
	var m:=Batch.new()
	var fur: String="bc8261" if i<2 else "888399"
	var coat: String=["8b365c","ef9834","285779","58b99c"][i]
	var trim: String=GOLD if i<2 else LINEN
	var small:=i%2==1
	for side: int in [-1,1]:
		var foot:=Vector3(.098*side,.074,.023)
		m.rod(foot,Vector3(.09*side,.52,0),.056,.082,INK,6)
		m.oval(foot,Vector3(.084,.073,.133),"613939",6,3)
		var elbow:=Vector3(.232*side,.702,.086)
		var paw:=GRIP+Vector3(.13*side,-.09,0) if not small else Vector3(.21*side,.58,.19)
		m.rod(Vector3(.16*side,.94,0),elbow,.088,.067,coat,6)
		m.rod(elbow,paw,.067,.059,trim,6)
		m.oval(paw,Vector3(.076,.07,.074),fur,6,3)
		var ear:=Vector3(.204*side,1.385,-.03)
		m.oval(ear,Vector3(.133,.131,.064),fur,7,4)
		m.oval(ear+Vector3(0,0,.044),Vector3(.093,.09,.031),"ee978d",7,3)
		m.oval(Vector3(.098*side,1.226,.184),Vector3(.026,.045,.024),INK,6,3)
	m.loft([[.41,.228,.188,0,0],[.68,.178,.153,0,0],[.932,.211,.15,0,0],[1.03,.13,.128,0,0]],Color(coat),9)
	m.rod(Y*.44,Y*.48,.226,.219,trim,9)
	m.rod(Y*.972,Y*1.064,.223,.166,trim,9)
	m.oval(Y*1.22,Vector3(.244,.214,.22),fur,9,5)
	m.oval(Vector3(0,1.156,.19),Vector3(.128,.087,.125),LINEN,7,4)
	m.oval(Vector3(0,1.192,.301),Vector3(.045,.036,.03),INK,6,3)
	return m.finish()

func _walk_to(who:MeshInstance3D,kit:bool,t:float,side:float,post:Vector3) -> void:
	var away:=minf(t,PERIOD-t)
	var out:=t>PERIOD*.5
	var bridge:=Vector3((-.31 if kit else .31)*side,-.39,8.12)
	var landing:=Vector3(bridge.x,.04,4.33)
	# Offset the kit across the camera's diagonal so both faces read.
	# Leave the aisle directly in front of each petitioner clear.
	var stop:=post+(Vector3(-1.50,.02,1.14) if kit else Vector3(-.99,.02,.84))
	if side<0:stop=post+(Vector3(1.43,.02,.92) if kit else Vector3(1.19,.02,-.28))
	var bend:=Vector3(stop.x,.04,1.82)
	var control:=Vector3(landing.x,.04,2.92)
	var heading:=Vector3.FORWARD
	if away<2.04:
		who.position=bridge.lerp(landing,away/2.04)
	elif away<4.5:
		var u:=(away-2.04)/2.46
		who.position=landing.lerp(control,u).lerp(control.lerp(bend,u),u)
		heading=landing.direction_to(control).lerp(control.direction_to(bend),u)
	else:
		var u:=clampf((away-4.5)/1.32,0,1)
		who.position=bend.lerp(stop,u)
		heading=control.direction_to(bend).lerp(Vector3.FORWARD,smoothstep(0,.42,u))
	if out:heading=-heading
	var face:=stop.direction_to(post)
	who.rotation.y=lerp_angle(atan2(heading.x,heading.z),atan2(face.x,face.z),smoothstep(5.54,5.98,away))
	var step:=Vector2.from_angle(t*(13.1 if kit else 9.6))*(1.0-smoothstep(5.59,5.84,away))
	(who.material_override as ShaderMaterial).set_shader_parameter("stride",step)
	who.position.y+=.026*absf(step.y)

func visit(t:float,day:int,post:Vector3,hand:Vector3,gift:ArrayMesh) -> void:
	var house:=(day+floori(t/PERIOD))%2
	if house!=_house:
		_house=house
		parent.mesh=_coats[2*house]
		child.mesh=_coats[2*house+1]
	var phase:=fposmod(t,PERIOD)
	var side:=signf(post.x)
	_walk_to(parent,false,phase,side,post)
	_walk_to(child,true,phase,side,post)
	var u:=smoothstep(6.18,7.08,phase)
	parcel.mesh=gift
	parcel.position=hand.lerp(parent.transform*GRIP,u)+Y*(.85*u*(1.0-u))
	parcel.rotation.y=lerp_angle(.64,parent.rotation.y,u)
