extends RefCounted
## Local metre-space furniture. Every part joins the caller's solid or luminous batch.
## Bar segments use the solid tiles behind the counter. Seats follow the guest ledger.

const END := Color("#492936")
const OAK := Color("#835037")
const WALNUT := Color("#63372b")
const BARK := Color("#44232b")
const PINE := Color("#bd8052")
const HONEY := Color("#e2a565")
const BRASS := Color("#c7843e")
const GILT := Color("#ffd783")
const IRON := Color("#34404b")
const PEWTER := Color("#8596a1")
const IVORY := Color("#f1d5a6")
const RED := Color("#ad3941")
const TEAL := Color("#296068")
const WOOD := [Color("#b57043"), Color("#995534"), Color("#ae633b"), Color("#bb7949")]
const QUILT := [Color("#9b2f3d"), Color("#dd6545"), Color("#237276"), Color("#953144")]

static func furnish(m: RefCounted, kind: String, place: String, grid: Vector2i, quilt: int = 0) -> void:
	match kind:
		"bed": _bed(m,quilt)
		"chest": _chest(m)
		"workbench": _bench(m,place=="home")
		"market": _provisions(m)
		"brew": _barrel(m)
		"crate": _crate(m,posmod(grid.x+grid.y,4))
		"bar": _counter(m,0)
		"table":
			if place=="tavern" and grid.y==-1:
				_counter(m,grid.x)
			else:
				_table(m,place=="tavern",grid.x)

static func _wheel(m: RefCounted, at: Vector3, h: float, bottom: float, top: float, ink: Color, sides: int=10) -> void:
	m.tube(at,at+Vector3.UP*h,bottom,top,ink,sides)

static func _rug(m: RefCounted, center: Vector3, w: float, d: float, cloth: Color) -> void:
	# Narrow contrasting selvage and knotted tassels distinguish cloth from the floor.
	m.box(center,Vector3(w,.014,d),cloth)
	for side: float in [-1.,1.]:
		m.box(center+Vector3(side*(w*.5-.08),.009,0),Vector3(.034,.007,d-.12),HONEY)
		m.box(center+Vector3(0,.009,side*(d*.5-.08)),Vector3(w-.12,.007,.037),HONEY)
		for i: int in 11:
			m.box(center+Vector3((i-5)*w/11,.001,side*(d*.5+.037)),Vector3(.035,.008,.104),IVORY)
		for i: int in 5:
			m.box(center+Vector3(side*(w*.5-.225),.012,(i-2)*d*.16),Vector3(.098,.006,.098),IVORY,
				Vector3(0,PI*.25,0))

