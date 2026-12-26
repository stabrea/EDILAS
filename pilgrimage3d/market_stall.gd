extends Node3D
## The shopkeeper, stock and order book share one clock. Only the visible
## lots change after a purchase. Rigid shop fittings are shared across visits.
const Lane=preload("res://community/northgate.gd")
const Signs=preload("res://pilgrimage3d/shop_signs.gd")
const State=preload("res://core/state.gd")
const Batch=preload("res://pilgrimage3d/prop_batch.gd")
const OAK:=Color("9b5835")
const DARK:=Color("512f29")
const PINE:=Color("d59255")
const BRASS:=Color("d7a74f")
const LINEN:=Color("ffdfa1")
static var meshes:Dictionary={}
var index:=-1
var lots:Array[MeshInstance3D]=[]
var shutter:MeshInstance3D
var porch_lamp:MeshInstance3D
var _snapshot:=Vector3i(-1,-1,-1)

static func make(anchor:Dictionary,s:State)->Node3D:
	var stall:=new()
	stall.name="MarketStall"
	if s.flags.get("northgate_life",false)!=true:return stall
	stall.index=Lane.merchant(anchor.id)
	if stall.index<0:
		var neighbor:=Lane.resident(anchor.id)
		if neighbor>=0:
			stall._surface("WindowBox",_planter(neighbor))
			if neighbor==0:
				stall._street("Lantern Walk",Vector2i(-11,-23)-anchor.p)
				# The same brass lamp carried home by Mina hangs from the beam.
				stall.porch_lamp=stall._surface("MinaLamp",preload("res://pilgrimage3d/job_tools.gd").mesh("lantern"))
				stall.porch_lamp.position=Vector3(.615,2.037,2.615)
				stall.sync(s)
			stall._plate(Lane.NEIGHBORS[neighbor][0],Vector3(-1,.84,1.72))
		return stall
	var i:int=stall.index
	stall.position=Vector3(Lane.COUNTER.x,0,Lane.COUNTER.y)
	stall._surface("Counter",_frame(i))
	if i in [0,5]:
		stall._street("Market Street" if i==0 else "Foundry Row",Vector2i(3,1))
	stall._plate(Lane.TRADERS[i][0],Vector3(0,.56,.441))
	stall.shutter=stall._surface("Shutter",_shutter())
	for j in 3:
		var lot:MeshInstance3D=stall._surface("Lot"+str(j+1),_goods(Lane.TRADERS[i][2]))
		lot.position=Vector3((j-1)*.248,.875,.17)
		stall.lots.append(lot)
	stall.sync(s)
	return stall

func _street(road:String,offset:Vector2i)->void:
	var plate:=Signs.street(road)
	plate.position=Vector3(offset.x,1.256,offset.y+.089)-position
	add_child(plate)

func sync(s:State)->void:
	if index<0:
		if porch_lamp:porch_lamp.visible=Lane.Lives.lamp_home(s)
		return
	var opened:=Lane.on_shift(s,index)
	var next:=Vector3i(s.day,int(s.flags.get("shops_rev",0)),int(opened))
	if next==_snapshot:return
	_snapshot=next
	shutter.visible=not opened
	var left:=Lane.stock(s,index)
	for j in lots.size():
		lots[j].visible=opened and j<left

func _surface(label:String,mesh:ArrayMesh)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.mesh=mesh
	add_child(part)
	return part

func _plate(owner:String,point:Vector3)->void:
	var plate:=Label3D.new()
	plate.name="Nameplate"
	plate.text=owner.to_upper()
	plate.font_size=48
	plate.pixel_size=.0032
	plate.outline_size=0
	plate.modulate=LINEN
	plate.position=point
	plate.double_sided=false
	add_child(plate)

