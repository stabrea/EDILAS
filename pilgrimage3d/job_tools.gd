extends RefCounted
## One shared surface per tool. Gripped props pivot at the hand. The anvil
## rests on the ground and its billet meets the hammer face at 0.825 m.
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const DARK := "303246"
const STEEL := "728497"
const EDGE := "cbd8dc"
const BRASS := "f2bd61"
const OAK := "965237"
const HIDE := "5c3328"
const BONE := "f6e7bb"
const LEAF := "78b34e"
static var _cache: Dictionary[String,ArrayMesh] = {}

static func mesh(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	var m := Ink.new()
	match id:
		"hammer": _hammer(m)
		"anvil": _anvil(m)
		"tongs": _tongs(m)
		"book": _book(m)
		"quill": _quill(m)
		"orb": _orb(m)
		"lantern": _lantern(m)
		"satchel": _satchel(m)
		"flowers": _flowers(m)
		"flask": _flask(m)
		"mortar": _mortar(m)
		"spear": _spear(m)
		"net": _net(m)
		"spark": _spark(m)
		"tankard": _tankard(m)
		"towel": _towel(m)
		_:
			push_error("Unknown village tool "+id)
			return null
	var item := m.finish()
	if id in ["orb","spark","lantern","anvil"]:
		var glow := item.surface_get_material(0).duplicate() as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		glow.emission = Color.WHITE
		glow.emission_energy_multiplier = 1.4 if id=="spark" else 0.53 if id=="orb" else 0.23
		item.surface_set_material(0,glow)
	_cache[id] = item
	return item

static func _shaft(m: Ink, a: float, b: float, r: float, color: String) -> void:
	m.rod(Vector3.UP*a,Vector3.UP*b,r,r,color,8)

static func _hammer(m: Ink) -> void:
	_shaft(m,-0.134,0.445,0.026,OAK)
	_shaft(m,-0.105,0.108,0.031,HIDE)
	for y: float in [-0.126,0.101,0.272]:
		_shaft(m,y,y+0.021,0.034,BRASS)
	m.box(Vector3(0,0.37,0),Vector3(0.209,0.15,0.144),DARK)
	for side: float in [-1.0,1.0]:
		m.box(Vector3(0,0.37,0.079*side),Vector3(0.24,0.16,0.022),STEEL)
		m.box(Vector3(0,0.445,0.079*side),Vector3(0.23,0.01,0.022),EDGE)
		m.box(Vector3(0.104*side,0.37,0),Vector3(0.008,0.075,0.075),BRASS,Vector3(PI/4,0,0))
	m.box(Vector3(0,0.449,0),Vector3(0.09,0.008,0.068),BRASS)

static func _anvil(m: Ink) -> void:
	m.loft([[0,0.198,0.2,0,0],[0.48,0.166,0.168,0,0]],Color(OAK),10)
	for i: int in 9:
		var d := Vector3(cos(i*TAU/9),0,sin(i*TAU/9))
		m.rod(d*0.195,d*0.165+Vector3.UP*0.466,0.006,0.007,HIDE,4)
	_shaft(m,0.06,0.111,0.199,DARK)
	_shaft(m,0.4,0.452,0.18,DARK)
	_shaft(m,0.449,0.459,0.178,BRASS)
	m.box(Vector3(0,0.5,0),Vector3(0.322,0.06,0.292),DARK)
	m.loft([[0.525,0.18,0.16,0,0],[0.626,0.087,0.081,0,0],[0.727,0.187,0.134,0,0]],Color(STEEL),8)
	m.box(Vector3(0,0.74,0),Vector3(0.355,0.08,0.252),DARK)
	m.rod(Vector3(0,0.739,0.11),Vector3(0,0.765,0.223),0.051,0.009,STEEL)
	m.box(Vector3(0,0.78,0),Vector3(0.37,0.02,0.261),EDGE)
	m.box(Vector3(0,0.806,0),Vector3(0.383,0.032,0.072),"ff6515")
	m.box(Vector3(0,0.821,0),Vector3(0.196,0.008,0.069),"fff691")

static func _tongs(m: Ink) -> void:
	for s: float in [-1.0,1.0]:
		m.tube([Vector3(-0.046*s,0,-0.09),Vector3(0,0.01*s,0.171),Vector3(0.056*s,0,0.259),
				Vector3(0.031*s,0,0.32)],[0.012,0.019,0.018,0.012],Color(STEEL),6)
		m.rod(Vector3(-0.043*s,0,-0.084),Vector3(-0.02*s,0,0.063),0.017,0.014,HIDE)
	_shaft_at(m,Vector3(0,0,0.171),0.044,0.025,BRASS)

static func _shaft_at(m: Ink, at: Vector3, half: float, r: float, color: String) -> void:
	m.rod(at-Vector3.UP*half,at+Vector3.UP*half,r,r,color,6)

static func _book(m: Ink) -> void:
	m.box(Vector3(0,-0.005,0),Vector3(0.053,0.061,0.318),HIDE)
	for side: float in [-1.0,1.0]:
		var rot := Vector3(0,0,side*0.23)
		var frame := Basis.from_euler(rot)
		var at := Vector3(side*0.125,0,0)
		m.box(frame*(at-Vector3.UP*0.019),Vector3(0.258,0.022,0.31),"85362b",rot)
		m.box(frame*(at+Vector3.UP*0.013),Vector3(0.242,0.044,0.295),BONE,rot)
		for i: int in 5:
			var offset := Vector3(0,0.036,0.078-i*0.04)
			m.box(frame*(at+offset),Vector3(0.194 if i!=4 else 0.126,0.003,0.011),"ba3739" if i==0 else "695048",rot)
		m.box(frame*(at+Vector3(side*0.104,-0.009,0.146)),Vector3(0.048,0.027,0.03),BRASS,rot)
	m.box(Vector3(0,0.02,-0.134),Vector3(0.025,0.029,0.155),"ca3933")

static func _quill(m: Ink) -> void:
	m.rod(Vector3(0,-0.09,0),Vector3(0,0.286,0),0.003,0.009,BRASS)
	m.rod(Vector3(0,-0.09,0),Vector3(0,-0.046,0),0.002,0.01,DARK)
	for i: int in 7:
		var p := Vector3.UP*(0.054+i*0.029)
		for side: float in [-1.0,1.0]:
			var reach := (0.038 if i<5 else 0.015)*side
			m.tri(p,p+Vector3(reach,0.057,reach*0.6),p+Vector3.UP*0.045,Color("59cdc7" if side<0 else "ddffff"))

static func _orb(m: Ink) -> void:
	m.oval(Vector3.ZERO,Vector3.ONE*0.123,"2476cb",8,5)
	for i: int in 6:
		var delta := Vector3(cos(i*PI/3),0,sin(i*PI/3))*0.125
		m.oval(delta,Vector3(0.022,0.048,0.022),"76fcff",5,3)
	m.ring(Vector3.ZERO,Vector2.ONE*0.21,0.008,BRASS,Vector3(1.17,0,0.36))
	m.ring(Vector3.ZERO,Vector2.ONE*0.17,0.007,"78f7ff",Vector3(-0.44,1.42,0))
	m.oval(Vector3(0,0.167,0),Vector3.ONE*0.024,"fff9cd",5,3)

static func _lantern(m: Ink) -> void:
	m.tube([Vector3(-0.083,-0.108,0),Vector3(-0.061,0,0),Vector3(0.061,0,0),Vector3(0.083,-0.108,0)],[0.01],Color(DARK),5)
	_shaft(m,-0.298,-0.134,0.094,"ffdf84")
	_shaft(m,-0.324,-0.288,0.111,DARK)
	_shaft(m,-0.307,-0.297,0.114,BRASS)
	m.rod(Vector3(0,-0.148,0),Vector3(0,-0.093,0),0.117,0.047,DARK,8)
	_shaft(m,-0.158,-0.141,0.113,BRASS)
	for i: int in 4:
		_shaft_at(m,Vector3(cos(i*PI/2),0,sin(i*PI/2))*0.094-Vector3.UP*0.225,0.085,0.012,HIDE)

static func _satchel(m: Ink) -> void:
	m.loft([[-0.301,0.136,0.101,0,0],[-0.167,0.18,0.133,0,0]],Color("d49b59"),10)
	m.loft([[-0.196,0.176,0.131,0,0],[-0.153,0.184,0.14,0,0]],Color(HIDE),10)
	m.tube([Vector3(-0.166,-0.2,0),Vector3(-0.108,0,0),Vector3(0.108,0,0),Vector3(0.166,-0.2,0)],[0.019],Color(OAK))
	m.box(Vector3(0.074,-0.205,0.135),Vector3(0.103,0.118,0.012),BONE,Vector3(0.16,0,0))
	for i: int in 5:
		var p := Vector3(cos(TAU*i/5)*0.096,-0.136,sin(TAU*i/5)*0.064)
		m.oval(p,Vector3.ONE*0.056,["c63029","92b947","ffab37"][i%3],6,4)
		m.rod(p+Vector3.UP*0.045,p+Vector3(0.036,0.073,0),0.019,0.004,LEAF,4)

static func _flowers(m: Ink) -> void:
	for i: int in 6:
		var p := Vector3(cos(TAU*i/6)*0.086,0.229+sin(i*8.0)*0.035,sin(TAU*i/6)*0.086)
		m.rod(-p*0.55,p,0.008,0.006,"457147",4)
		m.oval(p,Vector3(0.064,0.052,0.062),["f55261","ffb047","efb0dd"][i%3],6,3)
		m.oval(p+Vector3.UP*0.046,Vector3(0.029,0.015,0.029),BONE,4,2)
	_shaft(m,-0.066,-0.036,0.034,"d24d51")

static func _flask(m: Ink) -> void:
	m.loft([[-0.105,0.046,0.046,0,0],[-0.041,0.082,0.082,0,0],[0.02,0.071,0.071,0,0]],Color("16a88e"),9)
	m.rod(Vector3.UP*0.02,Vector3.UP*0.057,0.071,0.033,"84efde",9)
	_shaft(m,0.056,0.09,0.034,"cef5ea")
	_shaft(m,0.062,0.076,0.044,BRASS)
	_shaft(m,0.09,0.105,0.023,OAK)
	m.oval(Vector3(0.032,0.005,0.067),Vector3(0.01,0.021,0.008),"f9ffff",5,3)

static func _mortar(m: Ink) -> void:
	m.loft([[-0.138,0.069,0.069,0,0],[-0.11,0.071,0.071,0,0],[-0.023,0.13,0.13,0,0]],Color("889ca0"),10)
	_shaft(m,-0.041,-0.023,0.132,BRASS)
	_shaft(m,-0.022,-0.003,0.13,"e2ddc5")
	_shaft(m,-0.003,0,0.108,"487344")
	for i: int in 7:
		var d := Vector3(cos(i*TAU/7),0,sin(i*TAU/7))
		m.oval(d*0.071,Vector3(0.025,0.016,0.035),LEAF if i%2==0 else "bebe58",5,3)

static func _spear(m: Ink) -> void:
	_shaft(m,-0.84,0.808,0.027,OAK)
	_shaft(m,-0.88,-0.791,0.035,DARK)
	_shaft(m,0.698,0.833,0.048,DARK)
	for y: float in [0.712,0.769,0.813,-0.798]:
		_shaft(m,y,y+0.02,0.05,BRASS)
	m.loft([[0.827,0.035,0.026,0,0],[0.873,0.088,0.035,0,0],[1.1,0.003,0.002,0,0]],Color(EDGE),4)
	m.rod(Vector3(0,0.85,0.035),Vector3(0,1.075,0.006),0.01,0.002,STEEL,5)
	m.tube([Vector3(0,0.69,0),Vector3(0.066,0.62,0),Vector3(0.048,0.43,0)],[0.035,0.033,0.013],Color("df4736"))

static func _net(m: Ink) -> void:
	m.rod(Vector3(0,0,-0.145),Vector3(0,0,0.34),0.022,0.017,OAK)
	m.rod(Vector3(0,0,0.253),Vector3(0,0,0.331),0.025,0.025,BRASS)
	var top := Vector3(0,0,0.48)
	m.ring(top,Vector2(0.233,0.182),0.017,OAK,Vector3(PI/2,0,0))
	m.ring(top-Vector3.UP*0.14,Vector2(0.16,0.12),0.006,"d4bd8c",Vector3(PI/2,0,0))
	for i: int in 10:
		var edge := Vector3(cos(TAU*i/10)*0.233,0,sin(TAU*i/10)*0.182)
		m.rod(top+edge,top+Vector3(0,-0.3,0),0.008,0.005,BONE,4)

static func _spark(m: Ink) -> void:
	for i: int in 14:
		var axis := Vector3(cos(i*2.4),0.26+fmod(i*1.932,1.53),sin(i*2.4)).normalized()
		var end := axis*(0.13+fmod(i*0.581,0.28))
		m.rod(end-axis*0.085,end,0.017,0.001,"ff8338" if i%2==0 else "fff68a",4)
	m.oval(Vector3.ZERO,Vector3(0.084,0.044,0.063),"fff8be",6,3)

static func _tankard(m: Ink) -> void:
	_shaft(m,-0.112,0.090,0.098,OAK)
	for h: float in [-0.111,0.079]:
		_shaft(m,h,h+0.025,0.105,BRASS)
	_shaft(m,0.104,0.106,0.087,HIDE)
	m.tube([Vector3(-0.087,0.064,0),Vector3(-0.16,0.073,0),Vector3(-0.161,-0.068,0),Vector3(-0.087,-0.062,0)],[0.015],Color(OAK),6)
	for i: int in 9:
		var d := Vector3(cos(i*TAU/9),0,sin(i*TAU/9))
		m.rod(d*0.096-Vector3.UP*0.085,d*0.096+Vector3.UP*0.076,0.006,0.006,HIDE,4)

static func _towel(m: Ink) -> void:
	# A doubled strip with a linen selvedge. The pinched corner is the grip.
	m.loft([[-0.148,0.075,0.034,0.06,0.038],[-0.08,0.079,0.04,0.036,0.018],
			[0.032,0.043,0.05,0,0],[0.056,0.024,0.03,0,0]],Color(BONE),7)
	m.rod(Vector3(-0.014,-0.122,0.052),Vector3(0.114,-0.122,0.064),0.008,0.009,"317b78",4)
