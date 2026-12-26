extends Node3D
## Rainmarket. The hands solve against the work, and the bus and its riders
## sample the same clock. Nothing here owns simulation state or collision.
const State = preload("res://core/state.gd")
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const Citizen = preload("res://pilgrimage3d/figure_citizen.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const GOLD := "efb45c"
const INK := "242433"
const CREAM := "ffebc7"
const STATIONS := [Vector3(-4,0,-2.29),Vector3(-.37,0,-3),Vector3(4,0,-2.29)]
# coat, binding, hair, skin, cut
const COSTUME := {
	"Mina":["aa4737","f5ae4b","402138","b56945","apron"],
	"Toma":["223c58","43ac9f","93877c","945337","inn"],
	"Suri":["176263","ee9144","332439","d28a5b","glasses"],
	"Florist":["733250","f1b74c","aa5533","edb27e","doctor"],
	"Porter":["33718a","89d6c6","33252f","814633","hunter"]
}
const SOCKET := Vector3(.11,1.052,.403)
static var _kits: Dictionary = {}
static var _props: Dictionary[String,ArrayMesh] = {}
var mina: Figure
var toma: Figure
var suri: Figure
var riders: Array[Figure] = []
var pin: MeshInstance3D
var dough: MeshInstance3D
var driver: MeshInstance3D
var signal_disc: MeshInstance3D
var umbrellas: Array[MeshInstance3D] = []

func _init() -> void:
	name="RainPeople"
	mina=_resident("Mina",STATIONS[0])
	toma=_resident("Toma",STATIONS[1])
	suri=_resident("Suri",STATIONS[2])
	for id:String in ["Florist","Porter"]:
		var rider:=_resident(id,Vector3.ZERO,true)
		rider.scale=Vector3.ONE*(.85 if id=="Florist" else .92)
		riders.append(rider)
		var dome:=_prop(rider,id+"Parasol")
		umbrellas.append(dome)
	_prop(self,"Stalls")
	pin=_prop(mina,"RollingPin")
	dough=_prop(mina,"Pastry")
	driver=_prop(suri,"Screwdriver")
	signal_disc=_prop(toma,"Dispatch")

func _resident(id:String,p:Vector3,walking:=false) -> Figure:
	if not _kits.has(id):_cut(id,walking)
	var kit:Dictionary=_kits[id]
	var f:=Figure.new()
	f.name=id
	add_child(f)
	f.position=p
	f._origin=Y*.78
	f._body=f._joint(f,"body",kit.body)
	f._head=f._joint(f._body,"head",kit.head)
	for side:String in ["_l","_r"]:
		var sleeve:=f._joint(f._body,"arm"+side,kit.sleeve[side])
		f._joint(sleeve,"wrist"+side,kit.cuff[side])
		if walking:
			var leg:=f._joint(f._body,"leg"+side,kit.leg[side])
			f._joint(leg,"shin"+side,kit.shin)
	return f

func _cut(id:String,walking:bool) -> void:
	var m:=Ink.new()
	var c:Array=COSTUME[id]
	var jacket:String=c[0]
	var trim:String=c[1]
	var skin:String=c[3]
	var kit:={"sleeve":{},"cuff":{},"leg":{}}
	Citizen.Anatomy.garment(m,[jacket,trim,c[2],skin,"plain" if id=="Toma" else c[4]],false)
	if id=="Toma":
		# Double-breasted jacket, epaulettes and a brass fare box.
		for side:float in [-1,1]:
			m.box(Vector3(.215*side,.51,.005),Vector3(.128,.027,.154),GOLD)
			for row in 3:
				m.oval(Vector3(.077*side,.195+row*.085,.16),Vector3.ONE*.017,GOLD,5,3)
		m.box(Vector3(-.167,.045,.17),Vector3(.229,.169,.096),"743d33")
		for i in 4:
			m.rod(Vector3(-.246+.052*i,.0,.228),Vector3(-.246+.052*i,.12,.228),.024,.021,GOLD,6)
	elif id=="Suri":
		# Canvas tool roll and two crossed probes protruding from it.
		for d:float in [-1,1]:
			m.rod(Vector3(.167,.04,.141),Vector3(.174+.06*d,.21,.166),.015,.022,"d94f33" if d>0 else GOLD)
		m.box(Vector3(.182,.043,.148),Vector3(.143,.113,.085),"613637")
	elif walking:
		m.box(Vector3(0,.23,-.23),Vector3(.361,.355,.173),"6b4036")
		m.box(Vector3(0,.34,-.313),Vector3(.375,.127,.064),"aa643e")
		m.box(Vector3(0,.273,-.348),Vector3(.057,.068,.015),GOLD)
		for d:float in [-1,1]:
			m.rod(Vector3(.146*d,.43,-.215),Vector3(.162*d,.527,.115),.034,.026,"915334")
	kit.body=[Y*.78,m.finish()]
	Citizen.Anatomy.face(m,id,c)
	var hat_begin:=m._verts.size()
	if id=="Mina":
		# Folded flour kerchief with a double knot.
		m.loft([[.088,.223,.209,0,-.03],[.219,.241,.22,0,-.014],[.296,.141,.159,0,-.026]],Color(CREAM))
		m.rod(Y*.105,Y*.154,.237,.238,trim,12)
		for d:float in [-1,1]:
			m.oval(Vector3(.183,.207+.042*d,.145),Vector3(.091,.044,.04),jacket,7,4,Vector3(0,0,d*.44))
	elif id=="Toma":
		m.loft([[.065,.234,.242,0,0],[.188,.26,.27,0,.02],[.279,.224,.22,0,.009]],Color(jacket))
		m.rod(Y*.104,Y*.141,.252,.259,GOLD,12)
		m.oval(Vector3(0,.073,.202),Vector3(.206,.023,.159),INK,10,4,Vector3(.14,0,0))
		m.box(Vector3(0,.196,.284),Vector3(.07,.07,.022),GOLD,Vector3(0,0,PI*.25))
	elif id=="Suri":
		for d:float in [-1,1]:
			m.rod(X*.193*d,X*.248*d,.099,.083,INK,9)
			m.rod(X*.249*d,X*.26*d,.065,.053,trim,9)
			m.tube([X*.222*d,Vector3(.215*d,.188,.01),Vector3(.121*d,.28,.012),Y*.293],[.026],Color(INK))
	for i in range(hat_begin,m._verts.size()):
		m._verts[i]=m._verts[i]*.555+Vector3(0,.019,.084)
	kit.head=[Vector3(0,.738,-.053),m.finish()]
	for d:float in [-1,1]:
		var side:="_l" if d<0 else "_r"
		m.oval(Vector3.ZERO,Vector3(.098,.097,.106),jacket,7,4)
		m.rod(Y*.009,Y*-.309,.099,.072,jacket)
		m.rod(Y*-.221,Y*-.285,.087,.079,trim)
		kit.sleeve[side]=[Vector3(.253*d,.43,0),m.finish()]
		m.rod(Y*.02,Y*-.267+Z*.02,.074,.05,skin if id in ["Mina","Suri"] else jacket)
		m.rod(Y*-.181+Z*.015,Y*-.218+Z*.018,.066,.061,trim)
		m.oval(Figure.GRIP,Vector3(.063,.078,.066),skin,7,4)
		for finger in 4:
			m.rod(Vector3(-.015*d,-.32,-.011+.026*finger),Vector3(-.047*d,-.337,-.011+.026*finger),.015,.013,skin,4)
		m.rod(Figure.GRIP+Vector3(0,.034,.036),Figure.GRIP+Vector3(-.064*d,-.01,.035),.026,.02,skin,5)
		kit.cuff[side]=[Y*-.294,m.finish()]
		if walking:
			m.rod(Y*.034,Y*-.348,.109,.081,"383147")
			kit.leg[side]=[Vector3(.119*d,-.025,0),m.finish()]
	if walking:
		_boot(m,Y*-.429,trim)
		kit.shin=[Y*-.326,m.finish()]
	_kits[id]=kit

func _boot(m:Ink,p:Vector3,trim:String) -> void:
	m.rod(p+Y*.067,p+Y*.446,.065,.087,"402c37")
	m.rod(p+Y*.345,p+Y*.396,.096,.098,trim)
	m.oval(p+Vector3(0,.079,.042),Vector3(.091,.076,.153),"563335",7,4)
	m.oval(p+Vector3(0,.024,.042),Vector3(.094,.024,.157),INK,7,4)

func _prop(host:Node3D,id:String) -> MeshInstance3D:
	if not _props.has(id):
		var m:=Ink.new()
		match id:
			"Stalls":_stations(m)
			"RollingPin":
				m.rod(-X*.31,X*.31,.024,.024,"864728")
				m.rod(-X*.185,X*.185,.061,.061,"c37a39",12)
				m.rod(-X*.184+Y*.06,X*.184+Y*.06,.006,.006,"efae5d",4)
			"Pastry":m.oval(Vector3.ZERO,Vector3(.172,.041,.138),"ffda97",11,5)
			"Screwdriver":
				m.rod(Vector3.ZERO,Y*.142,.009,.012,"adcbd4")
				m.rod(Y*.092,Y*.245,.035,.033,"f97339",7)
				m.box(Vector3(0,.166,.031),Vector3(.019,.122,.013),INK)
			"Dispatch":
				m.rod(-Y*.057,Y*.317,.018,.02,"885035")
				m.rod(Y*.303-Z*.025,Y*.303+Z*.025,.149,.149,CREAM,12)
				for d:float in [-1,1]:
					m.rod(Y*.303+Z*.025*d,Y*.303+Z*.036*d,.119,.119,"26c98e" if d>0 else "d43a3e",12)
			_:_canopy(m,id=="FloristParasol")
		_props[id]=m.finish()
	var part:=MeshInstance3D.new()
	part.name=id
	part.mesh=_props[id]
	host.add_child(part)
	return part

func _stations(m:Ink) -> void:
	for i in STATIONS.size():
		var root_pos:Vector3=STATIONS[i]
		for d:float in [-1,1]:
			var foot:=root_pos+Vector3(.135*d,0,.058*d)
			_boot(m,foot,"92513f")
			m.rod(foot+Y*.352,root_pos+Vector3(.12*d,.825,0),.087,.113,"382f42")
		if i==1:continue
		var c:=root_pos+Z*.444
		m.box(c+Y*.795,Vector3(.98,.07,.482),"754137")
		m.box(c+Y*.814,Vector3(.985,.026,.49),GOLD)
		m.box(c+Y*.826,Vector3(.943,.008,.45),"d79e63" if i==0 else "31515e")
		for d:float in [-1,1]:
			for corner:float in [-1,1]:
				m.box(c+Vector3(.409*d,.388,.182*corner),Vector3(.072,.77,.071),"683a34")
			m.box(c+Vector3(0,.246,.182*d),Vector3(.845,.078,.053),"854633")
		if i==0:
			# Scored loaves cooling in a tin and a flour crock.
			m.box(c+Vector3(-.376,.849,0),Vector3(.186,.038,.402),"4b3d43")
			for row in 3:
				var bun:=c+Vector3(-.375,.912,-.139+.139*row)
				m.oval(bun,Vector3(.086,.061,.068),"c5762f",8,4)
				for d:float in [-1,1]:
					m.rod(bun+Vector3(.024*d,.043,-.042),bun+Vector3(.024*d,.05,.037),.009,.008,"ffd994",5)
			m.rod(c+Vector3(.388,.83,.04),c+Vector3(.388,.977,.04),.073,.092,"489899",10)
			m.oval(c+Vector3(.388,.978,.04),Vector3(.082,.027,.081),CREAM,8,4)
		else:
			var radio:=c+Y*.941
			m.box(radio,Vector3(.388,.222,.205),"a04f31")
			m.box(radio+Z*.106,Vector3(.364,.195,.019),"382b35")
			for line in 6:
				m.box(radio+Vector3(-.084,-.067+.027*line,.12),Vector3(.158,.011,.009),GOLD)
			m.box(radio+Vector3(.092,.044,.121),Vector3(.138,.052,.016),"ffe9a0")
			for j in 2:
				var knob:=radio+Vector3(.056+.074*j,-.036,.119)
				m.rod(knob,knob+Z*.024,.026,.022,GOLD)
			m.rod(radio+Vector3(-.159,.11,.067),radio+Vector3(-.282,.482,.063),.009,.006,"a4bec7")
			m.rod(SOCKET+root_pos-Y*.004,SOCKET+root_pos+Y*.004,.025,.025,INK)
			for d:float in [-1,1]:
				m.tube([radio+X*.185*d,radio+X*.252*d,radio+Vector3(.316*d,-.084,-.081),radio+Vector3(.409*d,-.085,.162)],[.012],Color("dd5340" if d>0 else "5edbcd"),5)

func _canopy(m:Ink,warm:bool) -> void:
	var hub:=Y*1.06
	m.tube([X*-.079-Y*.047,X*-.076-Y*.107,X*-.041-Y*.127,Y*-.104,Y*1.139],[.017],Color(GOLD),5)
	for i in 10:
		var a:=Vector3(sin(i*TAU/10),0,cos(i*TAU/10))
		var b:=a.rotated(Y,TAU/10)
		var seam:=a*.441+Y*.956
		var rim:=a*.644+Y*.744
		var tint:=Color("e35e3c" if warm else "418bbe").lightened(.24 if i%2 else 0.0)
		m.tri(hub,seam,seam.rotated(Y,TAU/10),tint)
		m.quad(seam,rim,rim.rotated(Y,TAU/10),seam.rotated(Y,TAU/10),tint)
		m.rod(rim,b*.644+Y*.744,.011,.011,CREAM,4)
		m.tube([hub,seam,rim],[.008],Color(GOLD),4)

# The workbench can keep moving during a conversation. Departures,
# signals and foot traffic always follow the same simulation clock.
var _work_offset:=0.0

func sync(s:State,reduced:bool,reading:float=0.) -> void:
	if not reduced:
		_work_offset+=clampf(reading,0.,0.1)
	var t:=0.0 if reduced else s.elapsed
	var work:=0.0 if reduced else t+_work_offset
	var service:bool=s.flags.get("market_lights",false)==true
	_bake(work)
	_repair(work)
	_dispatch(t,service)
	# Give a visitor a glance between strokes, then return to the job.
	for f:Figure in [mina,toma,suri]:
		var delta:=s.pos-Vector2(f.position.x,f.position.z)
		if delta.length_squared()<4.0 and delta.y>-.25:
			var glance:=smoothstep(-.35,.66,cos(work*1.8+f.position.x))
			f._head.rotation.y=lerpf(f._head.rotation.y,clampf(atan2(delta.x,delta.y),-1.0,1.0),glance)
			f._head.rotation.x=lerpf(f._head.rotation.x,-f._body.rotation.x+.125,glance)
	for i in 2:_commute(i,s,t,service,reduced)

func _hands(f:Figure,left:Vector3,right:Vector3) -> void:
	var frame:=f._body.transform.affine_inverse()
	f._reach(frame*left,-1)
	f._reach(frame*right,1)

func _bake(t:float) -> void:
	# A double pass, then lift the pin while the sheet springs back.
	var phase:=fposmod(t,4.5)
	var lift:=smoothstep(3.0,3.55,phase)-smoothstep(3.89,4.5,phase)
	var press:=.5-.5*cos(minf(phase,3.0)*TAU/1.5)
	var z:=.328+.177*press
	var squash:=press*(1.0-lift)
	dough.position=Vector3(0,.835,.421)
	dough.scale=Vector3(1.0+.068*squash,1.0-.362*squash,1.0+.285*squash)
	pin.position=Vector3(0,.927-.014*squash+.167*lift,z)
	pin.rotation.x=(z-.328)/.061
	mina._body.rotation.x=.104+.172*press-.072*lift
	mina._head.rotation=Vector3(.371-.174*press-.37*lift,.3*lift,.04*sin(t*2.2))
	_hands(mina,pin.position-X*.248,pin.position+X*.248)

func _repair(t:float) -> void:
	# Engage the actual screw, turn in short strokes, then tip an ear
	# towards the speaker. Her other hand braces the side of the set.
	var p:=fposmod(t+.94,5.31)
	var listen:=smoothstep(2.89,3.52,p)-smoothstep(4.61,5.31,p)
	var turn:=sin(p*7.7)
	driver.position=SOCKET+Vector3(.136,.154,-.013)*listen
	driver.rotation=Vector3(.081*listen,.92*turn*(1.0-listen),-.472*listen)
	suri._body.rotation=Vector3(.185+.16*listen,.105*listen,0)
	suri._head.rotation=Vector3(.28-.208*listen,.05*turn+.43*listen,-.33*listen)
	_hands(suri,Vector3(-.221,.959,.388),driver.transform*(Y*.166))

func _dispatch(t:float,service:bool) -> void:
	var phase:=fposmod(t+9.,18.)-9.
	var hail:=smoothstep(-4.5,-2.38,phase)-smoothstep(2.2,3.88,phase)
	var clear:=smoothstep(1.28,2.26,phase)-smoothstep(3.56,4.69,phase) if service else 0.
	var sweep:=sin(phase*4.8)*clear
	toma._body.rotation.y=-.214*hail
	toma._head.rotation=Vector3(.21-.32*hail,.42*sin(.8*t)+.71*hail,-.067*hail)
	signal_disc.position=Vector3(-.29-.176*hail, .806+.519*hail+.156*clear+.067*sweep,.243)
	signal_disc.rotation=Vector3(0,PI*(1.-clear),.162+.49*sweep)
	_hands(toma,signal_disc.position,Vector3(.173+.203*hail,.94+.17*hail,.245+.092*hail))

# Distances along the platform path in metres. The turn onto the pavement
# precedes the canopy posts and the final approach keeps the stalls clear.
func _route(d:float,side:float,service:bool) -> Vector3:
	var corner:=Vector3(.18*side,0,-3.79)
	var turn:=Vector3(2.88*side,0,-3.79)
	var end:=Vector3(2.88*side,0,-1.54)
	if d<2.14:
		if not service:return Vector3(1.21*side,0,-2.49).lerp(Vector3(1.21*side,0,-3.79),clampf(d/2.14,0,1))
		var pos:=corner+Z*(maxf(0,d)-2.14)
		pos.y=.084*(1.0-smoothstep(.24,.71,d))
		return pos
	if d<4.84:
		if not service:corner.x=1.21*side
		return corner.lerp(turn,(d-2.14)/2.7)
	return turn.lerp(end,clampf((d-4.84)/2.25,0,1))

func _commute(i:int,s:State,t:float,service:bool,reduced:bool) -> void:
	# Both inward riders clear the doorway before passengers alight.
	# At dusk the florist visits the radio stall and the porter buys bread.
	var exit_time:=1.13+i*1.02
	var board_time:=15.85+i*1.02
	var out:=fposmod(t-exit_time,18.)
	var back:=fposmod(board_time-t,18.)
	# Sample the shift at the shared stop, before either exit. A change
	# of platform only happens inside the bus, never mid-stride.
	var today:=fposmod(snappedf(s.minute+s.clock-out-exit_time,.001),1440.)
	var evening:=service and (today>=1020. or today<360.)
	var side:float=1.0 if (i==1)!=evening else -1.0
	var rider:=riders[i]
	rider.visible=reduced or not service or out<=board_time-exit_time
	if not rider.visible:return
	var returning:=back<out
	var d:=minf(out,back)*1.48
	if not service:
		var round_trip:=fposmod(t+8.8*i,18.)
		returning=round_trip>9.
		var night:=1.0-smoothstep(-.16,.24,sin((s.minute+s.clock-360.)*PI/720.))
		var wait:=lerpf(1.42,2.33,night)
		d=clampf((minf(round_trip,18.-round_trip)-wait)*1.146,0,7.36)
	if reduced:d=7.65
	var pace:=smoothstep(0.,.3,d)*(1.-smoothstep(6.84,7.14,d))
	if not service and d<4.84:pace*=.69
	var place:=_route(d,side,service)
	var direction:=_route(d+.31,side,service)-_route(d-.31,side,service)
	if returning:direction=-direction
	var facing:=atan2(direction.x,direction.z)
	var angle:=lerp_angle(facing,side*2.04,smoothstep(6.72,7.09,d))
	if not service:angle=lerp_angle(-side*2.49,angle,smoothstep(0.,.45,d))
	var near:=Vector2(place.x,place.z)-s.pos
	# Keep a clear sight line to the visitor. The umbrella also folds
	# to pass under the stop roof and through the narrow door.
	if near.length()<.71 and place.z> -4.:
		var escape:=near.normalized() if near.length()>.01 else Vector2(-side,0)
		place+=Vector3(escape.x,0,escape.y)*(.71-near.length())
	rider.position=place
	rider.rotation.y=angle
	rider.pose(t*.91+i*.39,pace,"walk",0.)
	var umbrella:=umbrellas[i]
	var spread:=smoothstep(.69,1.47,near.length())
	if service:spread*=smoothstep(2.35,3.27,d)
	umbrella.scale=Vector3(.117+.883*spread,.836+.164*spread,.117+.883*spread)
	umbrella.rotation=Vector3(-.201*spread,.21*sin(.77*t+i),.15*spread+.023*sin(6.1*t)*pace)
	umbrella.position=Vector3(.291,1.222+.023*sin(t*7.64)*pace,.306)
	rider._reach(rider._body.transform.affine_inverse()*umbrella.position)
