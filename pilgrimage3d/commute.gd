extends Node3D
## The left tram door stops above the short brass stair. One shift clocks
## out while the next boards on the other side of the same landing.
const Figure = preload("res://pilgrimage3d/figure_mesh.gd")
const Transit = preload("res://world/transit.gd")
const State = preload("res://core/state.gd")
const DOOR_X := -0.81
const PLATFORM := -5.21
const HEIGHT := 1.59
enum Pose { CONDUCTOR, PIRI, PACKED, DELIVERED, SERVING, SHARING }
const TRAY := Vector3(0,.618,.24)
const BUN := Vector3(0,.809,.201)
const OFFER := TRAY+Vector3(.081,.10,.016)
const BREAK_SPOT := Vector3(2.58,0,-1.62)
const SEAT := Vector3(.222,0,-.222)
var riders: Array[MeshInstance3D] = []
var door: Array[MeshInstance3D] = []
var _deck: MeshInstance3D
static var _car: ArrayMesh
static var _slab: ArrayMesh
static var _people: Array[ArrayMesh] = []

func _init() -> void:
	name="Passengers"
	if _people.is_empty():
		for pose: int in Pose.values():
			_people.append(_traveller(pose))
	for i in 2:
		var person:=MeshInstance3D.new()
		person.name="Piri" if i else "Conductor"
		person.mesh=_people[i]
		person.material_override=person.mesh.surface_get_material(0).duplicate()
		add_child(person)
		riders.append(person)

func mount(train: Node3D) -> void:
	if not _slab:
		var m:=Figure.new()
		m.box(Vector3.ZERO,Vector3(.422,1.0,.064),"68879b")
		m.box(Vector3(0,.16,.04),Vector3(.329,.386,.016),"243954")
		m.box(Vector3(0,.238,.053),Vector3(.30,.138,.014),"8dd2e5")
		m.box(Vector3(0,-.27,.04),Vector3(.40,.045,.018),"efbe6d")
		_slab=m.finish()
	for i in 2:
		var leaf:=MeshInstance3D.new()
		leaf.mesh=_slab
		leaf.name="SlidingDoor"+str(i)
		train.add_child(leaf)
		door.append(leaf)

