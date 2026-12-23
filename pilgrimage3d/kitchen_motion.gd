extends RefCounted
## A serving shelf, an eccentric brass stirring paddle and the food on the board.
## Shared geometry carries no inventory or progression state.
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const IRON := Color("393149")
const GOLD := Color("f1bc60")
const GLAZE := Color("53b5b1")
const WOOD := Color("7e432b")
const FLESH := Color("ffd18f")
const ROOT := Color("ff8122")
const LEAF := Color("7cb93d")
const GREEN := Color("397632")
const WHITE := Color("fff2c1")
static var _cache: Dictionary[String,ArrayMesh] = {}

static func mesh(kind: String) -> ArrayMesh:
	if _cache.has(kind): return _cache[kind]
	var m := Batch.new()
	match kind:
		"board": _board(m)
		"stirrer": _stirrer(m)
		"broth": _broth(m)
		_: _portion(m,kind)
	_cache[kind] = m.timber.finish()
	return _cache[kind]

static func _board(m: Batch) -> void:
	# Feet are inset and terminate below a slightly splayed spruce slab.
	for i: int in [-1,1]:
		for j: int in [-1,1]:
			var v := Vector3(i*0.35,-0.795,j*0.31)
			m.tube(v,Vector3(i*0.31,-0.055,j*0.28),0.051,0.037,WOOD,7)
			m.tube(v,v+Vector3.UP*0.099,0.054,0.054,IRON,7)
			m.tube(v+Vector3.UP*0.098,v+Vector3.UP*0.124,0.058,0.058,GOLD,7)
		m.box(Vector3(0,-0.18,i*0.28),Vector3(0.68,0.093,0.08),WOOD)
		m.box(Vector3(i*0.31,-0.18,0),Vector3(0.086,0.093,0.62),WOOD)
	m.box(Vector3(0,-0.081,0),Vector3(0.92,0.111,0.84),Color("582f24"))
	m.box(Vector3(0,-0.052,0),Vector3(0.93,0.013,0.85),GOLD)
	for i: int in 4:
		m.box(Vector3(0,-0.016,(i-1.5)*0.21),Vector3(0.92,0.036,0.207),Color("bd8254").darkened((i%3)*0.046))
	m.box(Vector3(0,0.009,0),Vector3(0.76,0.012,0.857),Color("064045"))
	m.box(Vector3(0,-0.098,0.43),Vector3(0.76,0.22,0.014),Color("0f5860"))
	for sign_x: float in [-1.0,1.0]:
		m.box(Vector3(sign_x*0.343,0.017,0),Vector3(0.014,0.005,0.86),GOLD)
		m.box(Vector3(sign_x*0.343,-0.097,0.438),Vector3(0.014,0.222,0.004),GOLD)
	for i: int in 5:
		m.box(Vector3((i-2)*0.129,-0.103,0.44),Vector3(0.062,0.062,0.012),GLAZE if i%2 else GOLD,Vector3(0,0,PI/4))

static func _stirrer(m: Batch) -> void:
	# Hinge at the lip. Handle and submerged scoop swing around this pin.
	m.tube(Vector3(0.21,-0.061,-0.024),Vector3(-0.209,0.39,0.03),0.025,0.021,WOOD,8)
	m.tube(Vector3(-0.15,0.323,0.022),Vector3(-0.237,0.42,0.036),0.036,0.032,GOLD,8)
	m.pot(Vector3(-0.247,0.43,0.038),Vector3(0.043,0.046,0.043),GLAZE,7)
	m.timber.ell(Vector3(0.22,-0.051,-0.028),Vector3(0.079,0.027,0.059),FLESH,Vector3(0,0,-0.53),8)
	m.tube(Vector3(0,0.148,-0.04),Vector3(0,0.148,0.047),0.066,0.066,GOLD,8)
	m.tube(Vector3(0,0.148,0.049),Vector3(0,0.148,0.061),0.038,0.038,IRON,6)

static func _broth(m: Batch) -> void:
	m.tube(Vector3(0,-0.022,0),Vector3(0,0.002,0),0.275,0.278,Color("b8461d"),18)
	for i: int in 9:
		var angle := TAU*i/9.0
		var p := Vector3(cos(angle),0,sin(angle))*(0.106+0.052*(i%3))
		if i%2:
			m.timber.ell(p,Vector3(0.059,0.027,0.03),LEAF,Vector3(0,-angle,0.24),6)
		else:
			m.tube(p,p+Vector3.UP*0.022,0.049,0.045,ROOT,7)
			m.tube(p+Vector3.UP*0.023,p+Vector3.UP*0.025,0.022,0.022,FLESH,6)

static func _portion(m: Batch,id: String) -> void:
	match id:
		"carrot":
			m.tube(Vector3.DOWN*0.028,Vector3.UP*0.028,0.069,0.064,ROOT,9)
			m.tube(Vector3.UP*0.029,Vector3.UP*0.032,0.04,0.04,Color("ffb542"),8)
			m.tube(Vector3.UP*0.032,Vector3.UP*0.034,0.019,0.019,FLESH,7)
		"berry":
			for i: int in 3:
				m.pot(Vector3(0.037*cos(i*2.1),0.018*(i%2),0.037*sin(i*2.1)),Vector3.ONE*0.04,Color("c82c42"),6)
			m.pot(Vector3(0,0.056,0),Vector3(0.067,0.013,0.027),GREEN,6)
		"meat","fish":
			var tint := Color("fa9072") if id=="fish" else Color("b6382d")
			m.pot(Vector3.ZERO,Vector3(0.109,0.048,0.069),tint,8)
			for i: int in [-1,0,1]:
				var p := Vector3(i*0.041,0.038,0)
				m.tube(p+Vector3(-0.014,0,-0.043),p+Vector3(0.013,0,0.043),0.008,0.006,FLESH,5)
		"egg":
			m.pot(Vector3.ZERO,Vector3(0.102,0.024,0.088),WHITE,8)
			m.pot(Vector3.UP*0.024,Vector3(0.057,0.039,0.057),Color("ffa018"),7)
		_:
			for i: int in 3:
				var a := float(i-1)*0.8
				var p := Vector3(cos(a),0,-sin(a))*0.046
				m.timber.ell(p,Vector3(0.079,0.018,0.034),LEAF if i==1 else GREEN,Vector3(0,a,0.44),6)
				m.tube(p+Vector3.UP*0.014,p*2.25+Vector3.UP*0.041,0.006,0.003,Color("c3d965"),5)
