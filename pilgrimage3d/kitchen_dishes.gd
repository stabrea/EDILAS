extends RefCounted
## One shared, colored surface per recipe. All serving ware fits the stove's
## oak board. Local X runs across the plate and positive Z faces the diner.
const Glaze = preload("res://pilgrimage3d/meal_finish.gd")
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
	var ceramic_end:=m.timber._verts.size()
	# Sauce and stock are separate from the ingredients lying above them.
	match dish:
		"stew","tide_chowder": _stock(m,dish=="tide_chowder")
		"root_glaze": m.pot(UP*0.048,Vector3(0.226,0.014,0.225),SHERRY)
		"dusk_fillet": m.pot(UP*0.048,Vector3(0.25,0.012,0.223),Color("602444"))
		"feast","sunrise_roast": m.pot(UP*0.051,Vector3(0.273,0.015,0.232),SEAR)
	var liquid_end:=m.timber._verts.size()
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
	var finish:=Glaze.Finish.ROASTED if dish in ["fish_pie","dune_cake","omelet"] else Glaze.Finish.FRESH
	_plates[dish]=Glaze.bake(m,ceramic_end,liquid_end,finish)
	return _plates[dish]

static func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3((x+z)*0.70710678,y,(z-x)*0.70710678)

static func _ring(a: float, r: float, y: float) -> Vector3:
	return _p(cos(a)*r,y,sin(a)*r)

static func _disc(m: Batch,y: float,top: float,r1: float,r2: float,color: Color) -> void:
	m.tube(UP*y,UP*top,r1,r2,color,24)

static func _ceramic(m: Batch,bowl: bool) -> void:
	var rim := 0.144 if bowl else 0.066
	var base := 0.177 if bowl else 0.252
	# Wheel-thrown foot, flared belly, turned lip and an inlaid gold edge.
	m.timber.loft([[0.0,.149,.149,0,0],[.008,.165,.165,0,0],[.02,.164,.164,0,0],
		[.03,base,base,0,0]],JADE.darkened(.22),24)
	_disc(m,.030,.040,base,base+.006,PORCELAIN)
	for i: int in 24:
		var a := i*TAU/24
		var b := (i+1)*TAU/24
		var lip_a := _ring(a,0.34,rim)
		var lip_b := _ring(b,0.34,rim)
		var r:=.274 if bowl else .295
		var h:=lerpf(.03,rim,.35)
		m.timber.quad(_ring(a,base,.03),_ring(a,r,h),_ring(b,r,h),_ring(b,base,.03),JADE.darkened(.18))
		m.timber.quad(_ring(a,r,h),lip_a,lip_b,_ring(b,r,h),JADE)
		m.timber.quad(_ring(a,base+.006,.04),_ring(b,base+.006,.04),_ring(b,.306,rim),_ring(a,.306,rim),PORCELAIN)
		m.timber.quad(_ring(a,.306,rim),_ring(b,.306,rim),_ring(b,.312,rim+.003),_ring(a,.312,rim+.003),GOLD)
		m.timber.quad(_ring(a,.312,rim+.003),_ring(b,.312,rim+.003),_ring(b,.333,rim+.006),_ring(a,.333,rim+.006),JADE.lightened(.10) if i%2 else JADE)
		m.timber.quad(lip_a,_ring(a,.333,rim+.006),_ring(b,.333,rim+.006),lip_b,GOLD)
		if i%3==1:
			m.timber.quad(_ring(a,.323,rim+.007),_ring(a+.13,.332,rim+.007),_ring(b,.323,rim+.007),_ring(a+.13,.314,rim+.007),GOLD)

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

static func _stock(m: Batch,chowder: bool) -> void:
	var stock := Color("f4bf71") if chowder else Color("ad3a18")
	_disc(m,.096,.124,.232,.277,stock)
	# A darker meniscus climbs the inside of the bowl. Small oil lenses
	# break the reflection without particles or another transparent surface.
	for i: int in 24:
		var a:=i*TAU/24
		var b:=(i+1)*TAU/24
		m.timber.quad(_ring(a,.275,.124),_ring(b,.275,.124),_ring(b,.29,.132),_ring(a,.29,.132),stock.darkened(.2))
	for i: int in 12:
		var a:=i*2.4
		var radius:=.054+.207*fposmod(i*.618+.35,1.)
		var p:=_ring(a,radius,.1249)
		var size:=.008+.005*(i%4)
		var tint:=stock.lightened(.26) if chowder else Color("e28126")
		m.pot(p,Vector3(size,.002,size*.79),tint,5)

