extends Node3D
## The upper shelf and pull-out ice drawer share one carved cedar frame.
## This is an inspection view of the cedar chest, with no collision or trade.
const State = preload("res://core/state.gd")
const Pantry = preload("res://craft/pantry.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const Meals = preload("res://pilgrimage3d/kitchen_dishes.gd")
const Stock = preload("res://craft/stock.gd")
const UP := Vector3.UP
const OAK := Color("984a29")
const WALNUT := Color("4e2c26")
const CEDAR := Color("ce8450")
const GOLD := Color("f4bd5f")
const BRASS := Color("ad632a")
const SLATE := Color("1e4653")
const CERAMIC := Color("daecdf")
const MINT := Color("78eddb")
const ICE := Color("85cbe8")
const SEAL := Color("92394e")
const INK := Color("1c1525")
const ROW := 0.595
const SLOT := 0.565
var focus := Vector2(-5,1)
static var _cache: Dictionary[String,ArrayMesh] = {}
var _items: Array[MeshInstance3D]=[]
var _drawer: Node3D
var _flies: MultiMeshInstance3D
var _buzz_at: Array[Vector3]=[]
var _emission := -1
var _elapsed := 0.0
var _clock := -1
var _subject := 0
var _quiet := false

func _init() -> void:
	name = "CedarLarder"
	rotation.y = PI/4
	position = Vector3(focus.x,0,focus.y)
	hide()

static func _casework() -> void:
	if _cache.has("case"): return
	var m := Batch.new()
	# Backboard and a curved crown with a drop of amber.
	m.box(Vector3(0,1.08,-0.295),Vector3(1.93,1.89,0.091),WALNUT)
	for i: int in range(-6,7):
		var h := 0.21*(1.0-pow(i/6.0,2))
		var v := Vector3(i*0.145,2.0+h,-0.231)
		m.box(v-UP*0.412,Vector3(0.137,0.861,0.058),OAK if i%2 else Color("894029"))
		m.box(v,Vector3(0.146,0.071,0.143),BRASS)
		m.box(v+UP*0.041,Vector3(0.148,0.023,0.154),GOLD)
	m.box(Vector3(0,1.93,-0.156),Vector3(0.219,0.219,0.072),GOLD,Vector3(0,0,PI/4))
	m.box(Vector3(0,1.93,-0.11),Vector3(0.161,0.161,0.025),SLATE,Vector3(0,0,PI/4))
	m.glow(Vector3(0,1.93,-0.091),Vector3(0.034,0.093,0.023),MINT)
	for k: float in [-1,1]:
		for z: float in [-0.23,0.35]:
			var p := Vector3(0.919*k,0,z)
			m.tube(p,p+UP*1.157,0.08,0.063,WALNUT)
			m.tube(p+UP*0.042,p+UP*0.132,0.086,0.086,BRASS)
			m.tube(p+UP*0.113,p+UP*0.151,0.088,0.088,GOLD)
		m.box(Vector3(0.923*k,0.918,0.041),Vector3(0.108,1.61,0.66),OAK)
		m.tube(Vector3(0.923*k,1.12,0.335),Vector3(0.923*k,1.79,0.335),0.06,0.035,CEDAR,8)
		m.pot(Vector3(0.923*k,1.78,0.335),Vector3.ONE*0.072,GOLD,8)
		for y: float in [0.274,1.038,1.266,1.701]:
			m.box(Vector3(k*0.923,y,0.04),Vector3(0.125,0.052,0.718),BRASS)
			m.pot(Vector3(k*0.923,y,0.407),Vector3.ONE*0.022,GOLD,6)
		# Rosemary, thyme and waxed ties hang from iron pegs.
		for i: int in 3:
			var a := Vector3(k*(0.398+0.18*i),1.944-i*0.026,-0.112)
			m.tube(a,a-UP*0.131,0.009,0.009,GOLD,5)
			for x: int in [-1,0,1]:
				var end := a+Vector3(x*0.053,-0.226-0.025*(i+x),0.025*i)
				m.tube(a-UP*0.109,end,0.009,0.016,Color("6b8c38"),5)
				m.timber.ell(end,Vector3(0.034,0.091,0.027),Color("7ca541") if (i+x)%2 else Color("56854b"),Vector3(-0.26,0,x*0.4),6)
			m.tube(a-UP*0.13,a-UP*0.159,0.032,0.036,SEAL,7)
	m.box(Vector3(0,1.08,0.044),Vector3(1.96,0.134,0.704),OAK)
	m.box(Vector3(0,1.096,0.407),Vector3(1.947,0.024,0.028),GOLD)
	m.box(Vector3(0,0.632,-0.198),Vector3(1.776,0.788,0.073),SLATE)
	m.box(Vector3(0,0.213,0.08),Vector3(1.947,0.138,0.746),WALNUT)
	for i: int in [-1,0,1]:
		var p := Vector3(i*ROW,1.153,0.068)
		m.box(p,Vector3(SLOT,0.012,0.583),Color("c49261"))
		m.box(p,Vector3(SLOT-0.017,0.019,0.564),Color("964641"))
		m.box(p+Vector3(0,-0.144,0.349),Vector3(0.145,0.111,0.037),BRASS)
		m.box(p+Vector3(0,-0.144,0.375),Vector3(0.105,0.076,0.012),GOLD)
		for notch: int in i+2:
			m.box(p+Vector3((notch-(i+1)*0.5)*0.029,-0.144,0.384),Vector3(0.011,0.041,0.009),WALNUT)
	var frame := m.bake(true)
	_cache["case"] = frame[0]
	_cache["spark"] = frame[1]
	m = Batch.new()
	m.box(Vector3(0,0.388,0.69),Vector3(1.83,0.247,0.95),SLATE)
	m.box(Vector3(0,0.382,1.142),Vector3(1.864,0.314,0.135),WALNUT)
	for y: float in [0.256,0.516]:
		m.box(Vector3(0,y,1.212),Vector3(1.873,0.039,0.03),GOLD)
	for x: float in [-0.14,0.14]:
		m.tube(Vector3(x,0.374,1.202),Vector3(x,0.388,1.301),0.039,0.033,BRASS,7)
	m.tube(Vector3(-0.171,0.39,1.299),Vector3(0.171,0.39,1.299),0.033,0.033,GOLD)
	for i: int in [-1,0,1]:
		var at := Vector3(i*ROW,0.516,0.773)
		m.box(at,Vector3(SLOT,0.027,0.604),ICE)
		m.box(at+UP*0.016,Vector3(SLOT-0.056,0.017,0.56),Color("427b8f"))
		for j in 6:
			var p := at+Vector3((j%3-1)*0.186,0.062,-0.303 if j<3 else 0.297)
			m.box(p,Vector3(0.17,0.127,0.114),CERAMIC if j%2 else ICE,Vector3(0.18*j,j*0.13,-0.087*j))
			m.glow(p+UP*0.063,Vector3(0.085,0.024,0.068),MINT)
	for i: int in [-1,1]:
		m.box(Vector3(i*0.91,0.462,0.731),Vector3(0.071,0.179,0.778),BRASS)
		m.glow(Vector3(i*0.91,0.558,0.731),Vector3(0.064,0.019,0.778),ICE)
	var frost := m.bake(true)
	_cache["ice"] = frost[0]
	_cache["cold_glow"] = frost[1]

static func _prepared(id: String) -> ArrayMesh:
	if id in Meals.KINDS: return Meals.make(id)
	if _cache.has(id): return _cache[id]
	var m := Batch.new()
	if id=="fly":
		m.pot(Vector3.ZERO,Vector3(0.012,0.012,0.024),INK,6)
		for k: int in [-1,1]:
			m.pot(Vector3(k*0.018,0.011,0),Vector3(0.014,0.005,0.018),CERAMIC,5)
	elif id in ["sealed","ale","ember_cordial","tonic"]:
		var tint := {"sealed":GLAZE,"ale":BRASS,"ember_cordial":SEAL,"tonic":Color("739945")}[id] as Color
		m.tube(UP*0.016,UP*0.251,0.151,0.176,tint,12)
		m.tube(UP*0.251,UP*0.323,0.177,0.096,tint,12)
		m.tube(UP*0.32,UP*0.375,0.103,0.114,GOLD,12)
		m.tube(UP*0.368,UP*0.415,0.09,0.09,WOOD,9)
		m.tube(UP*0.117,UP*0.191,0.169,0.175,CERAMIC,12)
		m.pot(Vector3(0,0.156,0.168),Vector3(0.057,0.056,0.017),SEAL,7)
	else:
		m.tube(UP*0.014,UP*0.092,0.246,0.31,GLAZE,14)
		m.tube(UP*0.092,UP*0.111,0.314,0.314,CERAMIC,14)
		m.tube(UP*0.112,UP*0.117,0.293,0.295,WOOD,14)
		for i: int in [-1,0,1]:
			var p := Vector3(i*0.121,0.18,abs(i)*0.073-0.046)
			match id:
				"apple","berry","egg","trail_mix":
					var color := CERAMIC if id=="egg" else Color("b32658") if id=="berry" else Color("ca3726") if id=="apple" else CEDAR
					m.pot(p,Vector3(0.091,0.119 if id=="egg" else 0.093,0.089),color,8)
					if id=="apple":
						m.tube(p+UP*0.068,p+UP*0.136,0.016,0.01,WOOD,5)
						m.pot(p+Vector3(0.038,0.111,0),Vector3(0.054,0.018,0.028),Color("719c3c"),6)
				"carrot":
					m.tube(p+Vector3(0,0,-0.16),p+Vector3(0.017,0,0.155),0.061,0.021,Color("eb6c23"),7)
					m.pot(p+Vector3(0,0.03,-0.176),Vector3(0.064,0.036,0.06),Color("75b75c"),7)
				"fish","camp_fish":
					if i!=0: continue
					m.pot(p,Vector3(0.217,0.081,0.102),ICE if id=="fish" else CEDAR)
					m.tube(p+Vector3(-0.171,0,0),p+Vector3(-0.264,0,0),0.027,0.079,SLATE,5)
					m.pot(p+Vector3(0.13,0.057,0.042),Vector3.ONE*0.023,INK,6)
				"herb":
					m.timber.ell(p,Vector3(0.061,0.038,0.178),Color("5d993f"),Vector3(0.21,i*0.3,0.0),6)
				"spoiled":
					m.pot(p,Vector3(0.117,0.081,0.124),Color("48532e"),7)
					m.pot(p+UP*0.071,Vector3(0.071,0.037,0.078),Color("a3a877"),7)
				_:
					m.pot(p,Vector3(0.076,0.065,0.126),Color("bd5031"),8)
					m.tube(p+Vector3(-0.053,0.042,0),p+Vector3(0.043,0.062,0),0.012,0.014,CERAMIC,5)
	_cache[id] = m.timber.finish()
	return _cache[id]

const GLAZE := Color("327d79")
const WOOD := Color("67412e")

func _mesh(parent: Node3D, label: String, mesh: Mesh) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.name = label
	prop.mesh = mesh
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(prop)
	return prop

func _build() -> void:
	_drawer = Node3D.new()
	_flies = MultiMeshInstance3D.new()
	_casework()
	_mesh(self,"Cedar",_cache.case)
	_mesh(self,"Amber",_cache.spark)
	add_child(_drawer)
	_mesh(_drawer,"Icebox",_cache.ice)
	_mesh(_drawer,"Frost",_cache.cold_glow)
	for i in 6:
		var item := _mesh(self if i<3 else _drawer,"Lot%d"%i,null)
		item.scale = Vector3.ONE*0.79
		item.position = Vector3((i%3-1)*ROW,1.164 if i<3 else 0.542,0.078 if i<3 else 0.76)
		item.hide()
		_items.append(item)
	_flies.multimesh = MultiMesh.new()
	_flies.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_flies.multimesh.mesh = _prepared("fly")
	_flies.multimesh.instance_count = 18
	_flies.multimesh.visible_instance_count=0
	_flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flies)

