extends RefCounted
## Haven's carved oak, clinker brick and hammered bronze. Placement is owned
## by the world. This library has no influence on collisions or resource state.
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const Interior = preload("res://pilgrimage3d/prop_interiors.gd")
const Dressing = preload("res://pilgrimage3d/prop_dressing.gd")
const Homelife = preload("res://journey/homelife.gd")
const BRASS := Color("#e4ab5b")
const GOLD := Color("#ffdc85")
const WARM := Color("#ffb350")
const IVORY := Color("#fff0ae")
const IRON := Color("#392d36")
const RIM := Color("#695658")
const TIMBER := Color("#713c27")
const PLANK := Color("#a15f36")
const GRAIN := Color("#cc8750")
const COPPER := Color("#bb5d30")
const STONE := Color("#91807a")
const MORTAR := Color("#5c5053")
const EMBERS := Color("#f95117")
const GLASS := Color("#4ae7c3")
const NIGHT := Color("#1d3037")
const ROOF := [Color("#a03c2e"),Color("#cf552c"),Color("#bd4028"),Color("#de7041")]
static var _cache := {}

static func dressing(place: String) -> Node3D:
	var key := "room/"+place
	if not _cache.has(key):
		var m := Batch.new()
		Dressing.room(m,place)
		_cache[key] = m.bake(true)
	var wall := MeshInstance3D.new()
	wall.name = "RoomDetails"
	wall.mesh = _cache[key][0]
	return wall

static func make(anchor: Dictionary, place: String, s: Homelife.State = null) -> Node3D:
	var kind := str(anchor.get("art",anchor.get("kind",anchor.get("id",""))))
	var grid := Vector2i(anchor.get("p",Vector2i.ZERO))
	var reduced: bool = anchor.get("reduced",false)
	var variant := int(posmod(grid.x*7+grid.y*13,4))
	var key := kind
	var quilt := Homelife.quilt(s) if kind=="bed" and place=="home" else 0
	var dark := kind=="lamp" and place=="home" and not Homelife.lit(s)
	if quilt!=0:
		key += "/quilt%d"%quilt
	if dark:
		key += "/unlit"
	if kind in ["lamp","workbench","stove"]:
		key += "/"+place
	if kind == "table":
		key += "/%s/%d/%d" % [place,grid.y if place=="tavern" else 0,grid.x if place=="tavern" else variant]
	if kind == "crate":
		key += "/%d" % posmod(grid.x+grid.y,4)
	if reduced and kind in ["hearth","campfire","furnace","stove","altar","arcane"]:
		key += "/still"
	if not _cache.has(key):
		var m := Batch.new()
		match kind:
			"well": _well(m)
			"lamp","lantern": _lamp(m,kind=="lantern" or place in ["home","tavern","shop"],dark)
			"campfire": _camp(m)
			"hearth": _hearth(m)
			"furnace": _forge(m)
			"stove": _stove(m)
			"altar","arcane": _altar(m)
			"exit": _exit(m)
			"washdoor":
				m.box(Vector3(-0.41,0.89,0),Vector3(0.1,1.78,1.06),PLANK)
				for side: float in [-1.0,1.0]:
					m.box(Vector3(-0.34,0.92,side*0.52),Vector3(0.11,1.84,0.097),TIMBER)
					m.box(Vector3(-0.33,1.39,side*0.154),Vector3(0.086,0.36,0.27),Color("#78babe"))
				m.box(Vector3(-0.32,1.86,0),Vector3(0.15,0.14,1.28),TIMBER)
				m.box(Vector3(-0.29,0.79,0.31),Vector3(0.13,0.11,0.08),BRASS)
				m.box(Vector3(0,0.024,0),Vector3(0.72,0.048,0.99),Color("#217072"))
			"fish": _fish(m)
			"flowers","garden": _garden(m)
			"loom": _loom(m)
			"anvil": _anvil(m)
			"bed","market","chest","workbench","table","bar","brew","crate":
				Interior.furnish(m,kind,place,grid,quilt)
			_: return Node3D.new()
		_cache[key] = m.bake(reduced)
	var meshes: Array[ArrayMesh] = _cache[key]
	var root := MeshInstance3D.new()
	root.name = "Haven_"+kind
	root.mesh = meshes[0]
	for idx: int in [1,2]:
		if meshes[idx].get_surface_count() == 0: continue
		var detail := MeshInstance3D.new()
		detail.name = "Glow" if idx==1 else "Flame"
		detail.mesh = meshes[idx]
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(detail)
	if kind == "hearth":
		var light := OmniLight3D.new()
		light.name = "Hearthlight"
		light.position = Vector3(0,0.92,0.85)
		light.omni_range = 5.25
		light.light_color = Color("#ff9a49")
		light.light_energy = 2.48
		light.shadow_enabled = false
		root.add_child(light)
	return root

