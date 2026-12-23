extends RefCounted
## The furnishings sit on the back and west wall, within the skirting board.
## Their shallow profiles leave the existing walkable cells and doors alone.
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const WALNUT := Color("#462430")
const OAK := Color("#7b4025")
const TEAK := Color("#a56536")
const HONEY := Color("#d39750")
const PLASTER := Color("#e8bf89")
const WINE := Color("#862938")
const BLUE := Color("#264665")
const TEAL := Color("#24646c")
const IRON := Color("#393642")
const BRASS := Color("#e2ad54")
const COPPER := Color("#b75a2e")
const BONE := Color("#fff1bd")
const LEAF := [Color("#40552e"),Color("#678042"),Color("#879f43"),Color("#435c46")]
const GLAZES := [TEAL,WINE,BLUE,COPPER,Color("#4f6b39"),PLASTER]

static func room(m: Batch, place: String) -> void:
	var tavern := place=="tavern"
	var house := place=="home"
	# North wall window boxes. The projecting leaf tips clear a passing head.
	for x: float in [-5.0,1.0]:
		_planter(m,Vector3(x,0.9,-5.31))
		_vine(m,Vector3(x-0.47,2.28,-5.32),0.94)
		_vine(m,Vector3(x+0.48,2.28,-5.32),0.69)
	if house:
		_dresser(m,Vector3(-1.65,0,-5.33),1.60,false)
		_woodpile(m,Vector3(-0.48,0,-5.34))
		_pans(m,Vector3(4.21,1.92,-5.28))
		_cabinet(m,Vector3(2.29,0,-5.34),1.08)
		_shelf(m,Vector3(-3.90,1.39,-5.34),1.32)
		_books(m,Vector3(-4.39,1.45,-5.30),8)
		_spice(m,Vector3(-3.50,1.45,-5.31),2)
		_gathering(m,Vector3(2.37,1.91,-5.28),4)
	else:
		for x: float in [-3.88,2.26]:
			_keg(m,Vector3(x,1.49,-5.325))
			_shelf(m,Vector3(x,0.79,-5.33),1.16)
			_spice(m,Vector3(x+0.34,0.85,-5.29),4)
		_dresser(m,Vector3(-1.81,0,-5.33),1.82,tavern)
		_dresser(m,Vector3(4.19,0,-5.33),1.99,tavern)
		_slate(m,Vector3(-0.01,1.46,-5.27))
		if tavern:
			_pennants(m,Vector3(-5.26,2.31,-5.20),10.52)
		else:
			_gathering(m,Vector3(-3.86,2.04,-5.26),4)
	# West wall illustrations and a tall ornamental textile. The floor remains clear.
	_portrait(m,Vector3(-7.34,1.38,0.87),house)
	_standard(m,Vector3(-7.31,1.24,-2.16),WINE if house else TEAL)
	_standard(m,Vector3(-7.31,1.24,2.38),TEAL if house else WINE)
	for z: float in [-1.47,-0.51]:
		for i: int in 6:
			var start := Vector3(-7.31,2.27-i*0.119,z+0.04*sin(i*2.9))
			var end := Vector3(-7.27,2.13-i*0.119,z+0.05*cos(i*2.9))
			m.tube(start,end,0.015,0.01,LEAF[0],4)
			m.pot(end,Vector3(.055,.088,.054),LEAF[(i+2)%4],6)

static func _shelf(m: Batch, at: Vector3, width: float) -> void:
	m.box(at,Vector3(width,0.091,0.26),OAK)
	m.box(at+Vector3(0,0.043,0.005),Vector3(width+0.055,0.032,0.28),HONEY)
	for side: float in [-1.0,1.0]:
		var p := at+Vector3(width*0.407*side,-0.03,-0.053)
		m.tube(p+Vector3.DOWN*0.211,p+Vector3.BACK*0.166,0.044,0.042,WALNUT,5)
		m.pot(p+Vector3(0,0.026,0.19),Vector3.ONE*0.021,BRASS,5)

static func _cupboard(m: Batch, at: Vector3, width: float) -> void:
	m.box(at+Vector3.UP*.398,Vector3(width,.786,.186),WALNUT)
	for i: int in 2:
		var side := 2*i-1
		var p := at+Vector3(side*width*.244,.42,.101)
		m.box(p,Vector3(width*.454,.613,.071),TEAK)
		m.box(p+Vector3.BACK*.038,Vector3(width*.392,.51,.02),OAK)
		for x: int in 4:
			m.box(p+Vector3((x-1.5)*width*.082,0,.052),Vector3(width*.077,.445,.024),TEAK.darkened(0.12*(x%2)))
		m.pot(p+Vector3(-width*side*.16,.061,.085),Vector3.ONE*.04,BRASS,6)
	m.box(at+Vector3.UP*.082,Vector3(width+0.06,.107,.248),OAK)
	_shelf(m,at+Vector3.UP*.781,width+.103)

