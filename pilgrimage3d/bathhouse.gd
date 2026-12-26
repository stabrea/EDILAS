extends Node3D
## A high gravity-fed copper header, a tiled wet area and linen storage.
const State = preload("res://core/state.gd")
const Bath = preload("res://journey/bath.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")

const U := Vector3.UP
const R := Vector3.RIGHT
const F := Vector3.BACK
const CYAN := Color("#65e9da")
const INK := Color("#162133")
const BLUE := Color("#225165")
const CREAM := Color("#ffdda2")
const WALNUT := Color("#503032")
const PINE := Color("#a25a3b")
const COPPER := Color("#bb6641")
const TEAK := Color("#6b382b")
const BRONZE := Color("#de9249")
const GOLD := Color("#f7c866")
const GREEN := Color("#2b6b58")
const TANK := Vector3(-4,0,-2)
const SPRAY := Vector3(0,0,-3)
const CABINET := Vector3(4,0,-2)
const TOWELS := [Color("#2498a1"),Color("#cd4a50"),Color("#e2a135")]
var _floor: MeshInstance3D
var _rim: MeshInstance3D
var _float: MeshInstance3D
var _column: MeshInstance3D
var _pail: MeshInstance3D
var _cloth: MeshInstance3D
var _valve: MeshInstance3D
var _spray := ImmediateMesh.new()
var _water := StandardMaterial3D.new()
var _haze: MeshInstance3D
var _style := -1
var _last := -1
var _session := -1
static var _library := {}

func _init() -> void:
	hide()
	name="Bathhouse"

func _part(label: String, geo: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = label
	n.mesh = geo
	n.position = at
	add_child(n)
	return n

func _build() -> void:
	if not _library.has("room"):
		var m := Batch.new()
		_shell(m)
		_tank(m)
		_shower(m)
		_wardrobe(m)
		var room := m.bake(true)
		_library.room=room[0]
		_library.glass=room[1]
		m = Batch.new()
		m.tube(-U*.017,Vector3.ZERO,.525,.525,Color("#3aacc0"),18)
		for i: int in 3:
			m.box(Vector3(-.19+i*.13,.003,.09+i*.087),Vector3(.158,.007,.024),CYAN,Vector3(0,.24,0))
		_library.water=m.bake(true)[0]
		m = Batch.new()
		m.glow(U*.5,Vector3(.061,1.,.018),CYAN)
		_library.column=m.bake(true)[1]
		m = Batch.new()
		for i: int in 10:
			var angle := TAU*i/10.
			var p := R.rotated(U,angle)*.144
			m.box(p+U*.115,Vector3(.025,.242,.091),PINE.darkened((i%3)*.13),Vector3(0,angle,0))
			for h: float in [.029,.189]:
				m.box(p*1.091+U*h,Vector3(.022,.029,.097),BRONZE,Vector3(0,angle,0))
		m.tube(-U*.012,U*.018,.143,.143,WALNUT,10)
		for i: int in 8:
			var a := R.rotated(F,PI*i/8.)
			var b := a.rotated(F,PI/8.)
			m.tube(a*.153+U*.175,b*.153+U*.175,.013,.013,GOLD,5)
		_library.pail=m.bake(true)[0]
		m = Batch.new()
		for i: int in 10:
			var v := R.rotated(F,TAU*i/10.0)
			m.tube(v*.145,v.rotated(F,TAU/10)*.145,.019,.019,BRONZE,6)
			if i%2==0:
				m.tube(Vector3.ZERO,v*.145,.012,.012,GOLD,5)
		m.tube(-F*.036,F*.059,.043,.032,Color("#dc5954"),8)
		_library.wheel=m.bake(true)[0]
	_floor = _part("CedarAndTile",_library.room)
	_rim = _part("StainedGlass",_library.glass)
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_float = _part("Waterline",_library.water,TANK)
	_column = _part("Level",_library.column,TANK+Vector3(0,.239,.678))
	_column.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pail = _part("CisternPail",_library.pail)
	_valve = _part("Spigot",_library.wheel,SPRAY+Vector3(.684,1.18,.57))
	_cloth = _part("Laundry",null)
	_water.vertex_color_use_as_albedo=true
	_water.vertex_color_is_srgb=true
	_water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_water.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_water.cull_mode=BaseMaterial3D.CULL_DISABLED
	_haze = _part("MistAndDroplets",_spray)
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x: float in [-2.32,2.32]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x,1.95,-3.40)
		lamp.light_color = Color("#ffbd74")
		lamp.light_energy=1.38
		lamp.omni_range=4.4
		add_child(lamp)