static func _ring(m: Batch, y: float, radius: float, height: float, depth: float, n: int, angle: float = 0.0) -> void:
	# Offset joints on successive masonry courses.
	var span := 2*radius*tan(PI/n)
	for i: int in n:
		var a := angle+TAU*float(i)/n
		var pos := Vector3(sin(a)*radius,y,cos(a)*radius)
		var shade := STONE.lightened(0.09*sin(float(i)*3.6+y*31.0)+0.04)
		m.box(pos,Vector3(span*0.975,height,depth),shade,Vector3(0,a,0))

static func _well(m: Batch) -> void:
	# Match the operating shaft's waterline. Keep the lip below the .49 m
	# camera cutaway so nearby players see the inner stonework instead of
	# a flat disc with missing coping stones.
	m.tube(Vector3.ZERO,Vector3.UP*.207,.57,.48,MORTAR,12)
	_ring(m,.09,.51,.18,.19,12)
	_ring(m,.259,.51,.158,.19,12,PI/12)
	_ring(m,.413,.51,.148,.213,12)
	m.tube(Vector3.UP*.21,Vector3.UP*.213,.434,.434,Color("#164453"),24)
	# Two small reflected highlights sit just inside the shadow of the wall.
	for i in 6:
		var a:=i*.19
		var p:=Vector3(.29*sin(a),.215,.29*cos(a))
		var q:=Vector3(.29*sin(a+.19),.215,.29*cos(a+.19))
		m.tube(p,q,.005,.005,Color("#4f8a93"),4)
	for edge: float in [-1.0,1.0]:
		var x := edge*0.494
		m.box(Vector3(x,1.08,0),Vector3(0.119,1.36,0.135),PLANK)
		m.box(Vector3(x-0.015,1.09,0.068),Vector3(0.017,0.97,0.002),GRAIN)
		for height: float in [0.61,1.18,1.47]:
			m.box(Vector3(x,height,0),Vector3(0.135,0.055,0.147),IRON)
			m.pot(Vector3(x,height,0.076),Vector3.ONE*0.016,BRASS,5)
		m.box(Vector3(x,1.51,0),Vector3(0.147,0.105,1.05),TIMBER)
		for face: float in [-1.0,1.0]:
			m.tube(Vector3(x,1.22,0),Vector3(x,1.48,0.36*face),0.043,0.05,PLANK,6)
	# The axle and the brass-bound water bucket.
	m.tube(Vector3(-0.61,1.19,0),Vector3(0.70,1.19,0),0.052,0.052,TIMBER)
	for i: int in 6:
		var x := i*0.03-0.13
		m.tube(Vector3(x,1.19,0),Vector3(x+0.027,1.19,0),0.084,0.084,Color("#d6a165"))
	m.tube(Vector3(0.68,1.19,0),Vector3(0.68,0.99,0.06),0.025,0.024,RIM)
	m.tube(Vector3(0.64,0.99,0.06),Vector3(0.81,0.99,0.06),0.034,0.034,GRAIN)
	m.tube(Vector3(-0.01,1.19,0.072),Vector3(-0.01,0.80,0.072),0.019,0.019,BRASS)
	m.tube(Vector3(-0.01,0.61,0.072),Vector3(-0.01,0.82,0.072),0.112,0.145,PLANK,8)
	m.tube(Vector3(-0.01,0.78,0.072),Vector3(-0.01,0.83,0.072),0.144,0.146,BRASS,8)
	m.tube(Vector3(-0.01,0.83,0.072),Vector3(-0.01,0.841,0.072),0.124,0.124,NIGHT,8)
	m.box(Vector3(0,1.49,0),Vector3(1.43,0.085,1.18),TIMBER)
	for edge: float in [-1.0,1.0]:
		for row: int in 4:
			for col: int in 8:
				var center := Vector3((col-3.5)*0.193,1.929-row*0.124,edge*(0.085+row*0.165))
				var tile: Color = ROOF[posmod(col*7+row*13+row*col,ROOF.size())]
				m.box(center,Vector3(0.19,0.066,0.232),tile,Vector3(edge*0.55,0,0))
	m.tube(Vector3(-0.82,1.97,0),Vector3(0.82,1.97,0),0.061,0.061,GRAIN,8)
	for edge: float in [-1.0,1.0]:
		m.pot(Vector3(edge*0.80,1.97,0),Vector3(0.05,0.105,0.05),BRASS,6)
		for face: float in [-1.0,1.0]:
			m.tube(Vector3(edge*0.766,1.95,0),Vector3(edge*0.766,1.465,face*0.64),0.045,0.045,BRASS,5)