# Every passenger is one surface. A per-instance pose bends the sleeves and
# alternates the feet around the same hip, without rebuilding the mesh.
static func _traveller(pose: int) -> ArrayMesh:
	var piri:=pose in [Pose.PIRI,Pose.PACKED,Pose.SHARING]
	var carries:=pose in [Pose.PACKED,Pose.DELIVERED,Pose.SERVING]
	var m:=Figure.new()
	var coat:="c54c48" if piri else "274660"
	var skin:="9a593b" if piri else "c68555"
	var hair:="3f252a" if piri else "402c32"
	var scarf:="ffe4a2" if piri else "49b9af"
	for x:float in [-1,1]:
		m.rod(Vector3(.071*x,.474,0),Vector3(.087*x,.065,0),.068,.046,"2e2e44",6)
		m.box(Vector3(.089*x,.056,.026),Vector3(.114,.103,.185),"38283a")
		m.box(Vector3(.089*x,.021,.026),Vector3(.116,.025,.187),"684439")
		if carries or pose==Pose.SHARING:
			var elbow:=Vector3(.202*x,.578,.069)
			var grip:=TRAY+Vector3(.157*x,-.016,-.009) if carries else BUN+Vector3(.066*x,-.06,.006)
			m.rod(Vector3(x*.14,.77,0),elbow,.068,.056,coat)
			var begin:=m._verts.size()
			m.rod(elbow,grip,.057,.042,coat)
			m.rod(elbow.lerp(grip,.61),elbow.lerp(grip,.79),.053,.05,scarf)
			m.oval(grip,Vector3(.051,.054,.05),skin,6,4)
			if pose==Pose.SHARING:
				# Vertex alpha weights the elbow-to-wrist reach on the shared shader.
				for j in range(begin,m._verts.size()):
					var u:=clampf((m._verts[j]-elbow).dot(grip-elbow)/(grip-elbow).length_squared(),0,1)
					m._colors[j].a=1.0-smoothstep(.08,.74,u)
			continue
		m.rod(Vector3(x*.14,.77,0),Vector3(x*.207,.51,.10),.068,.049,coat)
		m.rod(Vector3(x*.195,.555,.088),Vector3(x*.211,.517,.10),.054,.055,scarf)
		m.oval(Vector3(.208*x,.499,.108),Vector3(.047,.054,.055),skin,6,4)
	m.loft([[.377,.178,.133,0,0],[.54,.133,.13,0,0],[.741,.166,.114,0,0],[.78,.103,.096,0,0]],Color(coat),9)
	m.rod(Vector3(0,.514,0),Vector3(0,.541,0),.152,.147,"623c31")
	m.rod(Vector3(0,.748,0),Vector3(0,.831,0),.157,.115,scarf)
	m.oval(Vector3(0,.940,.018),Vector3(.133,.148,.136),skin,8)
	m.oval(Vector3(0,1.022,-.013),Vector3(.151,.112,.155),hair,8)
	for x:float in [-1,1]:
		m.oval(Vector3(.048*x,.938,.141),Vector3(.014,.022,.012),"22192c",5,3)
		m.oval(Vector3(.132*x,.925,.021),Vector3(.023,.045,.025),skin,5,3)
	m.rod(Vector3(0,1.039,0),Vector3(0,1.103,0),.158,.144,coat)
	m.rod(Vector3(0,1.011,0),Vector3(0,1.041,0),.159,.161,scarf)
	if piri:
		m.oval(Vector3(0,1.117,0),Vector3.ONE*.055,scarf,6,4)
		m.box(Vector3(0,.65,-.147),Vector3(.222,.193,.117),"744233")
		m.box(Vector3(0,.7,-.19),Vector3(.242,.046,.045),"e7a351")
	else:
		m.box(Vector3(0,1.001,.123),Vector3(.282,.024,.162),"1e2936")
		m.box(Vector3(0,1.048,.158),Vector3(.049,.048,.018),"ffd18d",Vector3(0,0,.785))
		for j in 3:m.box(Vector3(0,.592+.053*j,.126),Vector3(.033,.026,.025),"f1bb5e")
	if carries:
		m.box(TRAY,Vector3(.309,.101,.196),"da6131")
		m.box(TRAY+Vector3.UP*.046,Vector3(.327,.021,.208),"ffd28b")
		m.box(TRAY+Vector3.BACK*.101,Vector3(.074,.067,.012),"ffdfa7")
		if pose==Pose.SERVING:
			m.box(TRAY+Vector3.UP*.057,Vector3(.289,.009,.177),"752a28")
			_roll(m,TRAY+Vector3(-.079,.10,.006))
		else:
			m.box(TRAY+Vector3.UP*.071,Vector3(.325,.038,.206),"fff2ce")
			m.box(TRAY+Vector3.UP*.074,Vector3(.049,.045,.21),"cb3542")
	if pose==Pose.SHARING:
		var first:=m._verts.size()
		_roll(m,BUN)
		for j in range(first,m._verts.size()):m._colors[j].a=0.0
	var mesh:=m.finish()
	if not _people.is_empty():
		mesh.surface_set_material(0,_people[0].surface_get_material(0))
		return mesh
	var cloth:=ShaderMaterial.new()
	var weave:=Shader.new()
	weave.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec2 stride;