static func _shell(m: Batch) -> void:
	m.box(Vector3(0,-.29,0),Vector3(13.29,.39,9.33),WALNUT)
	m.box(Vector3(0,-.14,0),Vector3(13.32,.058,9.36),BRONZE)
	# Quarter-staggered warm slats around a blue wet floor.
	for row: int in 36:
		var z := -4.375+row*.25
		for c: int in 6:
			var left := -6.5 if c==0 else -6.5+(c-1)*2.6+(.42+(row%4)*.54)
			var right := 6.5 if c==5 else -6.5+c*2.6+(.42+(row%4)*.54)
			var bark := PINE.darkened(.07+.23*absf(sin(row*31+c*57)))
			m.box(Vector3((left+right)*.5,-.062,z),Vector3(right-left-.008,.112,.243),bark)
	# Slate shower apron with a repeating inlaid band.
	m.box(Vector3(-2,.001,-2.01),Vector3(6.7,.016,4.18),INK)
	for x: int in 13:
		for z: int in 8:
			var p := Vector3((x-6)*.51-2,.01,(z-3.5)*.51-2.01)
			var edge := x in [0,12] or z in [0,7]
			m.box(p,Vector3(.498,.019,.498),BLUE.lightened(.06*absf(sin(x*17+z*.21))) if not edge else GREEN)
			if edge:
				m.box(p+U*.012,Vector3(.161,.01,.161),GOLD if (x+z)%2 else CREAM,Vector3(0,.785,0))
				m.box(p+U*.02,Vector3(.084,.01,.084),BLUE,Vector3(0,.785,0))
	for side: int in 2:
		var offset := Vector3(-6.54,0,-4.54)
		var along := R if side==0 else F
		var front := F if side==0 else R
		var span := 13 if side==0 else 9
		var mid := offset+along*span*.5
		m.box(mid+U*1.25,along*span+front*.154+U*2.62,Color("#ad8467"))
		for i: int in span*3:
			m.box(offset+along*((i+.5)/3.)+front*.097+U*.49,along*.324+U*.986+front*.05,BLUE.lightened(.04*(i%3)))
		for h: float in [.1,1.,2.39,2.6]:
			m.box(mid+U*h,along*(span+.17)+front*.276+U*.12,WALNUT)
			m.box(mid+U*(h+.06),along*span+front*.29+U*.024,BRONZE)
		for i: int in range(0,span+1,2):
			m.box(offset+along*i+U*1.3,Vector3(.18,2.68,.19),TEAK)
		for i: int in ([1,5,9,11] if side==0 else [1,5,7]):
			var pane := offset+along*i+front*.135+U*1.71
			m.box(pane,along*1.13+U*.99+front*.13,WALNUT)
			for a: int in [-1,0,1]:
				for b: int in [-1,1]:
					m.glow(pane+front*.075+along*(a*.313)+U*(b*.2),along*.278+U*.36+front*.026,CREAM if a==0 else Color("#81aeba"))
			m.box(pane+front*.09-U*.526,along*1.27+U*.082+front*.29,PINE)
	# Low foreground coping keeps the threshold visible.
	for edge: int in [-1,1]:
		m.box(Vector3(edge*3.656,.111,4.54),Vector3(5.75,.26,.18),WALNUT)
		m.box(Vector3(edge*3.656,.242,4.54),Vector3(5.76,.025,.206),BRONZE)
	m.box(Vector3(6.527,.111,0),Vector3(.18,.26,9.18),WALNUT)
	m.box(Vector3(6.527,.242,0),Vector3(.206,.025,9.18),BRONZE)
	m.box(Vector3(0,.007,2.94),Vector3(1.5,.026,3.16),Color("#8a354a"))
	for i: int in 5:
		m.box(Vector3(0,.026,1.64+i*.59),Vector3(.265,.009,.265),GOLD,Vector3(0,.785,0))
		m.box(Vector3(0,.034,1.64+i*.59),Vector3(.19,.01,.19),Color("#803046"),Vector3(0,.785,0))
	for side: int in [-1,1]:
		m.box(Vector3(.65*side,.034,2.94),Vector3(.034,.01,3.16),CREAM)
		m.box(Vector3(.155*side,.055,4.16),Vector3(.436,.019,.072),CREAM,Vector3(0,.61*side,0))
	m.box(Vector3(0,.03,4.61),Vector3(1.55,.085,.212),PINE)