static func _lamp(m: Batch, indoor: bool, dark: bool) -> void:
	var h := 1.02 if indoor else 1.96
	m.tube(Vector3.ZERO,Vector3.UP*0.19,0.23,0.176,MORTAR,8)
	m.tube(Vector3.UP*0.19,Vector3.UP*0.26,0.18,0.164,STONE,8)
	m.tube(Vector3.UP*0.26,Vector3.UP*h,0.082,0.052,TIMBER,8)
	for y: float in [0.31,h-0.1,h]:
		m.tube(Vector3.UP*(y-0.03),Vector3.UP*(y+0.03),0.094,0.094,BRASS,8)
	var at := Vector3(0,h+0.21,0)
	if not indoor:
		m.box(Vector3(0.155,h+0.06,0),Vector3(0.62,0.085,0.085),PLANK)
		m.tube(Vector3(-0.02,h-0.24,0),Vector3(0.23,h+0.05,0),0.034,0.038,TIMBER,6)
		m.tube(Vector3(0.34,h+0.06,0),Vector3(0.34,h-0.13,0),0.019,0.019,BRASS,6)
		m.tube(Vector3.UP*h,Vector3.UP*(h+0.255),0.095,0.003,BRASS,6)
		at = Vector3(0.34,h-0.325,0)
	if dark:
		m.box(at,Vector3(0.18,0.24,0.18),Color("#385161"))
		m.box(at,Vector3(0.186,0.04,0.186),Color("#64808a"))
	else:
		m.glow(at,Vector3(0.181,0.243,0.181),WARM)
		m.glow(at,Vector3(0.187,0.145,0.187),IVORY)
	for x: float in [-0.10,0.10]:
		for z: float in [-0.10,0.10]:
			m.box(at+Vector3(x,0,z),Vector3(0.025,0.28,0.025),IRON)
	for y: float in [-0.145,0.145]:
		m.box(at+Vector3.UP*y,Vector3(0.28,0.048,0.28),RIM)
		m.box(at+Vector3.UP*(y+0.02),Vector3(0.29,0.014,0.29),BRASS)
	m.tube(at+Vector3.UP*0.169,at+Vector3.UP*0.29,0.215,0.044,Color("#246162"),4)

