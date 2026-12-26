extends Node3D
## A clockwork courier balanced on Wren's palm. The two wing hinges move
## independently of the body. Nothing in this scene advances the calendar.
const Model=preload("res://pilgrimage3d/prop_batch.gd")
const Figure=preload("res://pilgrimage3d/figures.gd")
const GOLD:=Color("f4b94e")
const PEARL:=Color("fff5d1")
const INK:=Color("202338")
const TEAL:=Color("087574")
const CORAL:=Color("d64633")
const PERIOD:=6.4

var left:=MeshInstance3D.new()
var right:=MeshInstance3D.new()
var parcel:=MeshInstance3D.new()
var kind: String
var time:=0.0
var perch:=Vector3.ZERO

func _init(material: String)->void:
	name="WrenBird"
	kind=material
	var bright:=Color("63e2ec") if kind=="cloth" else Color("ffb94a")
	var dark:=Color("255899") if kind=="cloth" else Color("b54320")
	var m:=Model.new()
	# Ivory breast, enameled cap, brass axles and a heart cut from a blue stone.
	m.pot(Vector3(0,.005,-.045),Vector3(.135,.133,.218),TEAL,12)
	m.pot(Vector3(0,-.023,.083),Vector3(.114,.104,.119),PEARL)
	m.pot(Vector3(0,.107,.102),Vector3(.123,.107,.121),TEAL,12)
	m.tube(Vector3(0,.106,.191),Vector3(0,.072,.311),.053,.004,GOLD,7)
	for side: int in [-1,1]:
		m.pot(Vector3(.091*side,.12,.176),Vector3(.034,.039,.034),GOLD,8)
		m.pot(Vector3(.105*side,.122,.187),Vector3.ONE*.026,INK,8)
		m.pot(Vector3(.115*side,.134,.205),Vector3.ONE*.010,PEARL,6)
		m.tube(Vector3(.06*side,-.074,.022),Vector3(.053*side,-.156,.016),.018,.014,GOLD,6)
		m.tube(Vector3(.053*side,-.156,.016),Vector3(.039*side,-.156,.080),.016,.008,GOLD,6)
		m.timber.ell(Vector3(side*.072,.015,-.303),Vector3(.052,.023,.178),bright,Vector3(.14,-side*.33,0),7)
		m.pot(Vector3(.125*side,.037,-.007),Vector3.ONE*.037,GOLD,7)
	m.box(Vector3(0,-.018,.20),Vector3(.071,.071,.022),GOLD,Vector3(0,0,PI/4.0))
	m.glow(Vector3(0,-.018,.216),Vector3(.033,.033,.012),Color("8cfff1"))
	m.timber.ell(Vector3(0,.011,-.318),Vector3(.045,.016,.17),dark,Vector3(.12,0,0),7)
	var baked:=m.bake(true)
	for i in 2:
		var mesh_part:=MeshInstance3D.new()
		mesh_part.mesh=baked[i]
		add_child(mesh_part)
	for side: int in [-1,1]:
		var wing:=right if side==1 else left
		var w:=Model.new()
		wing.position=Vector3(.105*side,.063,-.021)
		# Long swept primaries beneath lighter overlapping coverts.
		for feather: int in 6:
			var a:=.12+.185*feather
			var ray:=Vector3(cos(a)*side,0,-sin(a))
			var radius:=.49-.026*feather
			var angle:=Vector3(0,a*side,0)
			w.timber.ell(ray*radius*.50+Vector3.DOWN*feather*.003,Vector3(radius*.55,.019,.054),dark if feather%2 else bright,angle,8)
			w.timber.ell(ray*radius*.31+Vector3.UP*.021,Vector3(radius*.31,.023,.049),bright if feather%2 else PEARL,angle,8)
		w.tube(Vector3.ZERO,Vector3(.387*side,.015,-.039),.024,.013,GOLD,6)
		wing.mesh=w.timber.finish()
		add_child(wing)
	var letter:=Model.new()
	letter.box(Vector3(0,.025,.298),Vector3(.203,.128,.023),PEARL)
	for side: int in [-1,1]:
		letter.tube(Vector3(.097*side,.085,.312),Vector3(0,.022,.312),.004,.004,INK,5)
	letter.pot(Vector3(0,.021,.317),Vector3(.024,.024,.011),CORAL,7)
	parcel.mesh=letter.timber.finish()
	add_child(parcel)

func play(wren: Figure,dt: float,still: bool,letter: bool)->void:
	show()
	parcel.visible=letter
	if not still:
		time=fposmod(time+clampf(dt,0.0,.1),PERIOD)
	var t:=.68 if still else time
	var fly:=smoothstep(.95,1.97,t)-smoothstep(4.35,5.48,t)
	var lift:=smoothstep(.18,.99,t)-smoothstep(1.3,2.1,t)+smoothstep(4.37,5.18,t)-smoothstep(5.5,6.34,t)
	var u:=clampf((t-.95)/4.53,0,1)*TAU
	var flap:=.5+.5*cos((t-.95)*TAU*13/4.53)
	var beat:=lerpf(.22+.09*lift,-.32+1.29*flap,fly)
	left.rotation.z=-beat
	right.rotation.z=beat
	wren.occupation("",0,true)
	wren.rotation.y=.53
	wren._head.rotation=Vector3(.26-.58*fly,.22+.27*sin(u)*fly,-.05*lift)
	var hand:=Vector3(.28,.257+.33*lift,.414+.077*lift)
	wren._reach(hand)
	wren._reach(Vector3(-.29,.088+.25*fly,.245),-1)
	perch=wren._body.transform*hand+Vector3.UP*.179
	position=perch+Vector3(.63*sin(u),1.41+.074*flap,.8-.62*cos(u))*fly
	rotation=Vector3(.12*fly*sin(u),.38-.84*sin(u)*fly,-.25*cos(u)*fly)