static func _pipe(m: Batch, points: Array[Vector3], radius: float=.062) -> void:
	for i: int in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		m.tube(a,b,radius,radius,COPPER,8)
		m.pot(b,Vector3.ONE*radius*1.29,BRONZE,6)
		for h: float in [.14,.86]:
			var p := a.lerp(b,h)
			var collar := a.direction_to(b)*.036
			m.tube(p-collar,p+collar,radius*1.12,radius*1.12,GOLD,8)

static func _tank(m: Batch) -> void:
	for i: int in 18:
		var ang := TAU*i/18.
		var v := R.rotated(U,ang)
		m.box(TANK+v*.565+U*.651,Vector3(.083,1.24,.192),PINE.darkened(.17*(i%3)),Vector3(0,ang,0))
	m.tube(TANK+U*.033,TANK+U*.077,.59,.59,INK,18)
	for h: float in [.135,.77,1.222]:
		for i: int in 18:
			var v := R.rotated(U,TAU*i/18.)
			m.tube(TANK+v*.603+U*h,TANK+v.rotated(U,TAU/18.)*.603+U*h,.04,.04,BRONZE,6)
	m.box(TANK+Vector3(0,.678,.618),Vector3(.147,.924,.055),GOLD)
	m.box(TANK+Vector3(0,.678,.65),Vector3(.086,.887,.026),INK)
	for h: float in [.21,.66,1.1]:
		m.box(TANK+Vector3(.125,h,.65),Vector3(.094,.034,.035),CREAM)
	_pipe(m,[Vector3(-5,2.76,-4.38),Vector3(-4,2.76,-4.38),Vector3(-4,2.03,-4.38),Vector3(-4,2.03,-2.),Vector3(-4,1.846,-2.)],.076)
	_pipe(m,[TANK+Vector3(.61,.32,0),Vector3(-3.18,.32,-2),Vector3(-3.18,.32,-4.31),Vector3(-3.18,2.29,-4.31),Vector3(.682,2.29,-4.31),Vector3(.682,2.29,-2.53),Vector3(.682,1.18,-2.53)])
	# Small brass pressure gauge.
	m.tube(Vector3(-3.19,1.412,-4.31),Vector3(-3.19,1.412,-4.122),.236,.236,BRONZE,12)
	m.tube(Vector3(-3.19,1.412,-4.119),Vector3(-3.19,1.412,-4.107),.182,.182,CREAM,12)
	m.box(Vector3(-3.19,1.41,-4.094),Vector3(.038,.26,.012),INK,Vector3(0,0,-.89))