func _stock(s: State) -> void:
	var store := Pantry.data(s)
	for item: MeshInstance3D in _items: item.hide()
	_buzz_at.clear()
	var slots := {"shelf":0,"cold":3}
	for lot: Dictionary in store.get("lots",[]):
		var index: int = slots[lot.where]
		var item := _items[index]
		slots[lot.where]+=1
		var dish := Stock.base(lot.id)
		if Pantry.spoiled(s,lot):
			dish = "spoiled"
			_buzz_at.append(item.position)
		elif lot.until==0:
			dish = "sealed"
		item.mesh = _prepared(dish)
		item.rotation.y = -PI/4 if dish in Meals.KINDS else 0.0
		item.show()
	_flies.multimesh.visible_instance_count = _buzz_at.size()*3
	_emission=Pantry.serial(s)
	_subject=s.get_instance_id()
	_clock=-1

func sync(s: State,opened: bool,dt: float,reduced: bool) -> void:
	if not opened or not Pantry.available(s):
		hide()
		return
	if _items.is_empty(): _build()
	if not visible:
		_elapsed=0
		_emission=-1
	show()
	if _subject!=s.get_instance_id() or _emission!=Pantry.serial(s): _stock(s)
	if not reduced: _elapsed+=clampf(dt,0,0.1)
	_drawer.position.z=0.0 if reduced else -0.42*(1.0-smoothstep(0.0,0.39,_elapsed))
	var tick := 0 if reduced else floori(_elapsed*24)
	if _clock==tick and _quiet==reduced: return
	_clock=tick
	_quiet=reduced
	var t := tick/24.0
	for i in _buzz_at.size()*3:
		var p := _buzz_at[i/3]
		if p.y<1.0: p.z+=_drawer.position.z
		var a := t*(2.7+0.3*(i%3))+i*2.09
		p += Vector3(0.139*sin(a),0.338+0.047*cos(a*1.82),0.092*cos(a))
		_flies.multimesh.set_instance_transform(i,Transform3D(Basis(UP,a),p))