static func _frame(i:int)->ArrayMesh:
	var key:="stand_"+str(i)
	if meshes.has(key):return meshes[key]
	var m:=Batch.new()
	var dye:=Color(Lane.PALETTES[i][0])
	var edging:=Color(Lane.PALETTES[i][1])
	# Braces attach to the wall. The fabric can project past the counter
	# above head height, the uprights and planks stay in its collision tile.
	for sign_x:float in [-1,1]:
		var x:=.43*sign_x
		m.box(Vector3(x,1.07,.355),Vector3(.075,2.14,.081),DARK)
		m.box(Vector3(x,.42,-.16),Vector3(.079,.84,.08),OAK)
		m.tube(Vector3(x,1.63,.355),Vector3(x,2.26,-.41),.036,.04,OAK,6)
		for h:float in [.14,.75,1.9,2.07]:
			m.box(Vector3(x,h,.355),Vector3(.09,.053,.095),BRASS)
		m.pot(Vector3(x,2.22,.355),Vector3(.049,.075,.049),BRASS,7)
	for j in 6:
		m.box(Vector3((j-2.5)*.13,.412,.35),Vector3(.124,.685,.071),OAK.lightened(.035*(j%3)))
	m.box(Vector3(0,.56,.41),Vector3(.738,.247,.055),DARK)
	m.box(Vector3(0,.128,.388),Vector3(.79,.073,.052),DARK)
	m.box(Vector3(0,.767,.104),Vector3(.95,.094,.663),DARK)
	m.box(Vector3(0,.841,.104),Vector3(.971,.065,.672),PINE)
	m.box(Vector3(0,.745,.435),Vector3(.956,.045,.025),edging)
	# The seller stands one metre right of the stock. Carry the canvas
	# over both, bracing the unsupported side into the shop wall.
	m.box(Vector3(.53,2.07,.36),Vector3(2.23,.08,.08),DARK)
	m.tube(Vector3(1.55,1.77,-.488),Vector3(1.55,2.09,.36),.039,.036,OAK,6)
	m.box(Vector3(.53,2.32,-.49),Vector3(2.23,.095,.082),OAK)
	for j in 13:
		var x:=(j-3)*.178
		var color:=dye if j%2==0 else LINEN
		m.box(Vector3(x,2.215,-.018),Vector3(.178,.037,1.12),color,Vector3(.239,0,0))
		m.box(Vector3(x,2.032,.523),Vector3(.178,.112,.029),color)
		m.pot(Vector3(x,1.978,.523),Vector3(.089,.063,.014),color,8)
		m.box(Vector3(x,2.054,.541),Vector3(.178,.016,.011),edging)
	meshes[key]=m.timber.finish()
	return meshes[key]

static func _shutter()->ArrayMesh:
	if not meshes.has("shutter"):
		var m:=Batch.new()
		for j in 7:
			m.box(Vector3(0,.945+.157*j,.351),Vector3(.784,.15,.035),OAK.darkened(.06*(j%3)))
		m.box(Vector3(0,1.43,.389),Vector3(.07,1.226,.042),DARK,Vector3(0,0,.57))
		m.box(Vector3(0,.943,.397),Vector3(.088,.14,.051),BRASS)
		meshes.shutter=m.timber.finish()
	return meshes.shutter

