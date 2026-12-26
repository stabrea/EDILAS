extends RefCounted
## All distances are in metres from the palm. The sights and casting
## points face local +Z. The foregrip is also the off-hand IK target.
const Hands = preload("res://pilgrimage3d/hero_hands.gd")
const Finish = preload("res://pilgrimage3d/hero_mesh.gd")
const P := Hands.GRIP
const Z := Vector3.BACK
const Y := Vector3.UP
const X := Vector3.RIGHT
const SUPPORT := Vector3(0,.018,.225)
const WALNUT := Color("#784128")
const ASH := Color("#bc8151")
const IRON := Color("#344758")
const RIM := Color("#a7c2cd")
const INLAY := Color("#e5b156")
const FIRE := Color("#ff9960")
const SOUL := Color("#69edd5")

static func make(g:RefCounted,id:String,detailed:bool)->void:
	match id:
		"gun": _bell(g,detailed)
		"crossbow": _rail(g,detailed)
		"wand": _flint(g,detailed)
		"totem": _echo(g,detailed)
		"throwing": _knives(g,detailed)

static func _band(g:RefCounted,at:Vector3,axis:Vector3,r:float,h:float,n:int)->void:
	g.finish_type=Finish.BRASS
	g.tube([at-axis*h,at+axis*h],[r,r],INLAY,n)

static func _pistol_grip(g:RefCounted,at:Vector3,n:int)->void:
	g.finish_type=Finish.HIDE
	g.tube([at-Y*.074-Z*.017,at-Y*.048,at+Y*.034,at+Y*.065+Z*.033],
		[.021,.018,.016,.022],WALNUT,n)
	_band(g,at-Y*.068-Z*.013,Y,.023,.006,n)
	if n>6:
		for i in 5:
			var t:=at+Y*(.026-i*.016)
			g.finish_type=Finish.HIDE
			g.tube([t-Y*.004,t+Y*.004],[.018,.018],Hands.HIDE,n)

static func _bell(g:RefCounted,detail:bool)->void:
	var n:=10 if detail else 6
	_pistol_grip(g,P,n)
	var breech:=P+Y*.081
	g.finish_type=Finish.HIDE
	g.tube([breech-Z*.073,breech-Y*.021,breech-Y*.028+Z*.237],[.021,.034,.015],WALNUT,n)
	g.finish_type=Finish.IRON
	g.tube([breech-Z*.036,breech+Z*.062,breech+Z*.272,breech+Z*.338,breech+Z*.363],
		[.026,.023,.017,.026,.038],IRON,n)
	# Bell-shaped muzzle with a dark recessed end and polished lip.
	_band(g,breech+Z*.359,Z,.038,.005,n)
	g.finish_type=Finish.IRON
	g.tube([breech+Z*.363,breech+Z*.365],[.027,.027],Color("#131520"),n)
	for z:float in [.04,.211,.289]:_band(g,breech+Z*z,Z,.025 if z<.1 else .021,.006,n)
	g.tube([P+Y*.046+Z*.011,P-Y*.009+Z*.042,P-Y*.005+Z*.096,P+Y*.053+Z*.101],[.005],INLAY,5)
	g.finish_type=Finish.IRON
	var cock:=breech+X*.029+Z*.012
	g.tube([cock,cock-Y*.012+Z*.01,cock+Y*.036-Z*.04,cock+Y*.056-Z*.023],[.012,.014,.01,.012],IRON,6)
	g.tube([cock+Y*.052-Z*.027,cock+Y*.044+Z*.007],[.012,.007],RIM,5)
	if detail:
		g.tube([P+Y*.045+Z*.059,P+Y*.022+Z*.046,P+Y*.014+Z*.061],[.004],IRON,5)
		g.tube([breech+Y*.014+Z*.3,breech+Y*.033+Z*.304],[.005,.002],RIM,4)
		_band(g,cock,X,.011,.008,n)

