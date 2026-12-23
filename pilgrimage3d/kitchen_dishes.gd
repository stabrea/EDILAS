extends RefCounted
## One shared, colored surface per recipe. All serving ware fits the stove's
## oak board. Local X runs across the plate and positive Z faces the diner.
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const KINDS := ["stew","fish_pie","omelet","feast","root_glaze","fern_roll","fire_ribs",
	"tide_chowder","dune_cake","dusk_fillet","sunrise_roast"]
const JADE := Color("23636c")
const PORCELAIN := Color("e3edda")
const GOLD := Color("fabc56")
const BONE := Color("ffe4af")
const HONEY := Color("f89431")
const ROOT := Color("f35a17")
const SHERRY := Color("881b39")
const JAM := Color("c5164e")
const LEAF := Color("94cb39")
const HERB := Color("297447")
const SEAR := Color("61231f")
const CRUST := Color("bb4b20")
const UP := Vector3.UP
static var _plates: Dictionary[String,ArrayMesh] = {}

static func make(id: String) -> ArrayMesh:
	var dish := id.get_slice("@",0)
	if dish not in KINDS:
		dish = "stew"
	if _plates.has(dish):
		return _plates[dish]
	var m := Batch.new()
	var bowl := dish in ["stew","tide_chowder"]
	_ceramic(m,bowl)
	match dish:
		"stew","tide_chowder": _broth(m,dish=="tide_chowder")
		"fish_pie": _pie(m)
		"omelet": _fold(m)
		"root_glaze": _carrots(m)
		"fern_roll": _rolls(m)
		"fire_ribs": _ribs(m)
		"dune_cake": _cake(m)
		"dusk_fillet": _fillet(m)
		"feast","sunrise_roast": _roast(m,dish=="sunrise_roast")
	_plates[dish] = m.timber.finish()
	return _plates[dish]

static func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3((x+z)*0.70710678,y,(z-x)*0.70710678)

static func _ring(a: float, r: float, y: float) -> Vector3:
	return _p(cos(a)*r,y,sin(a)*r)

static func _disc(m: Batch,y: float,top: float,r1: float,r2: float,color: Color) -> void:
	m.tube(UP*y,UP*top,r1,r2,color,24)

static func _ceramic(m: Batch,bowl: bool) -> void:
	_disc(m,0.0,0.019,0.166,0.174,JADE)
	var rim := 0.144 if bowl else 0.066
	var base := 0.177 if bowl else 0.252
	_disc(m,0.018,0.031,0.173,base,JADE.darkened(0.23))
	_disc(m,0.030,0.040,base,base+0.006,PORCELAIN)
	for i: int in 24:
		var a := i*TAU/24
		var b := (i+1)*TAU/24
		var lip_a := _ring(a,0.34,rim)
		var lip_b := _ring(b,0.34,rim)
		m.timber.quad(_ring(a,base,0.031),lip_a,lip_b,_ring(b,base,0.031),JADE)
		m.timber.quad(_ring(a,base+0.006,0.040),_ring(b,base+0.006,0.040),_ring(b,0.314,rim),_ring(a,0.314,rim),PORCELAIN)
		m.timber.quad(_ring(a,0.314,rim),_ring(b,0.314,rim),lip_b,lip_a,GOLD if i%6==1 else JADE)
		m.timber.quad(lip_a,_ring(a,0.342,rim+0.006),_ring(b,0.342,rim+0.006),lip_b,GOLD)

static func _leaf(m: Batch,p: Vector3,a: float,length: float) -> void:
	var d := _ring(a,length,0)
	var w := _ring(a+PI*0.5,length*0.29,0)
	var mid := p+d*0.49+UP*0.023
	var point := p+d+UP*0.028
	var ridge := mid+UP*0.015
	m.timber.quad(p,mid+w,point,ridge,HERB)
	m.timber.quad(p,ridge,point,mid-w,LEAF)

static func _sprig(m: Batch,p: Vector3,a: float) -> void:
	for i: int in [-1,0,1]:
		_leaf(m,p,a+i*0.73,0.091 if i!=0 else 0.122)