static func _broth(m: Batch,chowder: bool) -> void:
	for i: int in 9:
		var a:=i*2.4
		var p:=_ring(a,.064+i*.018,.131+.003*sin(i*3.2))
		if chowder and i%2:
			m.timber.ell(p,Vector3(.046,.021,.061),Color("e97559"),Vector3(.1,a,.13),7)
			for k: int in [-1,0,1]:
				var d:=_ring(-a,.028,0)
				var mid:=p+UP*.019+_ring(-a+PI*.5,k*.021,0)
				m.timber.tube([mid-d-UP*.004,mid+UP*.002,mid+d-UP*.004],[.002,.004,.002],BONE,4)
		else:
			var normal:=(_ring(a,.28,1)).normalized()
			var size:=.046+.004*(i%3)
			var top:=p+normal*.018
			m.tube(p-normal*.022,top,size,size*.91,ROOT if i%2 else Color("d8591c"),9)
			m.tube(top,top+normal*.002,size*.69,size*.69,HONEY,8)
			m.tube(top+normal*.002,top+normal*.003,size*.33,size*.33,Color("f7bb45"),6)
			_leaf(m,p+UP*.009,a+1.31,.048)
	_sprig(m,_p(-.056,.159,.019),2.4)
	_sprig(m,_p(.113,.137,.139),5.4)
	for i: int in 13:
		var a:=i*2.33
		m.box(_ring(a,.206+.034*sin(float(i)),.13),Vector3(.013,.006,.037),LEAF if i%2 else HERB,UP*a)
		m.pot(_ring(a+.53,.254,.125),Vector3(.013,.005,.007),BONE,5)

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
	# Score the pastry trout and brown the tips of the crimped edge.
	for i: int in [-1,0,1]:
		var x:=i*.024
		m.timber.tube([_p(x-.005,.199,-.034),_p(x+.009,.207,0),_p(x-.005,.199,.034)],[.002,.004,.002],CRUST,4)
	for i: int in 16:
		var a:=i*TAU/16
		m.timber.ell(_ring(a,.226,.154),Vector3(.014,.004,.025),Color("b45322"),UP*(PI*.25-a),5)

static func _fold(m: Batch) -> void:
	m.timber.ell(_p(0,0.082,0.01),Vector3(0.25,0.056,0.137),HONEY,UP*1.04)
	for i: int in 5:
		m.pot(_p(0.077*i-0.134,0.111,0.132-0.016*i),Vector3(0.039,0.019,0.032),HERB if i%2 else LEAF,6)
	m.timber.ell(_p(0,0.131,-0.022),Vector3(0.252,0.058,0.147),Color("ffd952"),Vector3(0.2,1.04,0.04))
	for i: int in 6:
		m.box(_ring(i*2.41,i*0.018,0.187),Vector3(0.037,0.011,0.014),HERB if i%2 else CRUST,UP*i)
	for i: int in 18:
		var p:=Vector3(.135*cos(i*2.39),0,.077*sin(i*2.39))
		var h:=.058*sqrt(1.0-p.x*p.x/.0635-p.z*p.z/.0216)
		m.timber.ell(_p(0,.131,-.022)+Basis.from_euler(Vector3(.2,1.04,.04))*(p+UP*h),Vector3(.013,.004,.008),Color("d68427") if i%2 else Color("f6b435"),Vector3(.12,i,.13),5)
	_sprig(m,_p(0.077,0.165,-0.028),5.3)

static func _carrots(m: Batch) -> void:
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