uniform vec3 reach = vec3(0.0);
uniform bool carrying = false;
void vertex(){
	VERTEX += reach * (1.0-COLOR.a);
	float side = sign(VERTEX.x);
	float foot = 1.0-smoothstep(0.1,0.39,VERTEX.y);
	float sleeve = smoothstep(0.155,0.192,abs(VERTEX.x))*(1.0-smoothstep(0.49,0.8,VERTEX.y));
	VERTEX.z += side * stride.x * (foot*0.151 - (carrying ? 0.0 : sleeve*0.098));
	VERTEX.y += foot * 0.074 * max(0.0,side*stride.y);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.83;
}
"""
	cloth.shader=weave
	mesh.surface_set_material(0,cloth)
	return mesh

static func _roll(m: Figure,p: Vector3) -> void:
	m.oval(p,Vector3(.077,.071,.078),"f1a13f",8,5)
	for x: int in [-1,0,1]:
		m.oval(p+Vector3(.032*x,.064-.006*absi(x),.006),Vector3(.008,.009,.031),"fff5be",5,3)

func sync(s:State,t:float,route:String,reduced:bool) -> void:
	var night:=s.minute>=1080 or s.minute<360
	var supper:=Transit.supper(s)
	var served:=supper==2
	var together:=served
	var cycle:=fposmod(t+1.75,16.0)
	var gap:=smoothstep(0,.34,cycle)-smoothstep(3.14,3.5,cycle)
	for i in 2:
		door[i].position=Vector3(-1.81+(-1 if i==0 else 1)*(.213+.428*gap),.622,.663)
		var who:=riders[i]
		var side:=1.0 if i==1 else -1.0
		var east:=i==1 or served
		var destination:=Vector3(3.02,0,-1.93) if i==1 else Vector3(-4.87,0,-2.35)
		if served:destination=BREAK_SPOT+side*SEAT
		elif i==1 and night and supper==0 and route!="diner":destination=Vector3(2.95,0,-3.42)
		if i==0 and route=="rail" and not served:destination=Vector3(-1.74,0,-2.15)
		# The conductor and Piri return in separate lanes. When supper
		# reaches the platform they finally spend a break at the same kiosk.
		# Board at the start of a stop. The next shift exits after the incoming pair.
		var board:=1.20+i*.24
		var leave:=1.77+i*.24
		var out_time:=fposmod(cycle-leave,16.0)
		var in_time:=fposmod(board-cycle,16.0)
		var away:=minf(out_time,in_time)
		var returning:=in_time<out_time
		if reduced:away=8.0
		who.visible=reduced or cycle<board or cycle>=leave
		if not who.visible:
			together=false
			continue
		who.scale=Vector3.ONE*lerpf(.86,1.15,smoothstep(.0,1.43,away))
		var gate:=Vector3(DOOR_X+side*.163,HEIGHT,PLATFORM)
		var foot:=Vector3(DOOR_X+side*.33,0,-3.70)
		var bend:=Vector3(destination.x,0,-3.7)
		var duration:=absf(foot.x-bend.x)/1.74
		var last:=duration+1.43
		var walking:=true
		var heading:=Vector3.BACK
		if away<1.43:
			who.position=gate.lerp(foot,away/1.43)
			who.position.y=HEIGHT*(1.0-smoothstep(.0,.94,away))
		elif away<last:
			who.position=foot.lerp(bend,(away-1.43)/duration)
			heading=foot.direction_to(bend)
		elif away<last+1.0:
			who.position=bend.lerp(destination,away-last)
		else:
			walking=false
			who.position=destination
			heading=destination.direction_to(Vector3(4,0,-2) if east else (Vector3(0,0,-3) if route=="rail" else Vector3(-4,0,-2)))
			if served:
				heading=Vector3.BACK.rotated(Vector3.UP,PI*.25-side*1.04)
			elif i==1 and supper==1:
				heading=Vector3(1,0,1)
		if walking:together=false
		if walking and returning:heading=-heading
		who.rotation.y=atan2(heading.x,heading.z)
		var swing:=Vector2.from_angle(away*12.6) if walking else Vector2.ZERO
		var cloth:=who.material_override as ShaderMaterial
		cloth.set_shader_parameter("stride",swing)
		cloth.set_shader_parameter("carrying",(served and i==0) or (supper==1 and i==1))
		if walking:who.position.y+=.033*absf(swing.y)
	# The sealed tin changes owner on delivery. At the next shared stop,
	# Piri lifts one of the two buns from her mother's tray. The other stays.
	var conductor:=Pose.SERVING if together else Pose.DELIVERED if served else Pose.CONDUCTOR
	var piri:=Pose.SHARING if together else Pose.PACKED if supper==1 else Pose.PIRI
	if riders[0].mesh!=_people[conductor]: riders[0].mesh=_people[conductor]
	if riders[1].mesh!=_people[piri]: riders[1].mesh=_people[piri]
	if together:
		var source:=riders[1].transform.affine_inverse()*(riders[0].transform*OFFER)
		var u:=1.0 if reduced else smoothstep(6.59,7.62,cycle)
		var reach:=(source-BUN)*(1.0-u)+Vector3.UP*(.24*u*(1.0-u))
		(riders[1].material_override as ShaderMaterial).set_shader_parameter("reach",reach)

func pose_rider(actor:Node3D,s:State,reduced:bool) -> void:
	var at:=Transit.pose(s,reduced)
	if not at.is_finite():
		if _deck:_deck.hide()
		return
	if not _deck:
		if not _car:
			var m:=Figure.new()
			m.loft([[-.31,.28,.33,0,0],[-.19,.418,.63,0,0],[-.078,.435,.68,0,0],[-.018,.352,.62,0,0]],Color("cd6341"),12)
			m.rod(Vector3(0,-.164,0),Vector3(0,-.127,0),.453,.464,"52e7ff",12)
			for side:float in [-1,1]:
				m.box(Vector3(side*.414,-.12,0),Vector3(.069,.095,.854),"61deef")
				m.box(Vector3(side*.42,.09,-.21),Vector3(.043,.434,.043),"c69961")
				m.box(Vector3(side*.42,.289,0),Vector3(.043,.043,.72),"ffd89a")
			_car=m.finish()
		_deck=MeshInstance3D.new()
		_deck.name="Glidecar"
		_deck.mesh=_car
		add_child(_deck)
	_deck.show()
	_deck.position=at
	var trip:Dictionary=s.get_meta(Transit.RIDE)
	var delta:Vector2=trip.end-trip.start
	_deck.rotation.y=atan2(delta.x,delta.y)
	actor.position=at
	actor.rotation.y=_deck.rotation.y