static func _burn(m: Batch, center: Vector3, size: float) -> void:
	for i: int in 8:
		var a := TAU*float(i)/8
		var start := center+Vector3(0.19*cos(a),-0.02,0.16*sin(a))*size
		var end := center+Vector3(0.08*cos(a+0.55),0.24+sin(i*2.34)*0.10,0.05*sin(a+0.55))*size
		m.fire.tube([start,start.lerp(end,0.35),end],[0.026*size,0.082*size,0.002],EMBERS if i%2 else WARM,6)
	m.fire.tube([center,center+Vector3.UP*0.20*size,center+Vector3(0.062,0.45,0.022)*size],[size*0.123,size*0.081,0.003],IVORY,7)
	for i: int in 6:
		m.fire.ell(center+Vector3(sin(i*4.73)*0.16,0.33+i*0.042,cos(i*3.64)*0.10)*size,Vector3(0.012,0.024,0.012)*size,Color(WARM,0.1+i*0.144),Vector3.ZERO,4)

static func _camp(m: Batch) -> void:
	m.tube(Vector3.ZERO,Vector3.UP*0.066,0.51,0.42,IRON)
	for i: int in 11:
		var a := TAU*float(i)/11
		m.pot(Vector3(cos(a)*0.42,0.083,sin(a)*0.42),Vector3(0.143,0.102+0.02*cos(i),0.137),STONE.darkened(0.29+0.14*sin(i*1.92)),7)
	for i: int in 6:
		var a := TAU*float(i)/6
		var at := Vector3(cos(a)*0.29,0.12,sin(a)*0.29)
		m.tube(at,Vector3.UP*0.31,0.062,0.05,TIMBER,7)
		m.pot(at,Vector3.ONE*0.06,GRAIN,6)
	_burn(m,Vector3.UP*0.20,1.34)

static func _hearth(m: Batch) -> void:
	m.box(Vector3(0,0.104,0.025),Vector3(1.55,0.20,1.0),MORTAR)
	m.box(Vector3(0,0.68,-0.29),Vector3(1.22,1.32,0.42),IRON)
	for y: int in 4:
		for side: float in [-1.0,1.0]:
			m.box(Vector3(side*0.56,0.31+y*0.215,-0.015),Vector3(0.29+0.025*y,0.208,0.85),STONE.darkened(0.08*y))
	for i: int in 7:
		var angle := (i-3)*0.364
		m.box(Vector3(sin(angle)*0.54,0.745+cos(angle)*0.45,0.22),Vector3(0.17,0.276,0.43),STONE if i!=3 else BRASS,Vector3(0,0,-angle))
	for i: int in 5:
		m.box(Vector3((i-2)*0.305,0.131,0.501),Vector3(0.298,0.17,0.145),STONE)
	m.box(Vector3(0,1.365,-0.018),Vector3(1.63,0.133,1.075),TIMBER)
	m.box(Vector3(0,1.438,-0.018),Vector3(1.68,0.045,1.09),GRAIN)
	# Quoined fireplace, with a family miniature and candles on the ledge.
	for y: int in 4:
		for x: int in 3:
			m.box(Vector3((x-1)*0.30,1.555+y*0.21,-0.275),Vector3(0.293,0.202,0.533),Color("#9e5945").darkened(0.11*((x+y)%3)))
	m.box(Vector3(0,2.35,-0.275),Vector3(1.02,0.13,0.60),MORTAR)
	m.box(Vector3(-0.025,1.71,0.058),Vector3(0.38,0.485,0.08),BRASS)
	m.box(Vector3(-0.025,1.71,0.104),Vector3(0.32,0.43,0.022),Color("#283949"))
	m.pot(Vector3(-0.03,1.74,0.122),Vector3(0.072,0.10,0.018),Color("#e1ae75"))
	m.pot(Vector3(-0.03,1.597,0.122),Vector3(0.123,0.076,0.019),Color("#932d38"))
	for x: float in [-0.56,-0.41,0.49]:
		m.tube(Vector3(x,1.46,0.22),Vector3(x,1.625,0.22),0.048,0.048,IVORY,7)
		m.fire.ell(Vector3(x,1.687,0.22),Vector3(0.033,0.06,0.03),WARM,Vector3.ZERO,5)
	for i: int in 3:
		m.tube(Vector3(-0.326,0.252,0.046+i*0.12),Vector3(0.326,0.252,0.046+i*0.12),0.064,0.064,TIMBER,7)
	# A brass rail carries hanging bundles of dried rosemary and iron tools.
	m.tube(Vector3(-0.712,1.268,0.47),Vector3(0.712,1.268,0.47),0.017,0.017,BRASS,5)
	for side: float in [-1.0,1.0]:
		var point := Vector3(side*0.63,1.27,0.47)
		m.tube(point-Vector3(0,0,0.178),point,0.033,0.032,IRON,6)
		m.pot(point,Vector3.ONE*0.036,GOLD,6)
		var end := point-Vector3(0,0.118,0)
		m.tube(point,end,0.014,0.012,GRAIN,4)
		for i: int in range(-2,3):
			var length := 0.234+sin(i*3.16+side)*0.049
			var leaf := end+Vector3(0.046*i,-length,0.052)
			m.tube(end,leaf,0.012,0.031,Color("#68784d") if i%2 else Color("#9d9f56"),5)
		m.box(end,Vector3(0.086,0.045,0.042),Color("#a34135"))
		var foot := Vector3(side*0.286,0.236,0.435)
		m.tube(foot,foot+Vector3.UP*0.251,0.025,0.017,IRON,6)
		m.pot(foot+Vector3.UP*0.251,Vector3.ONE*0.038,BRASS,6)
	m.tube(Vector3(-0.36,0.353,0.438),Vector3(0.36,0.353,0.438),0.022,0.022,IRON,6)
	_burn(m,Vector3(0,0.36,0.21),1.4)