static func _shower(m: Batch) -> void:
	m.box(SPRAY+U*.072,Vector3(1.364,.119,1.344),WALNUT)
	for i: int in 12:
		m.box(SPRAY+R*((i-5.5)*.107)+U*.147,Vector3(.098,.051,1.306),PINE if i%2 else TEAK)
	for edge: int in [-1,1]:
		for sign_z: int in [-1,1]:
			var p := SPRAY+R*(edge*.642)+F*(sign_z*.627)
			m.box(p+U*1.235,Vector3(.104,2.455,.11),TEAK)
			for y: float in [.19,2.21,2.44]:
				m.box(p+U*y,Vector3(.133,.076,.136),BRONZE)
			m.pot(p+U*2.545,Vector3(.073,.094,.073),GOLD,7)
		m.box(SPRAY+R*(edge*.64)+U*2.34,Vector3(.094,.15,1.39),PINE)
		m.box(SPRAY+F*(edge*.64)+U*2.34,Vector3(1.39,.15,.094),PINE)
		for i: int in 9:
			m.box(SPRAY+R*(edge*.63)+F*((i-4)*.133)+U*1.125,Vector3(.062,2.03,.135),PINE.darkened(.114*(i%3)))
	m.box(SPRAY-F*.604+U*1.19,Vector3(1.23,2.21,.059),TEAK)
	_pipe(m,[SPRAY+Vector3(.68,2.29,0),SPRAY+Vector3(.68,2.684,0),SPRAY+U*2.684,SPRAY+U*2.362])
	m.tube(SPRAY+U*2.39,SPRAY+U*2.23,.067,.298,BRONZE,12)
	m.tube(SPRAY+U*2.23,SPRAY+U*2.196,.312,.312,GOLD,12)
	for i: int in 13:
		var x := (i-6)*.089
		var p := SPRAY+R*x+F*(.609+.024*(i%2))
		m.tube(p+U*2.113,p+U*2.29,.018,.018,GOLD,5)
		m.box(p+U*1.195,Vector3(.102,1.92,.06),BLUE.lightened(.068*(i%2)))
		for h: float in [.322,.429,2.027]:
			m.box(p+U*h+F*.034,Vector3(.098,.034,.009),CREAM)
		m.box(p+U*(1.216+absf(x)*.68)+F*.045,Vector3(.097,.097,.012),GOLD,Vector3(0,0,.785))
		m.box(p+U*.226,Vector3(.033,.092,.046),GOLD)
	# Lamps flank the shower.
	for edge: int in [-1,1]:
		var p := Vector3(edge*2.32,1.95,-4.021)
		m.tube(p+U*.11,p+U*.627,.021,.021,WALNUT,5)
		m.glow(p,Vector3(.219,.33,.219),Color("#ffcc75"))
		for h: float in [-.164,.164]:
			m.box(p+U*h,Vector3(.314,.062,.31),BRONZE)
		m.tube(p+U*.19,p+U*.294,.212,.038,BLUE,5)

static func _wardrobe(m: Batch) -> void:
	m.box(CABINET+U*1.14-F*.347,Vector3(1.327,2.28,.067),WALNUT)
	for edge: int in [-1,1]:
		m.box(CABINET+R*(edge*.662)+U*1.137,Vector3(.076,2.23,.78),TEAK)
	for h: float in [.116,.607,1.013,1.485,1.936,2.264]:
		m.box(CABINET+U*h,Vector3(1.406,.08,.816),PINE)
		m.box(CABINET+U*h+F*.414,Vector3(1.366,.041,.021),BRONZE)
	for i: int in 3:
		var p := CABINET+Vector3((i-1)*.407,.361,.048)
		m.box(p,Vector3(.379,.405,.696),TEAK)
		m.box(p+F*.362,Vector3(.342,.358,.029),PINE)
		m.pot(p+F*.396,Vector3(.049,.05,.036),GOLD,6)
	# The drying cord stretches across the plaster wall, above the walkway.
	m.tube(Vector3(-6.1,2.18,-2.93),Vector3(-6.1,2.18,3.604),.024,.024,CREAM,5)
	for z: float in [-2.93,3.604]:
		m.tube(Vector3(-6.35,2.184,z),Vector3(-6.06,2.184,z),.084,.068,TEAK,7)
	for i: int in 5:
		var shade: Color = [BLUE,CREAM,Color("#a45348"),GREEN,PINE][i]
		var p := Vector3(-6.1,2.166,-2.39+i*1.22)
		var h := .81+.17*(i%3)
		m.box(p-U*h*.5,Vector3(.041,h,.865),shade)
		m.box(p+R*.027-U*(h-.095),Vector3(.025,.047,.859),GOLD)
		for k: int in [-1,1]:
			m.box(p+F*(k*.315),Vector3(.057,.171,.078),BRONZE,Vector3(.17*k,0,0))
	# A coiled basket for the herbs stored in the cupboard.
	m.tube(CABINET+Vector3(.298,1.525,0),CABINET+Vector3(.298,1.719,0),.171,.214,BRONZE,10)
	for i: int in 3:
		var p := CABINET+Vector3(.298,1.55+.071*i,0)
		m.tube(p,p+U*.022,.193+i*.015,.193+i*.015,TEAK,10)