static func _sponge(m: Batch, h: float, top: float, radius: float, coat: Color, cut: Color) -> void:
	# The fork has taken one slice. Keep both cut faces visible from the table.
	var a0:=2.0
	var a1:=TAU+1.14
	for i: int in 22:
		var a:=lerpf(a0,a1,i/22.)
		var b:=lerpf(a0,a1,(i+1)/22.)
		var p:=_ring(a,radius,h)
		var q:=_ring(b,radius,h)
		var lift:=UP*(top-h)
		m.timber.quad(p,p+lift,q+lift,q,coat)
		m.timber.tri(UP*top,q+lift,p+lift,coat)
	for side: int in [-1,1]:
		var axis:=a0 if side<0 else a1
		var p:=_ring(axis,radius,h)
		var q:=_ring(axis,radius,top)
		if side<0: m.timber.quad(UP*h,p,q,UP*top,cut)
		else: m.timber.quad(UP*h,UP*top,q,p,cut)

static func _cake(m: Batch) -> void:
	_sponge(m,.041,.106,.20,Color("b75222"),Color("eaa64f"))
	_sponge(m,.106,.121,.203,SHERRY,JAM)
	_sponge(m,.121,.172,.197,Color("ce6e30"),Color("f7bb66"))
	_sponge(m,.172,.189,.204,BONE,Color("ffe9bd"))
	for i: int in 8:
		var a:=2.15+i*.72
		m.pot(_ring(a,.164,.19),Vector3(.029,.02,.031),JAM if i%3==0 else GOLD,6)
		var l:=.012+.011*(i%3)
		m.pot(_ring(a,.197,.177-l*.34),Vector3(.015,l,.017),BONE,6)
	# Air pockets interrupt the cut edge. A few crumbs fall onto the plate.
	for i: int in 18:
		var a:=1.14 if i%2 else 2.0
		var height:=.056+fposmod(i*.072,.101)
		if height>.101 and height<.127:height=.136
		m.pot(_ring(a,.036+fposmod(i*.043,.148),height),Vector3.ONE*(.003+i%3*.0017),Color("b5622d"),5)
	for i: int in 9:
		m.box(_ring(1.46+.23*cos(i*2.4),.11+i*.017,.047),Vector3(.013,.011,.014),HONEY if i%3 else JAM,UP*i)
	_berries(m,_p(-.017,.201,-.041))

static func _fillet(m: Batch) -> void:
	for i: int in range(-2,3):
		var p := _p(0.085*i,0.077,0.005*i*i)
		var w := 0.141-0.023*absf(i)-0.013*i
		m.timber.ell(p,Vector3(0.069,0.045,w),Color("6e5367"),UP*1.05,7)
		m.timber.ell(p+UP*0.036,Vector3(0.058,0.045,w),Color("fc795d"),UP*1.05,8)
		# Two curved seams of white fat on the exposed trout.
		var grain:=Basis(Vector3.UP,1.05)
		for side: int in [-1,1]:
			var x:=.021*side
			var arc: Array[Vector3]=[]
			for j: int in range(-2,3):
				var offset:=x+.012*(1-absf(j)*.5)
				var z:=w*j*.39
				var rise:=.045*sqrt(maxf(0,1.0-pow(offset/.058,2)-pow(z/w,2)))
				arc.append(p+grain*Vector3(offset,.036+rise,z))
			m.timber.tube(arc,[.002,.004,.005,.004,.002],BONE,4)
	_berries(m,_p(-0.112,0.081,-0.164))
	_sprig(m,_p(0.085,0.122,0.059),0.5)

static func _roast(m: Batch,sunrise: bool) -> void:
	for i: int in 8:
		var a := i*TAU/8
		var p := _ring(a,0.209,0.082)
		m.tube(p-UP*0.024,p+UP*0.018,0.052,0.044,ROOT if i%2 else GOLD,7)
	if sunrise:
		for i: int in range(-2,3):
			var p := _p(i*0.073,0.137,-0.017)
			# Dark seared cap around the cut face of the roast.
			var angle:=Vector3(0,.74,-.28)
			var meat:=Basis.from_euler(angle)
			m.timber.ell(p,Vector3(.052,.100,.16),Color("853622"),angle,8)
			m.timber.ell(p+meat*Vector3(.023,0,0),Vector3(.036,.081,.137),Color("d67253"),angle,8)
			m.timber.tube([p+meat*Vector3(0,.081,-.087),p+meat*Vector3(0,.099,0),p+meat*Vector3(0,.081,.087)],[.003,.011,.004],HONEY,6)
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