static func _bed(m: RefCounted, quilt: int) -> void:
	var linen: Color = [RED,Color("#126861"),Color("#252655")][quilt]
	var cuff: Color = [Color("#d46043"),Color("#55c9aa"),Color("#62549b")][quilt]
	var runner: Color = [TEAL,Color("#703834"),Color("#463060")][quilt]
	_rug(m,Vector3(.19,.017,.06),1.91,2.23,runner)
	# Turned corner posts, recessed headboard and polished foot rail.
	for sign_x: float in [-1.,1.]:
		for z: float in [-1.16,.55]:
			var start := Vector3(.475*sign_x,.018,z)
			var height := (1.35 if quilt==2 else 1.04) if z<0 else .68
			_wheel(m,start,height,.068,.053,OAK,8)
			_wheel(m,start+Vector3.UP*(height-.087),.04,.071,.072,BRASS,8)
			m.pot(start+Vector3.UP*height,Vector3(.086,.092,.086),PINE,8)
		m.box(Vector3(.47*sign_x,.265,-.30),Vector3(.092,.19,1.68),OAK)
	m.box(Vector3(0,.56,-1.15),Vector3(.89,.67,.098),WALNUT)
	for i: int in 7:
		var edge := absf(i-3)*.04
		m.box(Vector3((i-3)*.119,.72-edge*.5,-1.09),Vector3(.11,.55-edge,.032),WOOD[i%4])
	m.box(Vector3(0,.42,.55),Vector3(.87,.32,.086),OAK)
	m.box(Vector3(0,.579,.55),Vector3(.87,.046,.10),PINE)
	m.box(Vector3(0,.44,-.30),Vector3(.937,.184,1.65),IVORY)
	if quilt==2:
		for side: float in [-1.,1.]:
			m.pot(Vector3(.207*side,.595,-.864),Vector3(.221,.112,.192),Color("#fff0e0"),8)
	else:
		m.pot(Vector3(0,.588,-.872),Vector3(.421,.117,.204),Color("#fff0cf"),12)
	m.box(Vector3(0,.542,-.065),Vector3(.95,.087,1.195),linen)
	match quilt:
		0:
			for ix: int in 4:
				for iz: int in 5:
					var at := Vector3((ix-1.5)*.232,.593,(iz-2)*.227-.07)
					m.box(at,Vector3(.226,.022,.221),QUILT[(ix+iz*3)%4])
					if (ix+iz)%2==1:
						m.box(at+Vector3.UP*.014,Vector3(.109,.012,.109),IVORY,Vector3(0,PI*.25,0))
		1: _river(m)
		2: _midnight(m)
	for side: float in [-1.,1.]:
		m.box(Vector3(side*.49,.451,-.093),Vector3(.037,.28,1.11),linen)
		m.box(Vector3(side*.512,.336,-.093),Vector3(.014,.041,1.10),HONEY)
	m.box(Vector3(0,.604,-.595),Vector3(1.012,.073,.148),cuff)
	m.box(Vector3(0,.643,-.543),Vector3(1.008,.01,.026),GILT)

static func _river(m: RefCounted) -> void:
	# Bands of paired reeds meet along a spine of ivory stitching.
	var fern := Color("#7fe1bd")
	for side: float in [-1.,1.]:
		m.box(Vector3(.408*side,.592,-.025),Vector3(.042,.012,1.01),GILT)
		for i: int in 4:
			var z := -.364+i*.226
			var axis := Vector3(0,-.48*side,0)
			m.box(Vector3(.17*side,.592,z),Vector3(.345,.01,.095),fern,axis)
			m.box(Vector3(.17*side,.595,z+.073),Vector3(.32,.01,.018),IVORY,axis)
			m.box(Vector3(.478*side,.446,z+.045),Vector3(.064,.21,.058),fern)
		m.box(Vector3(.285*side,.759,-1.064),Vector3(.077,.39,.032),TEAL)
		m.box(Vector3(.285*side,.822,-1.041),Vector3(.089,.089,.027),GILT,Vector3(0,0,PI*.25))
	m.box(Vector3(0,.603,-.075),Vector3(.025,.01,.86),IVORY)
	for j: int in 4:
		m.box(Vector3(0,.61,-.411+j*.226),Vector3(.089,.01,.089),GILT,Vector3(0,PI*.25,0))
	m.box(Vector3(0,.418,.605),Vector3(.744,.11,.028),TEAL)

static func _midnight(m: RefCounted) -> void:
	# An indigo bolster and a moonlit compass under a brass arched headboard.
	var lilac := Color("#9781c8")
	m.box(Vector3(0,1.037,-1.15),Vector3(.885,.268,.065),Color("#403259"))
	for i: int in 7:
		var a := (i-3)*.18
		m.box(Vector3(sin(a)*.74,.51+cos(a)*.74,-1.15),Vector3(.148,.057,.09),BRASS,Vector3(0,0,-a))
	m.box(Vector3(0,1.055,-1.107),Vector3(.156,.156,.03),GILT,Vector3(0,0,PI*.25))
	for side: float in [-1.,1.]:
		m.box(Vector3(.415*side,.592,-.02),Vector3(.036,.012,1.014),lilac)
		m.box(Vector3(0,.592,.418*side),Vector3(.79,.012,.03),lilac)
		for j: int in [-1,1]:
			m.box(Vector3(.30*side,.597,.296*j),Vector3(.074,.013,.074),IVORY,Vector3(0,PI*.25,0))
	var center := Vector3(0,.597,0)
	for i: int in 8:
		var angle := i*PI*.25
		var spike := Vector3(cos(angle),0,sin(angle))
		var base := Vector3(-spike.z,0,spike.x)*.052
		var tip := center+spike*(.34 if i%2==0 else .237)
		m.timber.tri(center+base,tip,center-base,GILT if i%2==0 else lilac)
	m.box(center+Vector3.UP*.007,Vector3(.169,.009,.169),HONEY,Vector3(0,PI*.25,0))
	m.box(center+Vector3.UP*.014,Vector3(.087,.009,.087),IVORY,Vector3(0,PI*.25,0))

