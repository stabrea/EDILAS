extends Node3D
## The left tram door stops above the short brass stair. One shift clocks
## out while the next boards on the other side of the same landing.
const Figure = preload("res://pilgrimage3d/figure_mesh.gd")
const Transit = preload("res://world/transit.gd")
const State = preload("res://core/state.gd")
const DOOR_X := -1.0
const PLATFORM := Transit.LANDING
const HEIGHT := Transit.DECK
const STEP := .20
const STAIRS := 1.89
const PACE := 2.43
enum Pose { CONDUCTOR, PIRI, PACKED, DELIVERED, SERVING, SHARING }
const TRAY := Vector3(0,1.021,.324)
const BUN := Vector3(0,1.451,.204)
const OFFER := TRAY+Vector3(.081,.10,.016)
const BREAK_SPOT := Vector3(2.58,0,-1.62)
const SEAT := Vector3(.27,0,-.175)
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
		person.scale=Vector3.ONE*(.949 if i else 1.0)
		person.extra_cull_margin=.42
		person.material_override=person.mesh.surface_get_material(0).duplicate()
		add_child(person)
		riders.append(person)

func mount(train: Node3D) -> void:
	if not _slab:
		var m:=Figure.new()
		m.box(Vector3.ZERO,Vector3(.591,1.118,.064),"68879b")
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
		var hip:=Vector3(.095*x,.798,0)
		var knee:=Vector3(.098*x,.429,.026)
		var heel:=Vector3(.101*x,.074,0)
		m.tube([hip,knee.lerp(hip,.57),knee,knee.lerp(heel,.36),heel],[.09,.083,.061,.067,.042],Color("2e2e44"),8)
		m.rod(knee.lerp(heel,.38),heel,.074,.058,"38283a")
		m.rod(knee.lerp(heel,.38),knee.lerp(heel,.43),.077,.076,"855641")
		m.oval(heel+Vector3(0,-.003,.041),Vector3(.068,.056,.127),"452b2a",8,4)
		m.box(Vector3(.101*x,.014,.043),Vector3(.118,.028,.224),"251d23")
		var shoulder:=Vector3(.191*x,1.289,0)
		var elbow:=Vector3(.243*x,1.0,.061) if carries else Vector3(.223*x,1.145,.211) if pose==Pose.SHARING else Vector3(.238*x,.997,-.028)
		var grip:=TRAY+Vector3(.157*x,-.016,-.009) if carries else BUN+Vector3(.066*x,-.06,.006) if pose==Pose.SHARING else Vector3(.251*x,.715,.062)
		var sleeve_start:=m._verts.size()
		m.tube([shoulder+Vector3(0,.048,0),shoulder.lerp(elbow,.29),elbow],[.058,.078,.054],Color(coat),8)
		var begin:=m._verts.size()
		m.rod(elbow,elbow.lerp(grip,.849),.061,.041,coat)
		m.rod(elbow.lerp(grip,.702),elbow.lerp(grip,.78),.05,.048,scarf)
		m.oval(grip,Vector3(.038,.076,.045),skin,7,4)
		m.oval(grip+Vector3(-.03*x,.004,.034),Vector3(.016,.038,.017),skin,5,3)
		if pose==Pose.SHARING:
			for j in range(begin,m._verts.size()):
				var u:=clampf((m._verts[j]-elbow).dot(grip-elbow)/(grip-elbow).length_squared(),0,1)
				m._colors[j].a=1.0-smoothstep(.08,.74,u)
		elif not carries:
			# A separate weight keeps the coat and satchel clear of the arm swing.
			for j in range(sleeve_start,m._verts.size()):m._colors[j].a=.5
	m.loft([[.688,.202,.143,0,0],[.891,.174,.131,0,0],[1.132,.182,.138,0,0],
			[1.295,.219,.122,0,0],[1.359,.107,.083,0,-.012]],Color(coat),10)
	m.rod(Vector3(0,.87,0),Vector3(0,.923,0),.174,.176,"623c31")
	m.rod(Vector3(0,1.311,0),Vector3(0,1.438,0),.081,.068,skin)
	m.rod(Vector3(0,1.331,0),Vector3(0,1.394,0),.141,.105,scarf)
	m.loft([[1.416,.044,.063,0,.04],[1.465,.079,.095,0,.034],[1.523,.102,.113,0,.019],
			[1.611,.099,.11,0,.008],[1.648,.061,.071,0,.002]],Color(skin),10)
	m.oval(Vector3(0,1.577,-.047),Vector3(.109,.117,.094),hair,8,4)
	for x:float in [-1,1]:
		m.oval(Vector3(.039*x,1.532,.124),Vector3(.016,.009,.009),"22192c",5,3)
		m.rod(Vector3(.019*x,1.554,.128),Vector3(.064*x,1.549,.107),.006,.004,hair,5)
		m.oval(Vector3(.099*x,1.515,.003),Vector3(.018,.037,.021),skin,5,3)
	m.rod(Vector3(0,1.535,.12),Vector3(0,1.495,.144),.008,.017,skin,6)
	m.rod(Vector3(-.022,1.461,.129),Vector3(.022,1.461,.129),.005,.005,"733534",5)
	m.rod(Vector3(0,1.599,0),Vector3(0,1.681,0),.135,.112,coat,10)
	m.rod(Vector3(0,1.581,0),Vector3(0,1.606,0),.137,.138,scarf,10)
	if piri:
		m.oval(Vector3(0,1.695,0),Vector3.ONE*.043,scarf,6,4)
		m.box(Vector3(0,1.155,-.175),Vector3(.272,.313,.131),"744233")
		m.box(Vector3(0,1.232,-.233),Vector3(.282,.076,.045),"e7a351")
	else:
		m.box(Vector3(0,1.578,.119),Vector3(.232,.019,.142),"1e2936")
		m.box(Vector3(0,1.643,.126),Vector3(.039,.039,.018),"ffd18d",Vector3(0,0,.785))
		for j in 3:m.box(Vector3(0,1.013+.093*j,.134),Vector3(.024,.024,.023),"f1bb5e")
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
uniform vec4 left_leg;
uniform vec4 right_leg;
uniform vec3 reach = vec3(0.0);
uniform bool sharing = false;
void vertex(){
	vec4 leg = VERTEX.x < 0.0 ? left_leg : right_leg;
	float height = VERTEX.y;
	float foot = 1.0-smoothstep(0.135,0.759,height);
	float knee = 1.0-smoothstep(0.0,0.289,abs(height-0.429));
	bool arm = !sharing && abs(COLOR.a-0.5)<0.01;
	if (sharing) {
		VERTEX += reach * (1.0-COLOR.a);
	}
	if (arm) {
		VERTEX.z -= leg.x*0.59*(1.0-smoothstep(0.7,1.31,height));
	} else {
		VERTEX.z += foot*leg.x + knee*leg.z;
	}
	VERTEX.y += mix(leg.w,leg.y,foot);
}
void fragment(){
	ALBEDO=OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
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

# A step spans half a stride. During stance the sole stays fixed in world
# space. On the stair, each successive contact uses the next brass tread.
static func _leg(distance:float,stairs:bool,side:float,turn:float,scale_factor:float,weight:float) -> Vector4:
	var half_step:=STEP if stairs else .691*scale_factor
	var steps:=distance/half_step
	var cycle:=fposmod(steps+(.5 if side<0 else 1.5),2.0)
	var swing:=maxf(cycle-1.0,0.0)
	var offset:=.5-cycle+2.0*smoothstep(0,1,swing)
	var lift:=sin(swing*PI)
	var forward:=turn*weight*half_step*offset/scale_factor
	var up:=weight*.105*lift
	if stairs:
		var contact:=clampf(steps+offset,0.0,9.0)
		up+=weight*(steps-contact)*HEIGHT/(9.0*scale_factor)
	# A common pelvis height prevents the chest from splitting as one
	# foot clears the floor. Duck under the station arch at the top.
	var plant:=absf(steps-roundf(steps))
	var drop:=-weight*(.012+.74*plant*plant*half_step*half_step)
	if stairs:
		drop-=weight*(.09+.173*(1.0-smoothstep(.0,1.75,steps)))
	# Two equal segments meet at the knee. Preserve length in mid-swing.
	var length:=Vector2(.724+drop-up,forward).length()
	var bend:=sqrt(maxf(.0,.364*.364-.25*length*length))
	return Vector4(forward,up,weight*maxf(.0,bend-.026),drop)

func sync(s:State,t:float,route:String,reduced:bool) -> void:
	var night:=s.minute>=1080 or s.minute<360
	var supper:=Transit.supper(s)
	var served:=supper==2
	var together:=served
	# While a customer holds a train, the crew works at the concourse
	# instead of trying to board the moving coach at the wrong stop.
	var held:=s.flags.has(Transit.CAB)
	var cycle:=fposmod(t+1.75,16.0)
	var gap:=smoothstep(0,.34,cycle)-smoothstep(3.14,3.5,cycle)
	if held:gap=Transit.gap(s)
	for i in 2:
		door[i].position=Vector3(-1.81+(-1 if i==0 else 1)*(.296+.59*gap),.67,.663)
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
		if reduced or held:away=8.0
		who.visible=reduced or held or cycle<board or cycle>=leave
		if not who.visible:
			together=false
			continue
		var gate:=Vector3(DOOR_X+side*.265,HEIGHT,PLATFORM)
		var landing:=Vector3(gate.x,0,PLATFORM+STEP*9)
		var foot:=Vector3(gate.x,0,-3.17 if served and i==0 else -3.31)
		var bend:=Vector3(destination.x,0,foot.z)
		var first:=landing.distance_to(foot)
		var across:=foot.distance_to(bend)
		var total:=first+across+bend.distance_to(destination)
		var distance:=maxf(.0,away-STAIRS)*PACE
		var walking:=true
		var stairs:=away<STAIRS
		var gaze:=destination.direction_to(Vector3(4,0,-2) if east else (Vector3(0,0,-3) if route=="rail" else Vector3(-4,0,-2)))
		if served:
			gaze=Vector3.BACK.rotated(Vector3.UP,-.78 if i else 1.83)
		elif i==1 and supper==1:
			gaze=Vector3(1,0,1)
		if stairs:
			who.position=gate.lerp(landing,away/STAIRS)
		elif distance<first:
			who.position=landing.move_toward(foot,distance)
		elif distance<first+across:
			who.position=foot.move_toward(bend,distance-first)
		elif distance<total:
			who.position=bend.move_toward(destination,distance-first-across)
		else:
			walking=false
			who.position=destination
		if walking:together=false
		var yaw:=signf(bend.x-foot.x)*PI*.5
		yaw*=smoothstep(first-.22,first+.22,distance)*(1.0-smoothstep(first+across-.22,first+across+.22,distance))
		if returning:yaw+=PI
		who.rotation.y=lerp_angle(yaw,atan2(gaze.x,gaze.z),smoothstep(total-.33,total,distance)) if walking else atan2(gaze.x,gaze.z)
		var stride:=away/STAIRS*9.0*STEP if stairs else distance
		var weight:=smoothstep(.0,.28,total-distance)*smoothstep(.0,.14,absf(away-STAIRS))
		var turn:=-1.0 if returning else 1.0
		var cloth:=who.material_override as ShaderMaterial
		cloth.set_shader_parameter("left_leg",_leg(stride,stairs,-1,turn,who.scale.y,weight))
		cloth.set_shader_parameter("right_leg",_leg(stride,stairs,1,turn,who.scale.y,weight))
	# The sealed tin changes owner on delivery. At the next shared stop,
	# Piri lifts one of the two buns from her mother's tray. The other stays.
	var conductor:=Pose.SERVING if together else Pose.DELIVERED if served else Pose.CONDUCTOR
	var piri:=Pose.SHARING if together else Pose.PACKED if supper==1 else Pose.PIRI
	if riders[0].mesh!=_people[conductor]: riders[0].mesh=_people[conductor]
	if riders[1].mesh!=_people[piri]: riders[1].mesh=_people[piri]
	(riders[1].material_override as ShaderMaterial).set_shader_parameter("sharing",together)
	if together:
		var source:=riders[1].transform.affine_inverse()*(riders[0].transform*OFFER)
		var u:=1.0 if reduced else smoothstep(6.59,7.62,cycle)
		var reach:=(source-BUN)*(1.0-u)+Vector3.UP*(.24*u*(1.0-u))
		(riders[1].material_override as ShaderMaterial).set_shader_parameter("reach",reach)

func pose_rider(actor:Node3D,s:State,reduced:bool) -> void:
	var at:=Transit.pose(s,reduced)
	if not at.is_finite():
		if _deck:_deck.hide()
		actor.position.y=Transit.height(s)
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
	var trip:Dictionary=s.flags[Transit.RIDE]
	var delta:Vector2=trip.end-trip.start
	_deck.rotation.y=atan2(delta.x,delta.y)
	actor.position=at
	actor.rotation.y=_deck.rotation.y