static func _cabinet(m: Batch, at: Vector3, width: float) -> void:
	_cupboard(m,at,width)
	for i: int in 4:
		_spice(m,at+Vector3((i-1.5)*.221,.84,.026),i)

static func _dresser(m: Batch, at: Vector3, width: float, bottles: bool) -> void:
	_cupboard(m,at,width)
	for side: float in [-1.0,1.0]:
		m.box(at+Vector3(side*width*.46,1.45,0),Vector3(.078,1.4,.14),OAK)
	for j: int in 3:
		var p := at+Vector3.UP*(.84+.417*j)
		var tally := floori(width/.224)
		for i: int in tally:
			var point := p+Vector3((i-(tally-1)*.5)*.211,0,.023)
			var variant := posmod(i*7+j*3,tally)
			if bottles:
				_bottle(m,point,variant)
			elif variant%3!=0:
				_spice(m,point,variant)
			else:
				for k: int in 3:
					var plate := point+Vector3.UP*(0.033*k)
					m.tube(plate,plate+Vector3.UP*.034,.083,.108,BONE.darkened(0.078*k),9)
		_shelf(m,p+Vector3.UP*.357,width)

static func _bottle(m: Batch, p: Vector3, variant: int) -> void:
	var glass: Color = GLAZES[variant%5].darkened(0.32)
	var y := 0.163+0.022*(variant%3)
	m.tube(p,p+Vector3.UP*y,.076,.078,glass,7)
	m.tube(p+Vector3.UP*y,p+Vector3.UP*(y+.062),.078,.029,glass,7)
	m.tube(p+Vector3.UP*(y+.062),p+Vector3.UP*(y+.143),.029,.027,glass,6)
	m.tube(p+Vector3.UP*(y+.133),p+Vector3.UP*(y+.162),.037,.037,BRASS,6)
	m.box(p+Vector3(0,.091,.073),Vector3(.079,.063,.008),PLASTER)

static func _spice(m: Batch, p: Vector3, variant: int) -> void:
	var glaze: Color = GLAZES[variant%6]
	var h := .082+.021*(variant%3)
	m.pot(p+Vector3.UP*h,Vector3(.094,h,.094),glaze,7)
	m.tube(p+Vector3.UP*h*1.6,p+Vector3.UP*h*2.06,.063,.064,glaze,7)
	m.tube(p+Vector3.UP*h*2.05,p+Vector3.UP*h*2.34,.078,.073,BRASS,7)

static func _books(m: Batch, p: Vector3, n: int) -> void:
	for i: int in n:
		var h := .262+.046*(i%3)
		var q := p+Vector3(i*.094,h*.5,0)
		m.box(q,Vector3(.09,h,.161),GLAZES[(i*7)%6])
		m.box(q+Vector3(0,.06,.083),Vector3(.09,.019,.006),BRASS)

static func _woodpile(m: Batch, p: Vector3) -> void:
	for j: int in 3:
		for i: int in 4-j:
			var point := p+Vector3((i-1.5+.5*j)*.161,.099+.148*j,0.019*sin(i+j))
			m.tube(point-Vector3.BACK*.085,point+Vector3.BACK*.106,.089,.083,OAK,7)
			m.tube(point+Vector3.BACK*.106,point+Vector3.BACK*.118,.071,.069,HONEY,7)

static func _pans(m: Batch, p: Vector3) -> void:
	m.tube(p-Vector3.RIGHT*.925,p+Vector3.RIGHT*.925,.031,.031,WALNUT,6)
	for i: int in 4:
		var point := p+Vector3((i-1.5)*.445,0,0)
		var end := point-Vector3.UP*(.426+.082*(i%2))
		var color := IRON if i%2 else COPPER
		var r := .145+.049*(i%2)
		m.tube(point,end,.034,.028,color,6)
		m.tube(end,end+Vector3.BACK*.048,r,r+.022,color,12)
		m.tube(end+Vector3.BACK*.048,end+Vector3.BACK*.063,r*.88,r*.88,color.lightened(.12),12)
		m.pot(point,Vector3.ONE*.053,BRASS,6)
	_shelf(m,p-Vector3.UP*1.114,1.85)
	for i: int in 4:
		_spice(m,p+Vector3((i-1.5)*.342,-1.054,0),i+3)

static func _keg(m: Batch, p: Vector3) -> void:
	m.tube(p-Vector3.BACK*.113,p+Vector3.BACK*.085,.414,.389,WALNUT,12)
	m.tube(p+Vector3.BACK*.085,p+Vector3.BACK*.118,.389,.393,IRON,12)
	m.tube(p+Vector3.BACK*.118,p+Vector3.BACK*.126,.356,.356,TEAK,12)
	for i: int in range(-2,3):
		m.box(p+Vector3(i*.121,0,.132),Vector3(.013,2*sqrt(.332*.332-pow(.121*i,2)),.009),OAK)
	m.tube(p+Vector3(0,-.191,.122),p+Vector3(0,-.191,.25),.04,.048,BRASS,7)
	m.tube(p+Vector3(0,-.19,.22),p+Vector3(0,-.289,.22),.036,.031,BRASS,7)

