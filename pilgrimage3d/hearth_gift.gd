extends Node3D
## A single still life in the bare corner beside the runner and the mug.
## All coordinates are relative to the farmhouse tabletop, not the floor.
const State = preload("res://core/state.gd")
const Family = preload("res://community/household.gd")
const Story = preload("res://community/hearth_evenings.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const GOLD := Color("ffd27a")
const CREAM := Color("fff1d0")
const JADE := Color("207d7a")
const RED := Color("c3393e")
const LEAF := Color("8cdb63")
const INK := Color("24304a")
const WOOD := Color("bf6136")
var _piece := MeshInstance3D.new()
var _partner := ""
var _choice := ""
var _kept := ""
var _ritual := ""
var _letter := false
var _light := ""

func _init() -> void:
	position=Vector3(2.369,.780,.199)
	visible=false
	add_child(_piece)

func sync(s: State,_reduced: bool,_dt: float) -> void:
	if s.mode!="room" or s.place!="home" or not s.flags.has(Story.KEY):
		visible=false
		return
	var spouse:=Family.partner(s)
	if spouse not in Story.STORIES:
		visible=false
		return
	var r:=Story._read(s,spouse)
	visible=r.first>0
	if not visible:return
	var letter: bool=r.first<s.day and r.kept==""
	var path:String=Story.Light.read(s,r).get("path","") if s.flags.has(Story.Light.KEY) else ""
	if _light==path and _partner==spouse and _kept==r.kept and _choice==r.choice and _ritual==r.ritual and _letter==letter:
		return
	_light=path
	_partner=spouse
	_kept=r.kept
	_choice=r.choice
	_ritual=r.ritual
	_letter=letter
	var m:=Batch.new()
	m.box(Vector3(0,.008,0),Vector3(.292,.016,.362),INK)
	m.box(Vector3(0,.018,0),Vector3(.28,.004,.35),GOLD)
	m.box(Vector3(0,.022,0),Vector3(.27,.004,.34),Color("4c2341") if _choice=="kiss" else JADE)
	match spouse:
		"lily": _bloom(m)
		"marcus": _key(m)
		"elena": _tea(m)
		"wanderer": _map(m)
	if _letter or _kept=="shared":
		_note(m)
	elif _kept=="own":
		# The memento stays here. Inlay a little house on the velvet.
		m.box(Vector3(0,.027,.115),Vector3(.076,.006,.056),GOLD)
		m.timber.tri(Vector3(-.056,.03,.087),Vector3(.056,.03,.087),Vector3(0,.03,.05),RED)
		m.box(Vector3(0,.031,.131),Vector3(.021,.004,.027),INK)
	if _ritual!="":
		# Interlocked bands for the pair, three gold place settings for supper.
		if _ritual=="together":
			for x:float in [-.016,.016]:
				_ring(m,Vector3(x,.028,.184),.022,.005,GOLD)
		else:
			for x:float in [-.072,0.,.072]:
				m.pot(Vector3(x,.016,.181),Vector3(.017,.012,.004),GOLD,8)
	if _light!="":
		# A pair of small lights on the frame, facing in or out.
		for side:float in [-1.,1.]:
			var x:=side*.121
			var p:=Vector3(x,.024,.119)
			m.tube(p,p+Vector3.UP*.099,.022,.018,JADE if _light=="road" else RED,8)
			m.pot(p+Vector3.UP*.114,Vector3(.016,.031,.016),GOLD,8)
			m.tube(p+Vector3.UP*.085,p+Vector3.UP*.093,.022,.022,CREAM,8)
	_piece.mesh=m.timber.finish()

func _ring(m:Batch,center:Vector3,r:float,width:float,tint:Color)->void:
	var points: Array=[]
	for i in 17:
		var a:=TAU*i/16.0
		points.append(center+Vector3(cos(a),sin(a),0)*r)
	m.timber.tube(points,[width],tint,8)

func _note(m:Batch)->void:
	m.box(Vector3(0,.028,.109),Vector3(.221,.008,.108),CREAM)
	for side:float in [-1.,1.]:
		m.tube(Vector3(.108*side,.033,.056),Vector3(0,.033,.116),.003,.003,WOOD,5)
	m.tube(Vector3(0,.033,.116),Vector3(0,.041,.116),.021,.018,RED)
	if _kept=="shared":
		m.pot(Vector3(0,.042,.116),Vector3(.009,.003,.009),GOLD,6)

func _bloom(m:Batch)->void:
	var p:=Vector3(0,.024,-.057)
	m.tube(p,p+Vector3.UP*.121,.058,.084,WOOD,12)
	m.tube(p+Vector3.UP*.094,p+Vector3.UP*.129,.094,.094,Color("ed915f"),12)
	m.tube(p+Vector3.UP*.121,p+Vector3.UP*.131,.075,.075,Color("4c302b"))
	m.timber.tube([p+Vector3.UP*.129,p+Vector3(-.024,.24,0),p+Vector3.UP*.341],[.012,.009,.006],JADE)
	for side:float in [-1.,1.]:
		m.timber.ell(p+Vector3(side*.055-.017,.222,.005),Vector3(.067,.013,.031),LEAF,Vector3(0,.2,.56*side))
	var center:=p+Vector3.UP*.34
	var face:=Basis(Vector3.RIGHT,.89)
	for i in 9:
		var axis:=face*Basis(Vector3.UP,i*TAU/9)
		m.timber.ell(center+axis.x*.063,Vector3(.063,.014,.033),GOLD if i%2 else Color("ffba19"),axis.get_euler(),8)
	m.pot(center+face.y*.018,Vector3.ONE*.04,Color("c5681f"))
	if _kept=="own":
		m.timber.tube([p+Vector3(.05,.13,.035),p+Vector3(.081,.196,.067),p+Vector3(.098,.18,.081)],[.008],LEAF)
	elif _kept=="shared":
		m.timber.ell(Vector3(.062,.041,.098),Vector3(.039,.007,.019),Color("ffba19"),Vector3(0,-.6,0))

func _key(m:Batch)->void:
	var iron:=_kept=="shared"
	var tint:=Color("a8c9d9") if iron else Color("eb9953")
	m.box(Vector3(0,.041,-.063),Vector3(.216,.034,.154),WOOD)
	m.box(Vector3(0,.217,-.111),Vector3(.037,.326,.035),INK)
	m.tube(Vector3(0,.368,-.119),Vector3(0,.368,.029),.012,.012,GOLD)
	m.pot(Vector3(0,.368,.029),Vector3.ONE*.018,GOLD)
	for side:float in [-1.,1.]:
		m.tube(Vector3(0,.374,0),Vector3(side*.042,.305,0),.007,.007,RED)
	_ring(m,Vector3(0,.257,0),.062,.016,tint)
	m.box(Vector3(0,.147,0),Vector3(.033,.135,.027),tint)
	for y:float in [.095,.14]:
		m.box(Vector3(.032,y,0),Vector3(.06,.026,.027),tint)
	m.box(Vector3(0,.183,0),Vector3(.054,.02,.034),INK if iron else GOLD)

func _tea(m:Batch)->void:
	var p:=Vector3(-.027,.024,-.056)
	m.tube(p,p+Vector3.UP*.021,.079,.104,CREAM,16)
	m.tube(p+Vector3.UP*.021,p+Vector3.UP*.164,.048,.086,Color("49c6bd"),16)
	m.tube(p+Vector3.UP*.156,p+Vector3.UP*.17,.088,.088,GOLD,16)
	m.tube(p+Vector3.UP*.17,p+Vector3.UP*.172,.076,.076,Color("873b21"),16)
	_ring(m,p+Vector3(.105,.103,0),.047,.012,CREAM)
	if _kept=="shared":
		for i in 9:
			var a:float=(i-4)*.28
			var start:=Vector3(.044,.039,.113)
			m.tube(start,start+Vector3(sin(a),.27,-cos(a))*.072,.004,.012,CREAM if i%2 else Color("f5c9ac"),7)
	else:
		m.timber.tube([p+Vector3.UP*.17,p+Vector3(.022,.232,0),p+Vector3(.011,.248,0)],[.006],JADE)
		for side:float in [-1.,1.]:
			m.timber.ell(p+Vector3(.018+side*.04,.237,0),Vector3(.051,.009,.024),LEAF,Vector3(0,0,side*.56))

func _map(m:Batch)->void:
	m.box(Vector3(0,.028,-.053),Vector3(.254,.008,.209),CREAM)
	m.timber.tube([Vector3(-.119,.034,.022),Vector3(-.073,.034,-.023),Vector3(-.012,.034,.02),Vector3(.085,.034,-.106)],[.007],JADE)
	var p:=Vector3(-.037,.032,-.078)
	m.box(p+Vector3.UP*.05,Vector3(.111,.1,.108),Color("f9c97e"))
	m.box(p+Vector3(0,.036,.056),Vector3(.034,.072,.008),INK)
	m.box(p+Vector3(-.036,.128,-.024),Vector3(.026,.107,.026),WOOD)
	for side:float in [-1.,1.]:
		m.box(p+Vector3(.037*side,.119,0),Vector3(.103,.018,.146),RED,Vector3(0,0,-side*.65))
	if _kept=="shared":
		m.tube(Vector3(.077,.032,-.005),Vector3(.077,.089,-.005),.024,.056,JADE)
		m.tube(Vector3(.077,.089,-.005),Vector3(.077,.092,-.005),.047,.047,Color("ff9328"))
	else:
		var root:=Vector3(.085,.05,-.079)
		m.tube(root,Vector3(.026,.038,.034),.024,.003,Color("f87320"))
		for i in 3:
			m.tube(root,root+Vector3((i-1)*.026,.038,-.041),.005,.013,LEAF)