static func _berries(m: Batch,p: Vector3) -> void:
	for i: int in 3:
		var pos := p+_ring(i*TAU/3,0.034,0)
		m.pot(pos,Vector3.ONE*0.034,SHERRY if i==0 else JAM,7)
		m.pot(pos+_p(0.009,0.031,-0.002),Vector3.ONE*0.007,Color("ff94a4"),5)
	_sprig(m,p+UP*0.016,4.3)

static func _broth(m: Batch,chowder: bool) -> void:
	var stock := Color("ffc96f") if chowder else Color("c63310")
	_disc(m,0.096,0.124,0.232,0.287,stock)
	for i: int in 12:
		var a := i*2.40
		var p := _ring(a,0.069+i*0.014,0.130)
		if i%3==0:
			_sprig(m,p,a+PI)
		elif chowder and i%2:
			m.box(p,Vector3(0.071,0.031,0.105),Color("ff9373"),Vector3(0.2,a,0.1))
			m.box(p+UP*0.018,Vector3(0.058,0.012,0.018),BONE,Vector3(0.2,a,0.1))
		else:
			m.tube(p-UP*0.02,p+UP*0.018,0.049,0.043,ROOT,9)
			m.tube(p+UP*0.018,p+UP*0.021,0.025,0.023,GOLD,7)
		m.pot(_ring(a+0.53,0.232,0.125),Vector3(0.017,0.006,0.011),BONE,5)

static func _pie(m: Batch) -> void:
	_disc(m,0.04,0.106,0.198,0.249,CRUST)
	m.pot(UP*0.109,Vector3(0.24,0.071,0.24),Color("ed8836"),14)
	for i: int in 16:
		m.pot(_ring(i*TAU/16,0.225,0.127),Vector3(0.044,0.028,0.044),GOLD,6)
	# A pastry trout is the baker's mark on Lily's pie.
	m.timber.ell(_p(0.022,0.183,0),Vector3(0.106,0.023,0.057),BONE,UP*PI*0.25,9)
	for sign_z: int in [-1,1]:
		m.tube(_p(-0.069,0.181,0),_p(-0.133,0.166,sign_z*0.051),0.017,0.026,BONE,6)
		m.box(_p(0,0.165,sign_z*0.106),Vector3(0.091,0.012,0.022),SEAR,UP*(PI*0.25-0.23))
	m.pot(_p(0.075,0.203,-0.012),Vector3.ONE*0.013,SEAR,6)

static func _fold(m: Batch) -> void:
	m.timber.ell(_p(0,0.082,0.01),Vector3(0.25,0.056,0.137),HONEY,UP*1.04)
	for i: int in 5:
		m.pot(_p(0.077*i-0.134,0.111,0.132-0.016*i),Vector3(0.039,0.019,0.032),HERB if i%2 else LEAF,6)
	m.timber.ell(_p(0,0.131,-0.022),Vector3(0.252,0.058,0.147),Color("ffd952"),Vector3(0.2,1.04,0.04))
	for i: int in 6:
		m.box(_ring(i*2.41,i*0.018,0.187),Vector3(0.037,0.011,0.014),HERB if i%2 else CRUST,UP*i)
	_sprig(m,_p(0.077,0.165,-0.028),5.3)

static func _carrots(m: Batch) -> void:
	m.pot(UP*0.048,Vector3(0.226,0.014,0.225),SHERRY)
	for i: int in [-1,0,1]:
		var start := _p(i*0.118,0.115,-0.125)
		var tip := _p(i*0.061-0.046,0.067,0.193-absf(i)*0.039)
		m.tube(start,tip,0.065,0.013,ROOT,10)
		m.tube(start+UP*0.062,tip+UP*0.011,0.014,0.004,HONEY,5)
		_sprig(m,start,4.7+0.47*i)
	_berries(m,_p(0.158,0.083,0.110))

