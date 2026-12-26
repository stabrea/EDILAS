extends RefCounted
## A cell remains a stack of separate visible layers. Mesh caches contain only
## placement-independent geometry, never the player's mutable station data.
const State = preload("res://core/state.gd")
const Build = preload("res://craft/building.gd")
const Hen = preload("res://pilgrimage3d/coop_hen.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const Props = preload("res://pilgrimage3d/props.gd")
const STATIONS := ["bed","stove","workbench","chest","table","furnace","lantern","brew","anvil","loom","arcane","campfire"]
const OAK := Color("784333")
const THATCH := Color("e7ba6b")
const BRONZE := Color("e3a74f")
const LIGHT := Color("b36c42")
const DARK := Color("492d2a")
const IRON := Color("484b56")
const RIM := Color("8f9094")
const PLASTER := Color("dbaf7e")
const BOARD := [Color("a96742"),Color("995936"),Color("ac7348"),Color("bc7d51")]
const BRICK := [Color("7c7575"),Color("92867f"),Color("88797a"),Color("9d8879")]
const SLATE := [Color("b24f36"),Color("a74834"),Color("994536"),Color("c95c36")]
const CLAY := [Color("b9573a"), Color("a64a31"), Color("cc714c"), Color("b36042"), Color("9e4533")]
static var _cache: Dictionary = {}

static func signature(s: State, cell: Vector2i) -> int:
	var stack: Array = s.blocks.get(cell,[])
	var finish := [Build.brick_count(s,cell),Build.wash(s,cell)] if "wall" in stack else []
	return hash([stack,finish,s.craft.get("rot",{}).get(cell,0),s.craft.get("plots",{}).get(cell,{}),
		s.craft.get("hens",{}).get(cell,{}),s.craft.get("jobs",{}).has(cell),s.flags.get("reduced",false)])

static func make(s: State, cell: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.name = "Block"
	var column: Array = s.blocks.get(cell,[])
	var turn := int(s.craft.get("rot",{}).get(cell,0))
	var raised := "floor" in column
	for id: String in column:
		var part := Node3D.new()
		var angle := -turn*PI*0.5
		var lift := 0.07 if raised else 0.0
		if id in STATIONS:
			var data := {"art":id,"id":id,"p":cell,"kind":id,"reduced":s.flags.get("reduced",false)}
			var prop: Node3D = Props.make(data,"")
			part.add_child(prop)
			if id in ["bed","table","workbench"]:
				prop.scale = Vector3(0.76,0.87,0.76)
		else:
			var variant := posmod(cell.x*3+cell.y*7,4)
			var plot: Dictionary = s.craft.get("plots",{}).get(cell,{})
			var eggs := mini(10,int(s.craft.get("hens",{}).get(cell,{}).get("eggs",0)))
			var fed:bool = s.craft.get("hens",{}).get(cell,{}).get("fed",false)
			var key := id
			var bricks := -1
			var wash := ""
			match id:
				"wall":
					bricks = Build.brick_count(s,cell)
					wash = Build.wash(s,cell) if bricks == Build.BRICKS else ""
					key += str(bricks) + wash
				"garden":
					angle = 0.0
					key += str([plot.get("stage",0),plot.get("wet",false),plot.get("growth",0),plot.get("crop","")])
				"coop": key += str([eggs,fed])
				"floor","bridge","roof":
					lift = 0.0
					angle = 0.0
					key += str(variant)
				"flag": key += str(variant)
			if not _cache.has(key):
				var mesh := Batch.new()
				match id:
					"wall","door": _wall(mesh,id=="door",bricks,wash)
					"floor","bridge": _floor(mesh,id=="bridge",variant)
					"roof": _roof(mesh,variant)
					"iron_beam": _beam(mesh)
					"flag": _flag(mesh,variant)
					"garden": _garden(mesh,plot)
					"hopper": _hopper(mesh)
					"coop": _coop(mesh,eggs,fed)
				_cache[key] = mesh.timber.finish()
			var surface := MeshInstance3D.new()
			surface.mesh = _cache[key]
			part.add_child(surface)
			if id == "coop":
				var hen := Hen.new()
				hen.configure(s,cell,fed)
				part.add_child(hen)
		part.name = id.capitalize().replace(" ","")
		part.position.y = lift
		part.rotation.y = angle
		root.add_child(part)
	return root

static func _floor(m: Batch, bridge: bool, variant: int) -> void:
	for i in 5:
		var z := (i-2)*0.2
		m.box(Vector3(0,0.042,z),Vector3(0.993,0.06,0.193),BOARD[(i+variant)%4])
		if i%2 == 0:
			for x: float in [-0.401,0.401]:
				m.box(Vector3(x,0.074,z),Vector3(0.028,0.009,0.028),IRON)
		if i in [1,3]:
			m.box(Vector3(0.12*i-0.23,0.074,z+0.048),Vector3(0.27,0.004,0.009),OAK)
	if bridge:
		for x: float in [-0.41,0.41]:
			m.box(Vector3(x,-0.06,0),Vector3(0.128,0.16,1),DARK)
			m.tube(Vector3(x,-0.36,-0.33),Vector3(x,0.146,-0.33),0.074,0.067,OAK,7)
			m.tube(Vector3(x,0.098,-0.33),Vector3(x,0.124,-0.33),0.078,0.078,IRON,7)

static func _wall(m: Batch, doorway: bool, bricks: int, wash: String) -> void:
	for side: float in [-1.0,1.0]:
		var x := side*0.447
		m.box(Vector3(x,1.16,0),Vector3(0.106,2.32,0.205),OAK)
		m.box(Vector3(x,0.16,0),Vector3(0.155,0.32,0.25),BRICK[0])
		m.box(Vector3(x,2.1,0),Vector3(0.135,0.21,0.23),LIGHT)
		m.box(Vector3(x,2.02,0),Vector3(0.155,0.055,0.254),BRONZE)
	m.box(Vector3(0,2.29,0),Vector3(1,0.16,0.245),DARK)
	m.box(Vector3(0,2.225,0),Vector3(1,0.028,0.255),LIGHT)
	if doorway:
		m.box(Vector3(0,0.034,0),Vector3(0.77,0.065,0.34),BRICK[1])
		for side: float in [-1.0,1.0]:
			m.box(Vector3(0.31*side,2.087,0),Vector3(0.112,0.36,0.18),OAK,Vector3(0,0,-0.69*side))
			m.box(Vector3(0,2.255,side*0.139),Vector3(0.118,0.118,0.043),BRONZE,Vector3(0,0,PI*0.25))
		return
	for row in 2:
		for i in 3:
			m.box(Vector3((i-1)*0.26,0.075+0.15*row,0),Vector3(0.253,0.144,0.18),BRICK[(row*3+i)%4])
	if bricks >= 0:
		_brickwork(m,bricks,wash)
		return
	m.box(Vector3(0,1.235,0),Vector3(0.791,2.012,0.116),PLASTER)
	for y: float in [0.37,1.31]:
		m.box(Vector3(0,y,0),Vector3(0.81,0.108,0.181),OAK)
	m.box(Vector3(0,0.83,0),Vector3(0.094,1.162,0.165),OAK,Vector3(0,0,0.71))
	for side: float in [-1.0,1.0]:
		m.box(Vector3(0.185*side,1.76,0),Vector3(0.086,0.916,0.15),OAK,Vector3(0,0,0.436*side))

static func _brickwork(m: Batch, count: int, wash: String) -> void:
	# A recessed bed shows through the joints on both sides. Each second
	# course begins and ends with a header, staggering the vertical seams.
	var pigment: Color = Build.WASHES[wash][2] if wash != "" else Color.WHITE
	var grout := Color("bca991") if wash == "" else pigment.darkened(0.26)
	m.box(Vector3(0,1.255,0),Vector3(0.791,1.914,0.125),grout)
	m.box(Vector3(0,0.33,0),Vector3(0.811,0.064,0.213),BRICK[1])
	var n := 0
	for row in 12:
		var across := Build.course_size(n)
		var x := -0.39
		for column in across:
			if n >= count:
				return
			var header := across == 4 and column in [0,3]
			var width := 0.13 if header else 0.26
			var index := (row*3+column*2+row*row)%CLAY.size()
			var tint: Color = CLAY[index]
			if wash != "":
				tint = tint.lerp(pigment,0.87).darkened(0.018*index)
			var center := Vector3(x+width*0.5,0.362+(float(row)+0.5)*0.154,0)
			var depth := 0.164 + 0.004*index
			m.box(center,Vector3(width-0.012,0.141,depth),tint)
			m.box(center+Vector3.UP*0.071,Vector3(width-0.019,0.006,depth-0.007),tint.lightened(0.14))
			x += width
			n += 1

static func _beam(m: Batch) -> void:
	m.box(Vector3(0,2.38,0),Vector3(1,0.245,0.142),IRON)
	for y: float in [2.27,2.495]:
		m.box(Vector3(0,y,0),Vector3(1,0.044,0.291),RIM)
	for x: float in [-0.4,0.4]:
		m.box(Vector3(x,2.39,0),Vector3(0.117,0.198,0.21),Color("645458"))
		m.box(Vector3(x,2.39,0),Vector3(0.058,0.067,0.231),BRONZE)

static func _roof(m: Batch, variant: int) -> void:
	m.box(Vector3(0,2.57,0),Vector3(0.995,0.107,0.997),DARK)
	for side: float in [-1.0,1.0]:
		m.box(Vector3(side*0.428,2.513,0),Vector3(0.085,0.154,1),OAK)
		m.box(Vector3(0,2.571,side*0.485),Vector3(1,0.094,0.03),LIGHT)
	for row in 4:
		for i in 4:
			var pos := Vector3((i-1.5)*0.25,2.64,(row-1.5)*0.25)
			m.box(pos,Vector3(0.246,0.043,0.254),SLATE[(row*2+i+variant)%4],Vector3(0.102,0,0))
			m.box(pos+Vector3(0.111,0.023,0),Vector3(0.027,0.034,0.254),SLATE[(row*2+i+variant)%4].lightened(0.08),Vector3(0.102,0,0))

static func _garden(m: Batch, plot: Dictionary) -> void:
	var wet: bool = plot.get("wet",false)
	var soil := Color("50312d") if wet else Color("8e573b")
	var stage := int(plot.get("stage",0))
	var crop := str(plot.get("crop","carrot"))
	var sprout := 0.13 + 0.12*clampi(int(plot.get("growth",0)),0,1)
	m.box(Vector3(0,0.058,0),Vector3(0.93,0.102,0.93),soil.darkened(0.2))
	for edge: float in [-0.47,0.47]:
		m.box(Vector3(edge,0.075,0),Vector3(0.055,0.15,0.99),OAK)
		m.box(Vector3(0,0.075,edge),Vector3(0.88,0.15,0.055),LIGHT)
	for i in 3:
		var x := (i-1)*0.29
		m.box(Vector3(x,0.125,0),Vector3(0.243,0.068,0.87),soil.lightened(0.035*i))
		for j in 3:
			var p := Vector3(x,0.158,(j-1)*0.282)
			if wet:
				m.box(p+Vector3(-0.125,-0.034,0.02),Vector3(0.04,0.005,0.195),Color("637f84"))
			if stage == 0:
				m.pot(p+Vector3(0.044,0.0,0.0),Vector3(0.047,0.023,0.052),soil.lightened(0.08),5)
				continue
			var mature := stage>=2
			var h: float = (0.39 if crop=="berry" else 0.29) if mature else sprout
			var stem := p+Vector3(0,h*0.32,0)
			m.tube(p,p+Vector3.UP*h,0.012,0.009,Color("547633"),4)
			for k in 4:
				var a := 1.57*k+i*0.52+j*0.47
				var d := Vector3(sin(a),0,cos(a))
				var o := Vector3(d.z,0,-d.x)*h*0.125
				var mid := stem+d*h*0.242+Vector3.UP*h*0.25
				var tip := stem+d*h*0.42+Vector3.UP*h*(0.26+0.08*k)
				var leaf := Color("a2bc48") if k%2==0 else Color("5d923d")
				if crop == "herb": leaf = Color("549979").lightened(0.06*k)
				m.timber.quad(stem,mid+o,tip,mid-o,leaf)
			if not mature: continue
			match crop:
				"carrot":
					m.pot(p+Vector3.UP*0.015,Vector3(0.072,0.075,0.073),Color("f57c29"),7)
				"berry":
					for delta: float in [-0.062,0.062]:
						m.pot(p+Vector3(delta,0.223+delta,0.074),Vector3.ONE*0.044,Color("d53440"),6)
				"herb":
					m.pot(p+Vector3.UP*h,Vector3(0.035,0.073,0.035),Color("d399db"),6)

static func _hopper(m: Batch) -> void:
	m.box(Vector3(0,0.16,0),Vector3(0.38,0.32,0.38),IRON)
	m.box(Vector3(0.27,0.235,0),Vector3(0.50,0.17,0.215),RIM)
	m.box(Vector3(0,0.515,0),Vector3(0.57,0.46,0.57),DARK)
	for i in 4:
		var a := PI*0.5*i
		var d := Vector3(sin(a),0,cos(a))
		m.box(d*0.317+Vector3.UP*0.565,Vector3(0.69,0.62,0.074),IRON,Vector3(0.42,a,0))
		m.box(d*0.435+Vector3.UP*0.862,Vector3(0.87,0.072,0.07),RIM,Vector3(0,a,0))
		m.box(d*0.317+Vector3.UP*0.862,Vector3(0.13,0.044,0.15),BRONZE,Vector3(0,a,0))
	m.timber.tri(Vector3(0.33,0.768,0),Vector3(-0.135,0.768,-0.23),Vector3(-0.135,0.768,0.23),BRONZE)

static func _coop(m: Batch, eggs: int, fed: bool) -> void:
	for x: float in [-0.38,0.38]:
		m.box(Vector3(x,0.382,0),Vector3(0.094,0.763,0.68),OAK)
		m.box(Vector3(0.235*x/0.38,0.81,0),Vector3(0.579,0.064,0.86),SLATE[0],Vector3(0,0,-x*1.36))
	m.box(Vector3(0,0.265,0),Vector3(0.862,0.083,0.697),LIGHT)
	m.box(Vector3(0,0.52,-0.30),Vector3(0.68,0.542,0.063),DARK)
	m.box(Vector3(0,0.363,0.01),Vector3(0.67,0.115,0.60),THATCH)
	var cream := Color("fff5c9")
	Hen.nest(m,fed)
	for j in mini(eggs,3):
		m.pot(Vector3(0.06+j*0.113,0.46,0.223),Vector3(0.05,0.076,0.05),cream,7)
	if eggs<=3:return
	# A two-row collection tray slides under the straw once the nest
	# is full. At ten and above a tied cloth signals additional stock.
	m.box(Vector3(.113,.025,.215),Vector3(.408,.04,.289),OAK)
	for side:float in [-1.,1.]:
		m.box(Vector3(.113+side*.192,.081,.215),Vector3(.018,.104,.284),BRONZE)
		m.box(Vector3(.113,.071,.215+side*.137),Vector3(.39,.080,.014),BOARD[2])
	m.box(Vector3(.113,.084,.365),Vector3(.098,.024,.018),DARK)
	for i:int in mini(eggs-3,6):
		var at:=Vector3(.113+(i%3-1)*.112,.105,.278-.126*floori(i/3.))
		m.pot(at,Vector3(.048,.064,.048),cream.darkened(.04*(i%3)),6)
	if eggs>=10:
		m.box(Vector3(.113,.188,.215),Vector3(.414,.032,.294),Color("558a86"))
		m.box(Vector3(.113,.192,.215),Vector3(.033,.044,.304),THATCH)
		m.box(Vector3(.113,.192,.215),Vector3(.422,.044,.024),THATCH)
		m.pot(Vector3(.113,.218,.215),Vector3(.038,.019,.029),THATCH,6)

static func _flag(m: Batch, variant: int) -> void:
	m.tube(Vector3.ZERO,Vector3.UP*0.285,0.30,0.211,BRICK[variant],8)
	m.tube(Vector3.UP*0.24,Vector3.UP*2.65,0.063,0.038,OAK,8)
	for y: float in [0.31,1.58,2.48]:
		m.tube(Vector3.UP*y,Vector3.UP*(y+0.072),0.079,0.079,BRONZE,8)
	m.pot(Vector3.UP*2.69,Vector3(0.095,0.178,0.095),BRONZE,6)
	m.tube(Vector3(-0.19,2.456,0),Vector3(0.82,2.456,0),0.036,0.031,LIGHT,7)
	for j in 6:
		var x := j*0.111+0.083
		var drop := 0.85+0.042*minf(j,5-j)
		m.box(Vector3(x,2.43-drop*0.5,0),Vector3(0.114,drop,0.036),Color("a5203a").lightened(0.031*(j%2)))
		m.box(Vector3(x,2.452-drop,0),Vector3(0.114,0.056,0.04),BRONZE)
	for size: float in [0.294,0.15]:
		m.box(Vector3(0.358,2.04,0),Vector3(size,size,0.071-size*0.081),THATCH if size>0.2 else Color("2b746f"),Vector3(0,0,PI*0.25))