static func _chest(m: RefCounted) -> void:
	for x: float in [-.44,.44]:
		for z: float in [-.255,.255]:
			m.box(Vector3(x,.047,z),Vector3(.158,.094,.127),WALNUT)
	m.box(Vector3(0,.31,0),Vector3(1.08,.50,.655),BARK)
	for i: int in 3:
		m.box(Vector3(0,.17+i*.144,0),Vector3(1.095,.136,.67),WOOD[i])
	for y: float in [.095,.545]:
		m.box(Vector3(0,y,0),Vector3(1.15,.061,.711),WALNUT)
		m.box(Vector3(0,y+.013,0),Vector3(1.159,.015,.72),BRASS)
	# Curved lid built from radial staves. Bands follow the same arc.
	for i: int in 9:
		var t := (i-4)*PI/9.
		var axis := Vector3(0,cos(t),sin(t))
		var mid := Vector3(0,.56,0)
		m.box(mid+axis*.296,Vector3(1.1,.105,.12),WOOD[(i+2)%4],Vector3(t,0,0))
		for side: float in [-1.,1.]:
			m.box(mid+axis*.351+Vector3.RIGHT*(side*.385),Vector3(.078,.029,.13),BRASS,Vector3(t,0,0))
	for side: float in [-1.,1.]:
		m.box(Vector3(.385*side,.303,0),Vector3(.083,.535,.731),BRASS)
		for y: float in [.163,.424]:
			m.box(Vector3(side*.385,y,.369),Vector3(.038,.036,.018),GILT)
		m.box(Vector3(.549*side,.657,0),Vector3(.024,.222,.486),WALNUT)
		m.box(Vector3(.558*side,.751,0),Vector3(.022,.202,.256),OAK)
		m.box(Vector3(.565*side,.336,0),Vector3(.054,.114,.214),IRON)
		m.box(Vector3(.608*side,.345,0),Vector3(.053,.051,.225),BRASS)
	m.box(Vector3(0,.49,.38),Vector3(.211,.248,.041),IRON)
	m.box(Vector3(0,.501,.405),Vector3(.158,.165,.028),GILT,Vector3(0,0,PI*.25))
	m.box(Vector3(0,.484,.424),Vector3(.034,.091,.03),BARK)

static func _frame(m: RefCounted, w: float, d: float, height: float) -> void:
	for sign_x: float in [-1.,1.]:
		for sign_z: float in [-1.,1.]:
			var foot := Vector3((w*.5-.113)*sign_x,.0,(d*.5-.113)*sign_z)
			m.box(foot+Vector3.UP*(height*.45),Vector3(.092,height*.90,.092),WALNUT)
			m.box(foot+Vector3.UP*.081,Vector3(.108,.12,.108),OAK)
			m.box(foot+Vector3.UP*(height-.209),Vector3(.12,.055,.12),BRASS)
		m.box(Vector3(0,height-.167,sign_x*(d*.5-.115)),Vector3(w-.17,.14,.07),OAK)
		m.box(Vector3(sign_x*(w*.5-.115),height-.167,0),Vector3(.075,.141,d-.174),OAK)
	m.box(Vector3(0,height-.087,0),Vector3(w,.075,d),WALNUT)
	for i: int in 4:
		var z := (i-1.5)*d*.25
		m.box(Vector3(0,height-.025,z),Vector3(w,.05,d*.25-.009),WOOD[i])
		m.box(Vector3((i%2-.5)*.23,height+.001,z+.035),Vector3(w*.53,.003,.008),PINE)