static func _linen(style: int, herbs: int) -> Mesh:
	var key := style*10+herbs
	if _library.has(key): return _library[key]
	var m := Batch.new()
	var fabric: Color = TOWELS[style]
	for i: int in 2:
		for j: int in 3:
			for k: int in 2:
				var p := CABINET+Vector3((j-1)*.395,.716+.102*i+.414*k,.024)
				m.box(p,Vector3(.361,.096,.621),fabric.lightened(.097*j) if (j+i+k)%2 else CREAM)
				m.box(p+Vector3(-.094,0,.316),Vector3(.032,.087,.018),BRONZE)
	for i: int in herbs:
		var p := CABINET+Vector3(.216+(i%3)*.077,1.681,(i/3-.5)*.11)
		m.pot(p+U*.085,Vector3(.045,.117,.05),Color("#9bb561") if i%2 else GREEN,6)
	m.box(CABINET+Vector3(-.283,1.695,.177),Vector3(.403,.283,.356),fabric)
	m.box(CABINET+Vector3(-.283,1.556,.375),Vector3(.403,.22,.036),fabric)
	m.box(CABINET+Vector3(-.283,1.48,.405),Vector3(.405,.031,.018),GOLD)
	m.box(SPRAY+Vector3(1.90,.012,1.58),Vector3(1.84,.036,1.019),fabric)
	for i: int in [-1,1]:
		m.box(SPRAY+Vector3(1.9+i*.752,.035,1.58),Vector3(.045,.02,.981),CREAM)
	_library[key]=m.bake(true)[0]
	return _library[key]

func sync(s: State,reduced: bool) -> void:
	visible = s!=null and s.mode=="room" and s.place=="bathhouse"
	if not visible: return
	if not _floor: _build()
	var d := Bath.read(s)
	var hue: int = d.linen*10+d.herbs
	if hue!=_style:
		_cloth.mesh = _linen(d.linen,d.herbs)
		_style=hue
	var event := Bath.effect(s)
	var kind: String = event.get("name","")
	var t: float = event.get("phase",1.0)
	var tank:=float(Bath.volume(d))/Bath.Water.CAPACITY
	var delta:=float(event.get("transfer",0))/Bath.Water.CAPACITY
	if not reduced:
		if kind in ["rain","bucket"]: tank -= delta*(1.0-smoothstep(0.01,.52,t))
		if kind=="shower": tank += delta*(1.0-smoothstep(.04,.86,t))
	_float.visible=tank>.001
	_float.position.y=.085+.52*tank
	_column.visible = _float.visible
	_column.scale.y = maxf(.001,tank*.428)
	_pail.visible = not reduced and kind=="bucket" and t<.78
	if _pail.visible:
		var angle := smoothstep(.0,.204,t)*(1.-smoothstep(.48,.773,t))
		_pail.position = TANK+Vector3(.22,1.363+.46*angle,.986-.284*angle)
		_pail.rotation.x = -1.587*angle
	_valve.rotation.z=0.0 if reduced or kind!="shower" else TAU*smoothstep(.0,.18,t)
	if kind not in ["shower","bucket","rain"] or reduced:
		if _spray.get_surface_count()>0: _spray.clear_surfaces()
		_last=-1
		return
	var frame := hash([kind,floori(t*72.0)])
	if _last==frame and _session==s.get_instance_id(): return
	_session=s.get_instance_id()
	_last=frame
	_spray.clear_surfaces()
	_spray.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_water)
	if kind=="shower":
		_shower_flow(t)
	else:
		_fill(t,kind=="bucket")
	_spray.surface_end()