static func _forge(m: Batch) -> void:
	m.tube(Vector3.ZERO,Vector3.UP*1.12,0.475,0.37,MORTAR,12)
	for row: int in 6:
		var radius := 0.461-row*0.014
		for i: int in 12:
			var a := TAU*i/12.0+(row%2)*PI/12.0
			if cos(a)>0.78 and row in [1,2,3]: continue
			var c := Vector3(radius*sin(a),row*0.19+0.093,radius*cos(a))
			m.box(c,Vector3(radius*0.503,0.181,0.118),Color("#974633").lightened(0.09*((i+row*3)%3)),Vector3(0,a,0))
	for h: float in [0.18,0.87,1.09]:
		m.tube(Vector3.UP*h,Vector3.UP*(h+0.038),0.555-h*0.077,0.555-h*0.077,IRON,12)
	m.box(Vector3(0,0.433,0.446),Vector3(0.43,0.44,0.053),IRON)
	m.glow(Vector3(0,0.418,0.476),Vector3(0.369,0.338,0.025),EMBERS)
	_burn(m,Vector3(0,0.34,0.504),0.69)
	for x: int in range(-2,3):
		m.box(Vector3(0.092*x,0.426,0.55),Vector3(0.017,0.35,0.024),IRON)
	# Hammered copper hood and a flue with collar rings.
	m.tube(Vector3.UP*1.15,Vector3.UP*1.53,0.505,0.161,COPPER,8)
	m.tube(Vector3.UP*1.53,Vector3.UP*2.04,0.153,0.148,IRON,8)
	for h: float in [1.51,1.89,2.02]:
		m.tube(Vector3.UP*h,Vector3.UP*(h+0.053),0.18,0.18,BRASS,8)
	m.tube(Vector3.UP*2.07,Vector3.UP*2.076,0.122,0.122,NIGHT,8)

