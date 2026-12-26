extends Node3D
## Rowan follows the paved lane between the workbench and the tavern.
## The log bundle passes from trestle to arms to rack without duplication.
const State = preload("res://core/state.gd")
const Delivery = preload("res://community/firewood.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const Road = preload("res://world/southbank.gd")
const DOOR := Vector2(Road.PLOTS.tavern)+Vector2(0,2)
const RACK := DOOR+Vector2(-1.85,.19)
const SOUTH_DROP := Vector3(RACK.x,.735,RACK.y)
const DEPART := 1.8
const WALK := Delivery.SOUTH_SET_DOWN-DEPART-2.0
const RETURN := Delivery.SOUTH_SET_DOWN+1.3
const HOME := RETURN+WALK
static var _street: Curve2D
const START := Vector2(-3.94,3.22)
const TURN := Vector2(-2.18,3.22)
const END := Vector2(-2.18,-2.82)
const DROP := Vector3(-2.18,0.735,-3.25)
var carrier: Figure
var load_mesh: MeshInstance3D
var rack: MeshInstance3D
var stew: MeshInstance3D
var vapor: Array[MeshInstance3D] = []
var _shadow: QuadMesh

func _make(model: Mesh) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=model
	add_child(part)
	return part

func _prepare_lane() -> void:
	var m:=Ink.new()
	for n: int in 5:
		var base:=Vector3(0,0.137*float(n>=3),0.155*(n-1 if n<3 else n-3.5))
		var a:=base+Vector3(-0.43+0.023*n,0,0)
		var b:=base+Vector3(0.39-0.012*n,0.015*sin(n*3.9),0)
		m.rod(a,b,0.087,0.079,["653329","89462c","81432f","542c25","733e29"][n],9)
		for side: int in [-1,1]:
			var p:=a if side<0 else b
			var dir:=Vector3.RIGHT*side
			m.rod(p,p+dir*0.009,0.072,0.07,"efb768",9)
			m.rod(p+dir*0.01,p+dir*0.013,0.045,0.043,"cc813e",8)
			m.rod(p+dir*0.014,p+dir*0.016,0.025,0.02,"e9a55a",6)
		m.rod(a+Vector3(0.04,0.066,0.026),b+Vector3(-0.03,0.065,0.044),0.012,0.008,"ab6534",4)
	for x in [-0.205,0.205]:
		m.ring(Vector3(x,0.04,0),Vector2(0.253,0.177),0.019,"d39855",Vector3(0,PI/2,0))
		m.ring(Vector3(x+0.036,0.04,0),Vector2(0.253,0.177),0.014,"edd084",Vector3(0,PI/2,0))
	load_mesh=_make(m.finish())
	# Sawbuck with iron shoes and brass pins.
	for x in [-0.3,0.3]:
		for z: int in [-1,1]:
			m.box(Vector3(x,0.33,0),Vector3(.074,.85,.076),"81422a",Vector3(z*.75,0,0))
			m.box(Vector3(x,0.046,z*.265),Vector3(.093,.09,.112),"303646")
			m.box(Vector3(x,.59,z*.242),Vector3(.096,.17,.077),"ab6b40")
		m.rod(Vector3(x-.047,.33,0),Vector3(x+.047,.33,0),.036,.036,"ebb95e")
	m.box(Vector3(0,.54,0),Vector3(.84,.09,.41),"542e22")
	m.box(Vector3(0,.225,0),Vector3(.77,.083,.086),"7c4230")
	rack=_make(m.finish())
	rack.position=Vector3(DROP.x,0,DROP.z)
	carrier=Figure.new()
	add_child(carrier)
	carrier.configure("rowan",false,"",true)
	var shade:=MeshInstance3D.new()
	shade.mesh=_shadow
	shade.position.y=.05
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	carrier.add_child(shade)

func _meal() -> void:
	stew=_make(preload("res://pilgrimage3d/kitchen_dishes.gd").make("stew"))
	stew.position=Vector3(0.055,1.047,-0.93)
	stew.scale=Vector3.ONE*1.31
	var m:=Ink.new()
	m.tube([Vector3.ZERO, Vector3(0.04,.12,0),Vector3(-.035,.265,0),Vector3(.03,.4,0)],[.015,.022,.014,.001],Color("e0eaea"),5)
	var steam:=m.finish()
	var soft:=StandardMaterial3D.new()
	soft.albedo_color=Color("#ffefc56b")
	soft.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 3:
		var curl:=_make(steam)
		curl.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		curl.material_override=soft
		vapor.append(curl)

static func path(t: float) -> Vector2:
	if t<=1.8:return START
	if t<3.5:return START.lerp(TURN,(t-1.8)/1.7)
	if t<9.6:return TURN.lerp(END,(t-3.5)/6.1)
	if t<=12.3:return END
	if t<18.4:return END.lerp(TURN,(t-12.3)/6.1)
	if t<20.1:return TURN.lerp(START,(t-18.4)/1.7)
	return START

# Travel by distance on protected streets. Round the corners within their
# cells, then pass on the street side of the pennant and the wood rack.
static func street() -> Curve2D:
	if _street: return _street
	_street=Curve2D.new()
	_street.bake_interval=.035
	_street.add_point(Vector2(-5,4))
	_street.add_point(Vector2(-5,4.66),Vector2.ZERO,Vector2(0,.19))
	_street.add_point(Vector2(-5.34,5),Vector2(.19,0))
	_street.add_point(Vector2(-6.52,5),Vector2.ZERO,Vector2(-.266,0))
	_street.add_point(Vector2(-7,5.48),Vector2(0,-.266))
	_street.add_point(Vector2(-7,21.5),Vector2.ZERO,Vector2(0,.276))
	_street.add_point(Vector2(-6.5,22),Vector2(-.276,0))
	_street.add_point(Vector2(-3.53,22),Vector2.ZERO,Vector2(.64,0))
	_street.add_point(Vector2(-1.92,22.62),Vector2(-.64,0))
	_street.add_point(RACK+Vector2.DOWN*.43)
	return _street

static func distance_along(t: float) -> float:
	return street().get_baked_length()*clampf(minf(t-DEPART,HOME-t)/WALK,0.,1.)

static func heading(t: float, d: float) -> float:
	var direction:=street().sample_baked(d+.19)-street().sample_baked(maxf(.0,d-.19))
	var yaw:=atan2(direction.x,direction.y)
	if t<DEPART: return lerp_angle(PI/2,0.,smoothstep(1.12,DEPART,t))
	if t<=RETURN:
		yaw=lerp_angle(yaw,PI,smoothstep(DEPART+WALK,DEPART+WALK+.74,t))
		return lerp_angle(yaw,PI*1.5,smoothstep(RETURN-.86,RETURN,t))
	return yaw+PI

func sync(s: State, quiet: bool, shadow: QuadMesh) -> void:
	var t:=Delivery.age(s)
	var south:bool=s.flags.get("southbank",false)==true
	var arrival:=Delivery.arrival(s)
	var nearest:=s.pos.clamp(Vector2(-7,4),DOOR+Vector2.DOWN) if south else Vector2.ZERO
	var outside:=s.mode=="field" and s.region==0 and s.pos.distance_squared_to(nearest)<280 and t>=0 and t<arrival+1440.0
	var dining:=s.mode=="room" and s.place=="tavern" and t>=arrival and Delivery.waiting(s)
	visible=outside or dining
	if not visible:return
	if outside and not carrier:
		_shadow=shadow
		_prepare_lane()
	if carrier:
		carrier.visible=outside and t<(HOME if south else 20.1)
		load_mesh.visible=outside
		rack.visible=outside
	if dining and not stew:_meal()
	if stew:
		stew.visible=dining
		for i in vapor.size():
			var plume:=vapor[i]
			plume.visible=dining and not quiet
			if not plume.visible:continue
			var u:=fposmod(t*.72+i/3.0,1.0)
			plume.position=stew.position+Vector3(.085*(i-1),.18+u*.37,0)
			plume.rotation.y=t*2.5+i*1.6
			plume.scale=Vector3.ONE*(.22+.50*sin(PI*u))
	if not outside:return
	var drop:=SOUTH_DROP if south else DROP
	rack.position=Vector3(drop.x,0,drop.z)
	if t>=arrival:
		load_mesh.position=drop
		load_mesh.rotation=Vector3(0,PI if south else 0.,0)
	if not carrier.visible:return
	var p:=path(t)
	var walking:=t>1.8 and t<9.6 or t>12.3 and t<20.1
	var angle:=PI/2*smoothstep(1.14,1.8,t)+PI/2*smoothstep(3.1,3.9,t)
	angle-=PI*smoothstep(11.48,12.3,t)+PI/2*smoothstep(18.05,18.73,t)
	var distance:=-1.
	if south:
		distance=distance_along(t)
		p=street().sample_baked(distance)
		walking=(t>DEPART and t<DEPART+WALK) or (t>RETURN and t<HOME)
		angle=heading(t,distance)
	carrier.rotation.y=angle
	carrier.position=Vector3(p.x,0,p.y)
	var travel:=street().get_baked_length()-distance if south and t>RETURN else distance
	carrier.pose(0.0 if quiet else t*.72,1.0 if walking and not quiet else 0.0,"walk" if walking else "idle",0,travel)
	var lift:=smoothstep(.32,1.2,t)*(1.0-smoothstep(arrival-1.2,arrival,t))
	var holding:=t<arrival+.28
	if holding:
		carrier._body.rotation.x=.36-.27*lift
		carrier._head.rotation.x=.19*(1.0-lift)
		var pickup:=.975 if south and t<DEPART else .735
		if pickup<.8:
			carrier._body.position.y-=.168*(1.-lift)
			carrier.plant_feet()
		var point:=Vector3(0,lerpf(pickup,carrier._body.position.y+.270,lift),.43)
		if t<arrival:
			load_mesh.transform=carrier.transform*Transform3D(Basis.IDENTITY,point)
		for side: int in [-1,1]:
			var grip:=point+Vector3(side*.222,-.064,.051)
			carrier._reach(carrier._body.transform.affine_inverse()*grip,side)