static func _slate(m: Batch, p: Vector3) -> void:
	m.box(p,Vector3(1.342,1.084,.127),TEAK)
	m.box(p+Vector3.BACK*.068,Vector3(1.212,.946,.028),Color("#21383b"))
	for i: int in 6:
		var y := .329-.124*i
		m.box(p+Vector3(-.129,y,.092),Vector3(.53+.20*sin(float(i)*1.18),.035,.011),BONE)
		m.box(p+Vector3(.413,y,.092),Vector3(.134,.035,.011),BRASS)

static func _pennants(m: Batch, p: Vector3, w: float) -> void:
	var prev := p
	for i: int in range(1,27):
		var t := float(i)/26.0
		var next := p+Vector3(w*t,-.25*absf(sin(PI*3.0*t)),0)
		m.tube(prev,next,.012,.012,PLASTER,4)
		var point := prev.lerp(next,.5)+Vector3(0,-.221,.01)
		var pigment: Color = [WINE,BRASS,TEAL][i%3]
		m.timber.tri(next,prev,point,pigment)
		m.timber.tri(point+Vector3(0,.092,.018),point+Vector3(-.047,.144,.018),point+Vector3(.047,.144,.018),BRASS)
		prev = next

static func _standard(m: Batch, p: Vector3, cloth: Color) -> void:
	m.tube(p+Vector3(0,.82,-.56),p+Vector3(0,.82,.56),.038,.038,BRASS,7)
	m.box(p+Vector3.UP*.17,Vector3(.033,1.314,.863),cloth)
	m.timber.tri(p+Vector3(0,-.475,-.431),p+Vector3(0,-.475,.431),p+Vector3(0,-.795,0),cloth)
	for side: float in [-1.0,1.0]:
		m.box(p+Vector3(.023,.17,side*.367),Vector3(.027,1.314,.036),BRASS)
		m.tube(p+Vector3(.043,.586,0),p+Vector3(.043,.169,.19*side),.022,.022,BRASS,4)
		m.tube(p+Vector3(.043,-.25,0),p+Vector3(.043,.169,.19*side),.022,.022,BRASS,4)
	m.pot(p+Vector3(.055,.169,0),Vector3(.055,.145,.062),BONE,6)

static func _portrait(m: Batch, p: Vector3, home: bool) -> void:
	m.box(p,Vector3(.133,1.146,1.51),WALNUT)
	m.box(p+Vector3.RIGHT*.075,Vector3(.025,1.064,1.435),BRASS)
	m.box(p+Vector3.RIGHT*.10,Vector3(.03,.968,1.355),BLUE)
	m.pot(p+Vector3(.123,.26,.27),Vector3(.012,.104,.104),BONE,8)
	for i: int in 5:
		var bottom := p+Vector3(.135+i*.006,-.452,-.666+.21*i)
		m.timber.tri(bottom,bottom+Vector3(0,0,.483),bottom+Vector3(0,.64-.09*(i%3),.25),TEAL if home else WINE)

static func _planter(m: Batch, p: Vector3) -> void:
	m.box(p,Vector3(.87,.227,.241),TEAL)
	m.box(p+Vector3.UP*.10,Vector3(.908,.047,.255),HONEY)
	for i: int in 7:
		var q := p+Vector3((i-3)*.115,.18+.05*sin(i),.018)
		m.pot(q,Vector3(.092,.091,.105),LEAF[i%4],6)
		m.pot(q+Vector3(0,.092,.012),Vector3.ONE*.056,WINE if i%2 else BONE,5)

static func _vine(m: Batch, p: Vector3, length: float) -> void:
	var prev := p
	for i: int in range(1,8):
		var leaf := p+Vector3(.042*sin(4.0*i),-length*i/7.0,.052)
		m.tube(prev,leaf,.012,.012,LEAF[0],4)
		m.pot(leaf+Vector3((.074 if i%2 else -.074),0,0),Vector3(.071,.069,.037),LEAF[(i+1)%4],5)
		prev = leaf

static func _gathering(m: Batch, p: Vector3, n: int) -> void:
	m.tube(p-Vector3.RIGHT*.59,p+Vector3.RIGHT*.59,.025,.025,WALNUT,5)
	for i: int in n:
		var hook := p+Vector3((i-(n-1)*.5)*.246,0,0)
		m.tube(hook,hook-Vector3.UP*.175,.013,.013,HONEY,4)
		for j: int in 4:
			var end := hook+Vector3((j-1.5)*.05,-.49+.06*sin(i+j),.016)
			m.tube(hook-Vector3.UP*.135,end,.009,.041,LEAF[j],5)