const ACROSS := Vector3(.7071,0,-.7071)
const HIGH := Vector3(-.439,.784,-.439)

func _jet(a: Vector3,b: Vector3,r: float,col: Color) -> void:
	_spray.surface_set_color(col)
	for p: Vector3 in [a-ACROSS*r,a+ACROSS*r,b+ACROSS*r,b+ACROSS*r,b-ACROSS*r,a-ACROSS*r]:
		_spray.surface_add_vertex(p)

func _fill(t: float,by_hand: bool) -> void:
	var height := _float.position.y
	var start := _pail.transform*Vector3(0,.231,-.138) if by_hand else TANK+U*1.83
	var opacity := 1.-smoothstep(.48,.595,t)
	if by_hand: opacity *= smoothstep(.12,.178,t)
	var end := TANK+U*(height+.02)
	var previous := start
	for i: int in range(1,10):
		var f := i*.1111111
		var p := start.lerp(end,f)
		p.y += f*(1.-f)*(start.y-end.y)
		_jet(previous,p,.044*(1.0-f*.36),Color(CYAN,.886*opacity))
		_jet(previous+ACROSS*.013,p+ACROSS*.013,.013,Color(Color.WHITE,opacity))
		previous = p
	for i: int in 18:
		var f := fposmod(.173*i+t*6.8,1.)
		var p := end+R.rotated(U,i*2.38)*(.07+.32*f)+U*.65*f*(1.-f)
		_jet(p,p+U*.046,.012,Color(Color.WHITE,opacity))
	# Water froths briefly as the level stabilizes.
	for j: int in 2:
		var radius := .15+.215*fposmod(t*3.68+j*.5,1.)
		for i: int in 16:
			var p := R.rotated(U,TAU*i/16.)
			var q := p.rotated(U,TAU/16.)
			_jet(end+p*radius,end+q*radius,.016,Color(CYAN,.6*(1.-t)))

func _shower_flow(t: float) -> void:
	var opacity := 1.-smoothstep(.77,.95,t)
	for i: int in 26:
		var f := fposmod(.1247*i+t*4.6,1.)
		var p := SPRAY+R.rotated(U,i*2.38)*(.121+.19*f)+U*(2.26-2.213*f*f)
		_jet(p,p+U*.123,.009,Color(CYAN,opacity))
		# Visible water spills into the channel below the closed curtain.
		var q := SPRAY+F*(.673+.18*f)+R*(.55*sin(i*3.18))+U*(.032+f*(1.-f)*.512)
		_jet(q,q+U*.038,.012,Color(Color.WHITE,opacity*.95))
	# Soft translucent plumes peel apart and disperse above the curtain.
	for i: int in 14:
		var f := fposmod(.683*i+t*1.505,1.)
		var phase := float(i)*1.93+f*3.3
		var at := SPRAY+U*(2.26+1.31*f)+ACROSS*(.44*cos(phase)+.32*f)+F*.292
		var radius := .146+f*.29
		var alpha := .34*sin(PI*f)*(1.-smoothstep(.76,1.,t))
		for j: int in 8:
			_spray.surface_set_color(Color("#ffeed8",alpha))
			_spray.surface_add_vertex(at)
			for k: int in [j,j+1]:
				var angle := TAU*k/8.
				_spray.surface_set_color(Color("#c5fcf4",0.0))
				_spray.surface_add_vertex(at+radius*(ACROSS*cos(angle)+HIGH*sin(angle)*.93))