static func _bench(m: RefCounted, inside: bool) -> void:
	_frame(m,1.39,.76,.86)
	m.box(Vector3(0,.239,0),Vector3(1.14,.066,.534),WALNUT)
	for i: int in 3:
		m.box(Vector3(-.18,.307+.071*i,-.048+i*.052),Vector3(.68+.073*i,.061,.148),WOOD[i])
	m.box(Vector3(.42,.878,.037),Vector3(.36,.042,.43),IRON)
	# A small forged vise, brass hub and sliding handle.
	for x: float in [.29,.52]:
		m.box(Vector3(x,.958,.062),Vector3(.087,.166,.252),PEWTER)
	m.tube(Vector3(.54,.965,.06),Vector3(.755,.965,.06),.024,.024,IRON,6)
	m.tube(Vector3(.737,.833,.06),Vector3(.737,1.076,.06),.016,.016,BRASS,6)
	m.box(Vector3(-.22,.868,.044),Vector3(.631,.009,.433),Color("#447e85") if inside else IVORY)
	for i: int in 3:
		m.box(Vector3(-.35,.875,.03-i*.049),Vector3(.221-i*.024,.004,.014),IVORY if inside else OAK)
	m.tube(Vector3(-.32,.903,.186),Vector3(.092,.903,-.121),.036,.028,PINE,8)
	m.box(Vector3(.073,.923,-.117),Vector3(.102,.103,.246),IRON,Vector3(0,.63,0))
	m.box(Vector3(.146,.923,-.018),Vector3(.11,.102,.047),PEWTER,Vector3(0,.63,0))
	if inside:
		_candle(m,Vector3(.567,.861,-.26))

static func _candle(m: RefCounted, at: Vector3) -> void:
	_wheel(m,at,.025,.079,.09,BRASS)
	_wheel(m,at+Vector3.UP*.025,.194,.05,.043,IVORY,8)
	m.glow(at+Vector3.UP*.25,Vector3(.038,.083,.038),Color("#ffc455"))

static func _bottle(m: RefCounted, at: Vector3, glass: Color) -> void:
	_wheel(m,at,.168,.065,.07,glass,8)
	_wheel(m,at+Vector3.UP*.168,.059,.07,.03,glass,8)
	_wheel(m,at+Vector3.UP*.227,.081,.03,.027,glass,8)
	_wheel(m,at+Vector3.UP*.306,.045,.039,.039,BRASS,8)
	_wheel(m,at+Vector3.UP*.062,.064,.069,.071,IVORY,8)

static func _mug(m: RefCounted, at: Vector3, foam: bool) -> void:
	_wheel(m,at,.18,.088,.086,OAK,9)
	_wheel(m,at,.028,.093,.093,PEWTER,9)
	_wheel(m,at+Vector3.UP*.158,.027,.092,.092,PEWTER,9)
	_wheel(m,at+Vector3.UP*.184,.006,.072,.072,IVORY if foam else END,9)
	m.box(at+Vector3(.143,.101,0),Vector3(.021,.113,.028),BRASS)
	for y: float in [.052,.151]:
		m.box(at+Vector3(.111,y,0),Vector3(.064,.021,.026),BRASS)

static func _plate(m: RefCounted, at: Vector3) -> void:
	_wheel(m,at,.036,.117,.176,IVORY,14)
	_wheel(m,at+Vector3.UP*.036,.006,.145,.15,Color("#d8b17c"),14)
	_wheel(m,at+Vector3.UP*.042,.003,.125,.125,Color("#fff0cb"),14)

static func _bread(m: RefCounted, at: Vector3) -> void:
	m.pot(at+Vector3.UP*.057,Vector3(.143,.078,.086),Color("#d97a32"),8)
	for i: int in [-1,0,1]:
		m.box(at+Vector3(i*.055,.134-.009*absi(i),0),Vector3(.019,.008,.089),GILT,Vector3(0,-.24,0))