static func _stove(m: Batch) -> void:
	for x: float in [-0.362,0.362]:
		for z: float in [-0.305,0.305]:
			m.tube(Vector3(x,0,z),Vector3(x,0.23,z),0.07,0.052,IRON,7)
	m.box(Vector3(0,0.455,0),Vector3(0.91,0.62,0.78),Color("#2e4249"))
	m.box(Vector3(0,0.416,0.414),Vector3(0.56,0.395,0.074),IRON)
	m.glow(Vector3(0,0.429,0.456),Vector3(0.46,0.259,0.019),EMBERS)
	_burn(m,Vector3(0,0.341,0.468),0.52)
	for i: int in range(-2,3):
		m.box(Vector3(i*0.095,0.44,0.493),Vector3(0.031,0.35,0.027),IRON)
	m.box(Vector3(0,0.775,0),Vector3(1.01,0.104,0.873),RIM)
	m.box(Vector3(0,0.732,0),Vector3(1.036,0.027,0.89),BRASS)
	for x: float in [-0.339,0.339]:
		m.tube(Vector3(x,0.65,0.39),Vector3(x,0.65,0.47),0.042,0.045,BRASS,7)
	m.tube(Vector3(-0.3,0.8,-0.23),Vector3(-0.3,1.61,-0.23),0.116,0.095,IRON)
	for h: float in [1.00,1.51]:
		m.tube(Vector3(-0.3,h,-0.23),Vector3(-0.3,h+0.055,-0.23),0.118,0.118,COPPER)
	m.tube(Vector3(0.09,0.84,0.055),Vector3(0.09,1.09,0.055),0.238,0.304,COPPER,14)
	m.tube(Vector3(0.09,1.09,0.055),Vector3(0.09,1.126,0.055),0.32,0.32,BRASS,14)
	m.tube(Vector3(0.09,1.126,0.055),Vector3(0.09,1.133,0.055),0.29,0.29,Color("#8d2722"),14)
	for i: int in 8:
		var a := i*2.39
		m.pot(Vector3(0.09+cos(a)*(0.03*i),1.13,0.055+sin(a)*(0.03*i)),Vector3(0.043,0.03,0.046),Color("#73934c") if i%2 else Color("#ffae39"),6)
	m.tube(Vector3(0.18,1.11,0.003),Vector3(0.401,1.422,0.001),0.027,0.019,GRAIN,6)
	m.pot(Vector3(0.401,1.422,0.001),Vector3(0.022,0.05,0.045),PLANK,6)

static func _altar(m: Batch) -> void:
	var stone := Color("#405566")
	var jade := Color("#327574")
	m.tube(Vector3.ZERO,Vector3.UP*0.205,0.56,0.526,stone,8)
	m.tube(Vector3.UP*0.2,Vector3.UP*0.249,0.525,0.507,BRASS,8)
	m.tube(Vector3.UP*0.248,Vector3.UP*0.72,0.465,0.305,jade,8)
	for i: int in 8:
		var a := TAU*i/8
		var u := Vector3(cos(a),0,sin(a))
		m.tube(u*0.466+Vector3.UP*0.26,u*0.307+Vector3.UP*0.708,0.055,0.032,stone,4)
		m.lit.ell(u*0.457+Vector3.UP*0.372,Vector3(0.024,0.073,0.024),GLASS,Vector3.ZERO,5)
	m.tube(Vector3.UP*0.702,Vector3.UP*0.832,0.38,0.503,stone,8)
	m.tube(Vector3.UP*0.834,Vector3.UP*0.865,0.53,0.527,BRASS,8)
	m.tube(Vector3.UP*0.866,Vector3.UP*0.88,0.51,0.51,NIGHT,8)
	for i: int in 6:
		var a := TAU*i/6
		var u := Vector3(cos(a),0,sin(a))
		m.tube(u*0.25+Vector3.UP*0.87,u*0.26+Vector3.UP*1.084,0.064,0.002,BRASS,4)
	m.fire.tube([Vector3.UP*1.03,Vector3.UP*1.32,Vector3.UP*1.69],[0.002,0.18,0.002],GLASS,5)
	m.fire.tube([Vector3(0.061,1.13,0.061),Vector3(0.061,1.33,0.061),Vector3(0.061,1.56,0.061)],[0.006,0.1,0.006],IVORY,4)