static func _goods(item:String)->ArrayMesh:
	if meshes.has(item):return meshes[item]
	var m:=Batch.new()
	match item:
		"seed":
			m.tube(Vector3.ZERO,Vector3.UP*.174,.079,.106,Color("b08048"))
			m.tube(Vector3.UP*.174,Vector3.UP*.205,.112,.113,LINEN)
			for j in 7:
				var a:=float(j)*TAU/7
				m.pot(Vector3(cos(a)*.06,.203,sin(a)*.06),Vector3(.026,.022,.021),BRASS,6)
			m.pot(Vector3(0,.207,0),Vector3(.049,.031,.048),PINE,6)
		"cloth","poultice":
			var fabric:=Color("9a5687") if item=="cloth" else LINEN
			for j in 3:
				m.box(Vector3(0,.038+j*.071,0),Vector3(.21,.069,.278),fabric.darkened(.09*j))
			m.box(Vector3(0,.109,0),Vector3(.05,.218,.289),BRASS if item=="cloth" else Color("973c3c"))
		"stew":
			m.tube(Vector3.ZERO,Vector3.UP*.118,.068,.119,Color("8c4533"))
			m.tube(Vector3.UP*.104,Vector3.UP*.117,.109,.11,Color("e27f2c"))
			m.pot(Vector3(.04,.119,0),Vector3(.032,.019,.04),Color("99b643"),7)
			m.tube(Vector3(-.063,.1,0),Vector3(-.098,.23,-.141),.013,.01,PINE,6)
		"fish":
			m.pot(Vector3(0,.073,.026),Vector3(.094,.07,.165),Color("77b4b1"))
			m.tube(Vector3(0,.085,-.073),Vector3(0,.176,-.206),.025,.075,Color("3c6683"),5)
			for x:float in [-.045,.045]:
				m.pot(Vector3(x,.101,.155),Vector3.ONE*.017,DARK,6)
		"ore","stone":
			m.pot(Vector3(0,.088,0),Vector3(.114,.111,.138),Color("86787c"),6)
			if item=="ore":
				m.pot(Vector3(.034,.147,.062),Vector3(.061,.064,.065),Color("d98150"),5)
		"iron":
			for h:float in [.044,.13]:
				m.box(Vector3(0,h,0),Vector3(.2,.084,.28),Color("7791ad"))
				m.box(Vector3(0,h+.032,.139),Vector3(.2,.011,.009),Color("dcecf9"))
		"egg":
			m.tube(Vector3.ZERO,Vector3.UP*.063,.064,.108,PINE)
			m.pot(Vector3(0,.126,0),Vector3(.081,.116,.081),Color("ffedcc"))
		"herb":
			m.tube(Vector3.ZERO,Vector3.UP*.132,.072,.104,Color("b95938"))
			for j in 5:
				var p:=Vector3(cos(j*1.26)*.093,.29+.053*(j%2),sin(j*1.26)*.093)
				m.tube(Vector3.UP*.112,p,.016,.009,Color("456b3e"),5)
				m.pot(p,Vector3(.032,.071,.034),Color("81ab47"),6)
	meshes[item]=m.timber.finish()
	return meshes[item]

static func _planter(i:int)->ArrayMesh:
	var key:="flowers_"+str(i)
	if meshes.has(key):return meshes[key]
	var m:=Batch.new()
	var dye:=Color(Lane.PALETTES[i][1])
	# The doorway remains passable beneath a small shingled porch roof.
	for side:float in [-.68,.68]:
		m.tube(Vector3(side,1.72,1.45),Vector3(side,2.09,2.58),.043,.037,OAK,6)
		m.box(Vector3(side,2.207,2.005),Vector3(.083,.085,1.33),DARK,Vector3(.206,0,0))
	m.box(Vector3(0,2.08,2.611),Vector3(1.58,.102,.082),OAK)
	for row in 4:
		for col in 5:
			var shade:=Color("5b4841").lightened(.044*posmod(col+row*2+i,3))
			m.box(Vector3((col-2)*.34,2.39-.069*row,1.514+.327*row),Vector3(.339,.059,.365),shade,Vector3(.262,0,0))
	m.box(Vector3(-1,.842,1.58),Vector3(.8,.242,.249),DARK)
	m.box(Vector3(-1,.98,1.58),Vector3(.86,.064,.27),PINE)
	for j in 6:
		var flower:=Vector3(-1.32+.125*j,1.138+.077*(j%2),1.61)
		m.tube(flower-Vector3.UP*.21,flower,.018,.012,Color("498048"),5)
		m.pot(flower,Vector3(.072,.069,.065),dye,7)
	meshes[key]=m.timber.finish()
	return meshes[key]