static func _rail(g:RefCounted,detail:bool)->void:
	var n:=8 if detail else 6
	_pistol_grip(g,P,n)
	var deck:=P+Y*.071
	g.finish_type=Finish.HIDE
	g.tube([deck-Z*.277-Y*.044,deck-Z*.212-Y*.038,deck-Z*.09,deck,deck+Z*.334],
		[.052,.05,.021,.035,.022],WALNUT,n)
	_band(g,deck-Z*.275-Y*.044,Z,.054,.008,n)
	g.finish_type=Finish.HIDE
	g.tube([P+SUPPORT-Y*.055,P+SUPPORT+Y*.048],[.018,.02],Hands.HIDE,n)
	_band(g,P+SUPPORT-Y*.05,Y,.021,.006,n)
	var line:=deck+Y*.031
	for side:float in [-1.,1.]:
		var x:=X*side
		g.finish_type=Finish.IRON
		g.tube([line+x*.014-Z*.025,line+x*.014+Z*.35],[.011,.009],RIM,n)
		var tip:=line+x*.368+Z*.212
		var limb:=[line+Z*.329,line+x*.108+Z*.36,line+x*.237+Z*.323,line+x*.32+Z*.235,tip]
		g.tube(limb,[.027,.02,.016,.011,.007],IRON,n)
		g.finish_type=Finish.BRASS
		g.tube([limb[3],tip],[.012,.008],INLAY,n)
		g.finish_type=Finish.HIDE
		g.tube([tip,line+Y*.012],[.0022],Hands.FIRE,4)
		if detail:
			g.tube([limb[0]+Y*.019,limb[1]+Y*.017,limb[2]+Y*.014,limb[3]+Y*.009],[.003],ASH,4)
			var notch:=line+x*.022
			g.tube([notch,notch+Y*.036],[.005],IRON,4)
	g.tube([line+Y*.012,line+Y*.012+Z*.421],[.006],ASH,5)
	g.finish_type=Finish.HONED
	g.tube([line+Y*.012+Z*.401,line+Y*.012+Z*.459],[.015,.0002],RIM,4)

static func _flint(g:RefCounted,detail:bool)->void:
	var n:=9 if detail else 6
	g.finish_type=Finish.HIDE
	g.tube([P-Z*.133,P-Z*.055,P+Z*.084,P+Z*.23+X*.018,P+Z*.361],
		[.024,.016,.015,.012,.023],WALNUT,n)
	for z:float in [-.106,.088,.352]:_band(g,P+Z*z,Z,.026 if z!=.088 else .019,.007,n)
	for side:float in [-1.,1.]:
		g.tube([P+Z*.341,P+Z*.385+X*.038*side,P+Z*.436+X*.019*side],[.014,.008,.001],INLAY,n)
	g.finish_type=Finish.GLASS
	g.tube([P+Z*.354,P+Z*.412,P+Z*.475],[.005,.026,.0001],FIRE,5)
	if detail:
		var vine:Array[Vector3]=[]
		for i in 21:
			var t:=i/20.
			vine.append(P+Z*(.092+t*.241)+X*.017*sin(PI*t)+Vector3(sin(4.*PI*t),cos(4.*PI*t),0)*.016)
		g.finish_type=Finish.BRASS
		g.tube(vine,[.0028],INLAY,4)

static func _echo(g:RefCounted,detail:bool)->void:
	var n:=8 if detail else 5
	g.finish_type=Finish.HIDE
	g.tube([P-Z*.198,P-Z*.108,P,P+Z*.193,P+Z*.258],[.01,.024,.016,.025,.048],Color("#583933"),n)
	for z:float in [-.118,.142,.186]:_band(g,P+Z*z,Z,.028,.009,n)
	var mask:=P+Z*.308
	g.finish_type=Finish.IRON
	g.ell(mask,Vector3(.078,.049,.085),Color("#245054"),Vector3.ZERO,n)
	for side:float in [-1.,1.]:
		var cheek:=mask+X*.03*side
		g.finish_type=Finish.BRASS
		g.tube([cheek-Z*.08,cheek+X*.057*side,cheek+X*.083*side+Z*.104,cheek+X*.031*side+Z*.153],
			[.014,.025,.014,.001],INLAY,n)
		g.finish_type=Finish.GLASS
		g.tube([cheek+Y*.033,cheek+Y*.05],[.016,.009],SOUL,n)
		if detail:
			g.finish_type=Finish.HIDE
			g.tube([cheek-Z*.058,cheek+X*.033*side-Y*.058-Z*.103,cheek+X*.039*side-Y*.095-Z*.168],[.003,.011,.001],SOUL,6)
	g.finish_type=Finish.GLASS
	g.tube([mask+Z*.072,mask+Z*.111,mask+Z*.18],[.007,.029,.001],SOUL,6)

static func _knives(g:RefCounted,detail:bool)->void:
	for i in range(-1,2):
		var forward:=Z.rotated(Y,i*.375)
		var side:=X.rotated(Y,i*.375)
		var origin:=P+Y*i*.009
		g.finish_type=Finish.HIDE
		g.tube([origin-Z*.064,origin+Z*.043,origin+forward*.094],[.005,.006,.008],Hands.HIDE,5)
		_band(g,origin+forward*.087,forward,.011,.007,6)
		var base:=origin+forward*.092
		var point:=origin+forward*.304
		for s:float in [-1.,1.]:
			var mid:=base+forward*.046+side*.034*s
			for face:float in [-1.,1.]:
				var ridge:=base+forward*.076+Y*.007*face
				g.finish_type=Finish.HONED
				g.tri(base,ridge,mid,RIM)
				g.tri(mid,ridge,point,Hands.EDGE if s>0 else IRON)
		if detail:
			_band(g,origin-Z*.06,Z,.008,.004,5)