static func _exit(m: Batch) -> void:
	for i: int in 4:
		m.box(Vector3(0,0.043,0.22*i-0.328),Vector3(1.45,0.069,0.21),PLANK.darkened(0.1*(i%2)))
	for side: float in [-1.0,1.0]:
		m.box(Vector3(side*0.65,0.09,0),Vector3(0.055,0.02,0.85),BRASS)
		m.tube(Vector3(side*0.23,0.104,0.018),Vector3(0,0.104,0.242),0.029,0.029,GOLD,5)
	m.tube(Vector3(0,0.104,-0.254),Vector3(0,0.104,0.213),0.037,0.036,GOLD,6)

static func _fish(m: Batch) -> void:
	var jade := Color("#53a5a6")
	for i: int in 2:
		var p := Vector3(-0.16+i*0.35,0.05,0.1-i*0.27)
		var dir := Vector3.RIGHT if i==0 else Vector3.LEFT
		m.pot(p,Vector3(0.186,0.045,0.065),jade,7)
		m.tube(p-dir*0.157,p-dir*0.247,0.017,0.083,Color("#ca8158"),4)
		m.pot(p+dir*0.11+Vector3.UP*0.04,Vector3.ONE*0.012,NIGHT,5)
		for j: int in 3:
			m.lit.ell(p+Vector3(0.09*j,0.084+0.018*j,0.066),Vector3.ONE*0.017,Color("#b5e6e2"),Vector3.ZERO,5)

static func _garden(m: Batch) -> void:
	m.box(Vector3(0,0.038,0),Vector3(0.93,0.07,0.93),Color("#69432b"))
	for i: int in range(-1,2):
		for j: int in range(-1,2):
			var origin := Vector3(0.285*i,0.06,0.285*j)
			var peak := origin + Vector3(0.044*sin(i*2.8),0.232+cos(j*5+i)*0.07,0.03)
			m.tube(origin,peak,0.029,0.011,Color("#587437"),4)
			for side: float in [-1.0,1.0]:
				var u := origin.lerp(peak,0.42)
				m.tube(u,u+Vector3(0.116*side,0.12,0.039),0.049,0.002,Color("#9fb656"),4)
			m.pot(peak,Vector3(0.061,0.044,0.064),GOLD if (i+j)%2 else Color("#ed7350"),6)

static func _loom(m: Batch) -> void:
	for side: float in [-1.0,1.0]:
		m.box(Vector3(0.436*side,0.048,0),Vector3(0.12,0.096,0.78),TIMBER)
		m.box(Vector3(0.436*side,0.778,0),Vector3(0.109,1.55,0.116),PLANK)
	for y: float in [0.53,1.13,1.411]:
		m.tube(Vector3(-0.551,y,0),Vector3(0.551,y,0),0.064,0.064,GRAIN)
	for i: int in 13:
		m.tube(Vector3(0.054*(i-6),0.52,0.064),Vector3(0.054*(i-6),1.43,0.064),0.009,0.009,IVORY,4)
	for i: int in 11:
		m.box(Vector3(0,0.422+i*0.043,0.094),Vector3(0.702,0.045,0.045),GOLD if i%4==0 else Color("#277370"))

static func _anvil(m: Batch) -> void:
	m.tube(Vector3.ZERO,Vector3.UP*0.52,0.427,0.382,TIMBER,10)
	m.tube(Vector3.UP*0.389,Vector3.UP*0.479,0.41,0.41,IRON,10)
	m.box(Vector3(0,0.586,0),Vector3(0.67,0.14,0.48),IRON)
	m.box(Vector3(0,0.734,0),Vector3(0.44,0.17,0.32),RIM)
	m.box(Vector3(0.086,0.902,0),Vector3(0.782,0.175,0.447),IRON)
	m.box(Vector3(0.086,1.008,0),Vector3(0.78,0.041,0.45),Color("#87959c"))
	m.tube(Vector3(-0.30,0.943,0),Vector3(-0.61,0.99,0),0.133,0.008,Color("#6d787b"),6)
	m.box(Vector3(-0.06,1.098,-0.052),Vector3(0.15,0.137,0.239),MORTAR)
	m.tube(Vector3(0,1.102,-0.052),Vector3(0.431,1.051,0.077),0.029,0.039,PLANK,7)