static func _chair(m: RefCounted) -> void:
	# Guests face the serving edge. An open back leaves their silhouette readable.
	for x: float in [-.184,.184]:
		m.box(Vector3(x,.369,-.814),Vector3(.05,.738,.054),OAK)
		m.box(Vector3(x,.205,-.484),Vector3(.049,.41,.049),OAK)
	m.box(Vector3(0,.396,-.64),Vector3(.468,.066,.42),WALNUT)
	m.box(Vector3(0,.445,-.64),Vector3(.415,.04,.37),RED)
	m.box(Vector3(0,.715,-.815),Vector3(.445,.106,.052),OAK)

static func _table(m: RefCounted, inn: bool, x: int) -> void:
	_frame(m,1.06,.83,.78)
	if inn: _chair(m)
	else: _rug(m,Vector3(0,.017,0),1.56,1.28,RED)
	var cloth := TEAL if x>0 else RED
	m.box(Vector3(0,.786,0),Vector3(.423,.009,.84),cloth)
	for side: float in [-1.,1.]:
		m.box(Vector3(side*.18,.792,0),Vector3(.018,.006,.83),GILT)
		m.box(Vector3(0,.672,side*.417),Vector3(.423,.232,.012),cloth)
		m.box(Vector3(0,.601,side*.425),Vector3(.423,.032,.01),HONEY)
	_plate(m,Vector3(-.015,.792,-.113))
	if inn:
		# The spoon tip reaches (-.015, .926, .527) relative to the seat at z=-.64.
		_wheel(m,Vector3(-.015,.837,-.113),.073,.077,.141,Color("#c97640"),12)
		_wheel(m,Vector3(-.015,.91,-.113),.013,.145,.145,IVORY,12)
		_wheel(m,Vector3(-.015,.923,-.113),.004,.124,.124,Color("#8d4022"),12)
		m.box(Vector3(-.062,.928,-.092),Vector3(.071,.014,.029),HONEY,Vector3(0,-.5,0))
		m.box(Vector3(.027,.93,-.14),Vector3(.04,.015,.038),Color("#8dac4a"))
	else:
		_mug(m,Vector3(.294,.781,-.126),false)
	_candle(m,Vector3(-.37,.782,.222))
	if not inn or x in [-5,3]:
		_bread(m,Vector3(-.007,.79,.246))
	else:
		_bottle(m,Vector3(-.369,.781,-.187),Color("#367a65"))

static func _counter(m: RefCounted, x: int) -> void:
	m.box(Vector3(0,.465,0),Vector3(.998,.93,.688),WALNUT)
	for i: int in 5:
		m.box(Vector3((i-2)*.192,.473,.343),Vector3(.182,.73,.055),WOOD[(i+absi(x))%4])
	m.box(Vector3(0,.082,0),Vector3(.994,.123,.753),OAK)
	m.box(Vector3(0,.855,0),Vector3(.997,.081,.774),BARK)
	m.box(Vector3(0,.923,0),Vector3(.997,.042,.875),BRASS)
	m.box(Vector3(0,.968,0),Vector3(.997,.064,.899),PINE)
	m.tube(Vector3(-.5,.244,.459),Vector3(.5,.244,.459),.025,.025,BRASS)
	m.tube(Vector3(.31,.244,.46),Vector3(.31,.244,.33),.035,.035,WALNUT)
	match x:
		0:
			m.box(Vector3(0,1.008,.082),Vector3(.76,.016,.56),OAK)
			m.box(Vector3(0,1.024,.082),Vector3(.69,.016,.50),Color("#1f4444"))
			for i: int in 4:
				m.box(Vector3(-.048,1.035,-.038+i*.081),Vector3(.42-i*.038,.005,.019),IVORY)
			_candle(m,Vector3(.37,1,-.249))
		-1, 2:
			_bottle(m,Vector3(-.18,1,-.04),Color("#2e6654"))
			_bottle(m,Vector3(0,1,-.153),Color("#9e4a36"))
			_mug(m,Vector3(.23,1,.162),true)
		_:
			_plate(m,Vector3(-.13,1,.11))
			_bread(m,Vector3(-.13,1.045,.11))
			_mug(m,Vector3(.22,1,-.063),true)