static func _rolls(m: Batch) -> void:
	for i: int in [-1,0,1]:
		var p := _p(i*0.153,0.041,0.051*absf(i)-0.05)
		m.tube(p,p+UP*0.104,0.083,0.083,HERB,10)
		m.tube(p+UP*0.045,p+UP*0.062,0.085,0.085,LEAF,10)
		m.tube(p+UP*0.104,p+UP*0.113,0.070,0.068,LEAF,10)
		for j: int in 3:
			m.pot(p+_ring(j*TAU/3+i,0.032,0.118),Vector3(0.026,0.019,0.029),[ROOT,JAM,GOLD][j],6)
	_sprig(m,_p(0,0.048,0.102),1.64)

static func _ribs(m: Batch) -> void:
	for i: int in range(-2,3):
		var center := _p(i*0.075,0.088,absf(i)*0.029-0.046)
		m.tube(center-_p(0,0,0.128),center+_p(0,0.02,0.182),0.021,0.022,BONE,7)
		m.timber.ell(center,Vector3(0.062,0.062,0.159),CRUST if i%2 else Color("9b2b1a"),UP*PI*0.25,8)
		m.box(center+UP*0.057,Vector3(0.070,0.008,0.028),SEAR,UP*1.09)
		m.box(center+_p(0,0.054,0.066),Vector3(0.046,0.01,0.019),HONEY,UP*0.8)
	_sprig(m,_p(-0.109,0.129,-0.109),4.68)
	_sprig(m,_p(0.055,0.12,-0.147),5.14)

static func _cake(m: Batch) -> void:
	_disc(m,0.041,0.108,0.195,0.2,Color("cc6631"))
	_disc(m,0.108,0.123,0.205,0.205,SHERRY)
	_disc(m,0.123,0.172,0.2,0.193,Color("e49843"))
	_disc(m,0.172,0.189,0.207,0.19,BONE)
	for i: int in 9:
		m.pot(_ring(i*TAU/9,0.164,0.191),Vector3(0.031,0.022,0.031),JAM if i%3==0 else GOLD,6)
	_berries(m,UP*0.201)

static func _fillet(m: Batch) -> void:
	m.pot(UP*0.048,Vector3(0.25,0.012,0.223),Color("602444"))
	for i: int in range(-2,3):
		var p := _p(0.085*i,0.077,0.005*i*i)
		var w := 0.141-0.023*absf(i)-0.013*i
		m.timber.ell(p,Vector3(0.069,0.045,w),Color("6e5367"),UP*1.05,7)
		m.timber.ell(p+UP*0.036,Vector3(0.058,0.045,w),Color("fc795d"),UP*1.05,8)
		m.tube(p+_p(0,0.073,-w*0.62),p+_p(0.023,0.073,w*0.62),0.007,0.009,BONE,5)
	_berries(m,_p(-0.112,0.081,-0.164))
	_sprig(m,_p(0.085,0.122,0.059),0.5)

static func _roast(m: Batch,sunrise: bool) -> void:
	m.pot(UP*0.051,Vector3(0.273,0.015,0.232),SEAR)
	for i: int in 8:
		var a := i*TAU/8
		var p := _ring(a,0.209,0.082)
		m.tube(p-UP*0.024,p+UP*0.018,0.052,0.044,ROOT if i%2 else GOLD,7)
	if sunrise:
		for i: int in range(-2,3):
			var p := _p(i*0.073,0.137,-0.017)
			m.timber.ell(p,Vector3(0.052,0.100,0.16),CRUST,Vector3(0,0.74,-0.28),8)
			m.tube(p+_p(0.008,0.094,-0.042),p+_p(0.008,0.092,0.042),0.011,0.01,HONEY,5)
		_sprig(m,_p(-0.043,0.207,0.013),6.24)
	else:
		m.timber.ell(_p(0,0.128,-0.022),Vector3(0.152,0.098,0.172),Color("c35523"),UP*0.68,10)
		for i: int in [-1,1]:
			var p := _p(0.087*i,0.124,0.061)
			m.tube(p,p+_p(i*0.061,0.071,0.123),0.033,0.021,BONE,7)
			m.pot(p,Vector3(0.067,0.064,0.084),Color("e37a24"),7)
			m.pot(p+_p(i*0.061,0.071,0.123),Vector3.ONE*0.031,BONE,7)
		_sprig(m,_p(0.04,0.20,-0.044),4.4)
	_berries(m,_p(-0.178,0.105,-0.119))