static func _barrel(m: RefCounted) -> void:
	for x: float in [-.32,.32]:
		m.box(Vector3(x,.12,0),Vector3(.131,.23,.744),WALNUT)
	_wheel(m,Vector3(0,.19,0),.58,.388,.506,OAK,14)
	_wheel(m,Vector3(0,.77,0),.58,.506,.388,PINE,14)
	for i: int in 14:
		var angle := i*TAU/14
		var dir := Vector3(sin(angle),0,cos(angle))
		for side: float in [-1.,1.]:
			m.box(dir*.436+Vector3.UP*(.77+side*.29),Vector3(.143,.577,.021),WOOD[i%4],Vector3(-side*.198,angle,0))
	for i: int in [-2,-1,1,2]:
		var radius := .519-absf(i)*.049
		_wheel(m,Vector3(0,.731+i*.247,0),.075,radius,radius,IRON,14)
	_wheel(m,Vector3(0,1.35,0),.024,.396,.392,BRASS,14)
	_wheel(m,Vector3(0,1.374,0),.008,.352,.352,OAK,14)
	m.tube(Vector3(0,.625,.419),Vector3(0,.625,.69),.063,.041,BRASS)
	m.tube(Vector3(0,.66,.652),Vector3(0,.528,.652),.035,.035,GILT)
	m.box(Vector3(0,.736,.561),Vector3(.05,.213,.054),BRASS)
	m.box(Vector3(0,.84,.561),Vector3(.198,.057,.075),RED)

static func _crate(m: RefCounted, tone: int) -> void:
	m.box(Vector3(0,.397,0),Vector3(.772,.754,.772),WALNUT)
	for i: int in 4:
		m.box(Vector3(0,.13+i*.178,0),Vector3(.798,.159,.798),WOOD[(i+tone)%4])
		m.box(Vector3(0,.782,(i-1.5)*.193),Vector3(.783,.048,.183),WOOD[i])
	for a: float in [-.36,.36]:
		for b: float in [-.36,.36]:
			m.box(Vector3(a,.412,b),Vector3(.114,.815,.114),PINE)
	for y: float in [.089,.732]:
		m.box(Vector3(0,y,0),Vector3(.827,.084,.827),PINE)
	m.box(Vector3(0,.41,.41),Vector3(.853,.086,.035),HONEY,Vector3(0,0,.764))
	m.box(Vector3(.41,.41,0),Vector3(.039,.088,.856),PINE,Vector3(-.767,0,0))

static func _provisions(m: RefCounted) -> void:
	_frame(m,1.42,.87,.888)
	m.box(Vector3(0,.505,.321),Vector3(1.097,.39,.045),TEAL)
	m.box(Vector3(0,.357,.349),Vector3(1.097,.034,.013),HONEY)
	m.box(Vector3(0,.499,.348),Vector3(.155,.155,.015),GILT,Vector3(0,0,.785))
	# Produce basket, bread and corked flasks.
	_wheel(m,Vector3(-.358,.89,.053),.194,.209,.271,OAK,12)
	_wheel(m,Vector3(-.358,1.08,.053),.036,.281,.282,HONEY,12)
	for i: int in 8:
		var angle := i*2.4
		var v := Vector3(-.358+sin(angle)*.151,1.135+.033*sin(i),.053+cos(angle)*.151)
		m.pot(v,Vector3(.074,.086,.077),Color("#adbe4f") if i%3==0 else Color("#d95139"),6)
	m.pot(Vector3(-.365,1.185,.071),Vector3(.087,.096,.087),Color("#f98d34"),7)
	for i: int in 3:
		_bottle(m,Vector3(.105+i*.19,.891,-.18),[TEAL,RED,Color("#426536")][i])
	_plate(m,Vector3(.247,.893,.146))
	_bread(m,Vector3(.247,.935,.146))
