extends Node3D
## The night school is a cutaway gallery built around Tavi's cart project.
## All progression belongs to the school and combat ledgers.
const State = preload("res://core/state.gd")
const School = preload("res://community/school.gd")
const Student = preload("res://pilgrimage3d/figures.gd")
const Kit = preload("res://pilgrimage3d/skyline.gd").Kit
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FORWARD := Vector3(.70710678,0,.70710678)
const RIGHT := Vector3(.70710678,0,-.70710678)
const DUMMY := Vector3(-4,0,-2)
const TAVI := Vector3(0,0,-3)
const BOARD := Vector3(4,0,-2)
const GATE := Vector3(0,0,4)
const INK := Color("161a2c")
const DARK := Color("392432")
const OAK := Color("91513a")
const HEART := Color("64313a")
const CLOTH := Color("9b3946")
const AMBER := Color("ffa344")
const IVORY := Color("ffedc5")
const TEAL := Color("298080")
const GOLD := Color("f0bc62")
const BRASS := Color("c7853f")
const FROST := Color("72dffa")
const GLOW := Color("76ffce")
const INDIGO := Color("32335a")
const BOOKS := [Color("a06046"),Color("345275"),Color("91334c"),Color("2e7970"),Color("c17f43"),Color("eac392")]

static var _library := {}
var _dummy: Node3D
var _rune: Node3D
var _slate: Node3D
var _burst: Node3D
var _students: Array[Student] = []
var _pens: Array[Node3D] = []
var _works: Array[Node3D] = []
var _lanterns: Array[OmniLight3D] = []
var _last := -100.0
var _last_impact := -100.0
var _last_credits := -1

func _init() -> void:
	_group("Hall",_hall)
	_group("Compass",_inlay)
	_group("TargeBase",_frame).position = DUMMY
	_dummy = _group("Quintain",_target)
	_dummy.position = DUMMY+Y*.37
	_burst = _group("Contact",_contact)
	_burst.position = DUMMY+Y*1.14+FORWARD*.405
	_burst.hide()
	_slate = _group("Slate",_board)
	_slate.position = BOARD
	_rune = _group("LightLesson",_sigil)
	_rune.position = BOARD+Y*1.57+FORWARD*.169
	_student("Tavi","patron4",TAVI,.31)
	_student("Binder","patron2",Vector3(-7.036,0,.14),1.47)
	_student("Scribe","patron0",Vector3(2.27,0,-5.032),.02)
	for chapter in 6:
		var part := _group("Cart"+str(chapter),_cart.bind(chapter))
		part.position = Vector3(6.977,0,.844)
		_works.append(part)
	_lamp(TAVI+Vector3(-.52,1.30,.478),Color("ffc573"),3.88)
	_lamp(BOARD+FORWARD*.48+Y*1.53,Color("6ff9e3"),2.94)
	_lamp(DUMMY+Vector3(.22,1.97,1.0),Color("ffa653"),3.02)
	_set_credits(0)
	_pose(0,-10,true)

func _group(label: String, paint: Callable, key := "") -> Node3D:
	if key.is_empty(): key = label
	if not _library.has(key):
		var kit := Kit.new()
		paint.call(kit)
		_library[key] = kit.meshes()
	var host := Node3D.new()
	host.name = label
	add_child(host)
	var layers: Array[ArrayMesh] = _library[key]
	for i in layers.size():
		if layers[i].get_surface_count()==0: continue
		var part := MeshInstance3D.new()
		part.mesh = layers[i]
		part.name = ["Structure","Lights","Halos"][i]
		if i!=0: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(part)
	return host

func _lamp(pos: Vector3,tint: Color,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = tint
	lamp.omni_range = radius
	lamp.shadow_enabled = false
	add_child(lamp)
	_lanterns.append(lamp)

func _student(label: String,style: String,pos: Vector3,angle: float) -> void:
	var desk := _group(label+"Desk",_desk,"WritingDesk")
	desk.position = pos
	desk.rotation.y = angle
	var student := Student.new()
	student.name = label
	student.configure(style,false)
	desk.add_child(student)
	student.position = -Z*.325
	_students.append(student)
	var pen := _group(label+"Quill",_quill,"Pen")
	pen.reparent(desk,false)
	_pens.append(pen)

func sync(s: State,reduced: bool) -> void:
	# Apply the same cutaway principle as Haven's walls. Preserve the
	# board's feet and the visible use marker when the pilgrim stands behind.
	var delta := BOARD-Vector3(s.pos.x,0,s.pos.y)
	var along := delta.dot(FORWARD)
	var overlap := along>.04 and along<2.07 and absf(delta.dot(RIGHT))<1.132
	_slate.scale.y = .226 if overlap else 1.0
	_rune.visible = not overlap
	var record := School.record(s)
	_set_credits(0 if record.is_empty() else record.credits.size())
	var strike: Variant = s.get_meta(&"drill_strike",-10.0)
	var age := s.elapsed-float(strike) if typeof(strike) in [TYPE_INT,TYPE_FLOAT] else 1.0
	_pose(0.0 if reduced else s.elapsed,age if age>=0 and age<.5 else -10.0,reduced)

func _set_credits(n: int) -> void:
	if n==_last_credits: return
	_last_credits = n
	for i in _works.size():
		_works[i].visible = i<=n

func _pose(t: float,age: float,quiet: bool) -> void:
	if _last==t and _last_impact==age: return
	_last = t
	_last_impact = age
	var wave := 0.0
	_burst.visible = age>=0.0 and age<(.28 if quiet else .18)
	if not quiet and age>=0.0:
		wave = sin(1.55*TAU*age/.5)*exp(-age*6.3)*(1.0-smoothstep(.38,.5,age))
	_dummy.basis = Basis(RIGHT,-.294*wave)
	_burst.scale = Vector3.ONE*(.7 if quiet else lerpf(.38,1.28,clampf(age/.18,0,1)))
	_rune.basis = Basis(FORWARD,t*.42)
	for i: int in _students.size():
		_study(i,t+(i*1.732))
	for i in _lanterns.size():
		var light := 1.12 if i==1 else 1.52
		_lanterns[i].light_energy = light*(1.0 if quiet else 1.0+.049*sin(t*6.48+i)+.023*sin(t*12.15))

func _study(i: int,t: float) -> void:
	var child := _students[i]
	var quill := _pens[i]
	child.pose(t,0,"sit",0.0)
	child._joints.cup.hide()
	var glance := smoothstep(.64,.96,sin(t*.96))
	child._body.rotation.x = .154-.129*glance
	child._head.rotation = Vector3(.32-.36*glance,.041*sin(t*3.5)+.565*glance,.026*cos(t*3.22))
	# Dip, write, and lift the nib for a glance at the slate. Both arms
	# use the same two-link solve as actual dining, targeting the book.
	var stroke := Vector3(.149+.062*sin(t*2.36),.832+.008*absf(sin(t*7.0)),.17+.029*sin(t*9.4))
	quill.position = stroke.lerp(Vector3(.286,1.027,.09),glance)
	quill.rotation.z = -.16+.135*sin(t*5.84)-.17*glance
	var inverse := child._body.transform.affine_inverse()
	child._reach(inverse*(quill.transform*Vector3(.025,.082,-.036)-child.position))
	child._reach(inverse*(Vector3(-.178,.864,.144)-child.position),-1)

func _hall(k: Kit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 108193
	# Backstage falls away into a second gallery of dark, vaulted stacks.
	k.patch(Vector3(0,-5,0),X*40,Z*40,Color("101324"))
	for i in 110:
		var p := Vector3(rng.randf_range(-18,17),-4.9,rng.randf_range(-15,18))
		k.patch(p,X*.016,Z*.023,Color("646788"))
	k.box(Vector3(0,-.39,0),Vector3(14.95,.718,11.0),DARK)
	for z in range(-11,11):
		var x := -7.456
		while x<7.435:
			var width := minf(7.45-x,rng.randf_range(1.23,2.78))
			if 7.45-x-width<.28: width = 7.45-x
			var tint := OAK.lerp(Color("cf8a5b"),rng.randf_range(.06,.64))
			k.panel(x+width*.5,z*.5+.25,width-.018,.483,-.012,tint)
			k.panel(x+width*.5,z*.5+.028,width-.021,.033,-.009,tint.lightened(.107))
			for dx: float in [.103,width-.103]:
				k.panel(x+dx,z*.5+.17,.04,.041,-.008,DARK)
			var long := rng.randf_range(.35,.72)*width
			k.panel(x+width*.47,z*.5+rng.randf_range(.23,.398),long,.019,-.008,tint.darkened(.12))
			x+=width
	# Front cutaway is a narrow leather-edged sill. All desks and bookcases
	# except Tavi's station are beyond the walkable perimeter.
	for wall in 2:
		var front := X if wall==0 else Z
		var wide := Z if wall==0 else -X
		var length := 11.0 if wall==0 else 15.0
		var dist := 7.46 if wall==0 else 5.48
		# Recess the north and west galleries behind the seating line so
		# pupils can lean back without intersecting the window mullions.
		var base := -front*(dist+.52)-wide*.26*(1 if wall==0 else -1)
		length+=.52
		k.box(base+front*.317-Y*.326,wide.abs()*length+front*.669+Y*.624,HEART)
		k.box(base+Y*1.873,wide.abs()*length+front*.208+Y*3.83,Color("6f4c56"))
		k.box(base+front*.104+Y*.368,wide.abs()*length+front*.149+Y*.756,DARK)
		for h: float in [.117,.74,3.45,3.82]:
			k.box(base+Y*h+front*.142,wide.abs()*length+front*.211+Y*.143,HEART)
			k.box(base+Y*(h+.052)+front*.225,wide.abs()*length+front*.093+Y*.031,BRASS)
		var bays := 5 if wall==0 else 7
		var spacing := length/bays
		for i in bays+1:
			var point := base+wide*(-length*.5+spacing*i)+front*.22
			k.box(point+Y*1.825,Vector3(.219,3.79,.215),DARK)
			for h: float in [.32,2.62,3.41]:
				k.box(point+Y*h,Vector3(.298,.099,.294),BRASS)
			if i%2==1:
				var p := point+Y*2.454+front*.311
				k.beam(p+Y*.224-front*.252,p+Y*.224,.035,BRASS)
				k.tube(p+Y*.118,p+Y*.235,.158,.038,BRASS,6)
				k.tube(p-Y*.136,p-Y*.184,.138,.046,BRASS,6)
				k.neon(p-Y*.139,p+Y*.128,.099,IVORY)
				k.glint(p,AMBER,.604)
				k.halo(p+front*.083,wide*.841,Y*1.037,AMBER,.198)
			if i>0 and i<bays and i%2==0:
				var pin := point+Y*3.51+front*.449
				k.beam(pin-wide*.326,pin+wide*.326,.038,GOLD)
				k.beam(pin,pin-front*.437,.046,BRASS)
				var point_a := pin-Y*1.339
				k.quad(pin-wide*.242,pin+wide*.242,point_a+wide*.242,point_a-wide*.242,CLOTH)
				k.tri(point_a-wide*.242,point_a+wide*.242,point_a-Y*.226,CLOTH)
				var insignia := pin-Y*.671+front*.019
				k.patch(insignia,wide*.154+Y*.245,wide*.154-Y*.245,GOLD)
				k.patch(insignia+front*.007,wide*.112+Y*.181,wide*.112-Y*.181,HEART)
				k.patch(insignia+front*.012,wide*.021,Y*.138,IVORY)
			if i==bays: continue
			var center := point+wide*spacing*.5
			if i%2==0:
				_window(k,center,front,wide)
			else:
				_stacks(k,center,front,wide,rng)
		base = -front*dist
		length-=.52
		k.box(-base-Y*.234,wide.abs()*length+front*.297+Y*.565,HEART)
		k.box(-base+Y*.034,wide.abs()*length+front*.327+Y*.103,OAK)
		k.box(-base-Y*.323+front*.157,wide.abs()*length+front*.054+Y*.045,BRASS)
		for i in bays:
			var pier := -base+wide*((i+.5)*spacing-length*.5)
			k.box(pier-Y*.544,Vector3(.393,1.24,.393),DARK)
			k.box(pier-Y*.063,Vector3(.42,.109,.417),BRASS)
			k.glow(pier+Y*.033,Vector3(.19,.114,.188),AMBER)
			k.glint(pier+Y*.144,AMBER,.41)
	# Raised step and carpet give a visible return to the square.
	k.panel(0,4,1.33,1.18,.012,HEART)
	for i in 3:
		var p := GATE+Y*.024+Z*(i-1)*.276
		k.line(p-X*.334-Z*.18,p,.067,GOLD)
		k.line(p,p+X*.334-Z*.18,.067,GOLD)
	for side: float in [-1,1]:
		k.panel(side*.61,4,.031,1.18,.014,BRASS)

func _window(k: Kit,p: Vector3,f: Vector3,w: Vector3) -> void:
	var c := p+Y*1.79
	k.box(c,w.abs()*1.72+Y*1.931+f*.147,DARK)
	c += f*.083
	k.patch(c,w*.735,Y*.841,Color("2b457a"))
	k.patch(c-Y*.381,w*.72,Y*.454,Color("4469a2"))
	var crown := c+Y*.838
	for i in 12:
		var a := i*PI/12
		var b := (i+1)*PI/12
		var u := (w*cos(a)+Y*sin(a))*.748
		var v := (w*cos(b)+Y*sin(b))*.748
		k.lit.tri(crown,crown+u,crown+v,INDIGO)
		k.beam(crown+u,crown+v,.057,DARK)
		if i%3==1: k.neon(crown+f*.012,crown+u+f*.012,.016,GOLD)
	k.lit.tube([crown,crown+f*.035],[.202,.202],GOLD,14)
	k.lit.tube([crown+w*.067+Y*.067+f*.041,crown+w*.067+Y*.067+f*.047],[.176,.176],INDIGO,14)
	for d: float in [-.754,-.28,.28,.754]:
		k.box(c+w*d+f*.025,w.abs()*.057+Y*1.796+f*.071,INK)
	for h: float in [-.69,-.204,.399,.827]:
		k.box(c+Y*h+f*.033,w.abs()*1.564+Y*.042+f*.053,DARK)
	for i in 9:
		var a := c+w*((i%3)-1)*.489+Y*(i%4-1.36)*.365+f*.013
		k.patch(a,(w+Y)*.027,(w-Y)*.027,IVORY)
	k.halo(c+f*.162,w*1.14,Y*1.62,FROST,.118)
	k.halo(p+f*1.79+Y*.034,w*.787,f*2.07,FROST,.161)

func _stacks(k: Kit,p: Vector3,f: Vector3,w: Vector3,rng: RandomNumberGenerator) -> void:
	k.box(p+Y*1.69,w.abs()*1.88+f*.211+Y*3.263,DARK)
	for shelf in 5:
		var start := p+Y*(.254+shelf*.6)+f*.212
		k.box(start,w.abs()*1.904+f*.335+Y*.091,OAK)
		var x := -.85
		while x<.74:
			var width := rng.randf_range(.101,.208)
			var h := rng.randf_range(.318,.52)
			var pos := start+w*(x+width*.5)+Y*(.042+.5*h)
			k.box(pos,w.abs()*(width-.012)+Y*h+f*.242,BOOKS[rng.randi_range(0,5)])
			k.patch(pos+Y*h*.27+f*.124,w*width*.405,Y*.017,BRASS)
			x+=width

func _inlay(k: Kit) -> void:
	var center := Z*.46
	# Edge binding and gold stitch work lead from the stair to the book.
	k.panel(0,3.55,1.62,3.915,-.006,HEART)
	for s: float in [-1,1]:
		k.panel(s*.734,3.55,.044,3.91,-.004,BRASS)
		k.panel(s*.598,3.55,.024,3.91,-.004,BRASS)
		for n in 10:
			var knot := Vector3(s*.665,-.002,2.39+.31*n)
			k.patch(knot,(X+Z)*.045,(X-Z)*.045,GOLD)
	# Brass fretwork repeats around the two outer teaching bays.
	for pos: Vector3 in [BOARD,DUMMY]:
		for d in 8:
			var ray := X.rotated(Y,d*PI*.25)
			var near := pos+ray*1.087
			var perp := ray.cross(Y)
			k.line(near-perp*.077,near+ray*.115,.031,BRASS)
			k.line(near+perp*.077,near+ray*.115,.031,BRASS)
	k.tube(center-Y*.031,center,1.84,1.84,INDIGO,48)
	k.ring(center+Y*.002,1.795,.064,BRASS)
	k.ring(center+Y*.003,1.54,.026,GOLD)
	k.ring(center+Y*.003,1.441,.051,TEAL)
	k.ring(center+Y*.003,1.19,.034,BRASS)
	for i in 24:
		var unit := X.rotated(Y,TAU*i/24)
		var side := unit.cross(Y)
		var p := center+Y*.008
		k.line(p+unit*1.552,p+unit*1.698,.018,BRASS)
		if i%3==0:
			k.patch(p+unit*1.642,(unit+side)*.065,(unit-side)*.065,IVORY)
		if i%2==0:
			var h := 1.376 if i%6==0 else 1.045
			var a := p+unit*.664
			k.tri(a,a+side*.122,p+unit*h,GOLD)
			k.tri(a,a-side*.122,p+unit*h,BRASS)
	# Open book emblem inlaid in the rug, crossed by the north-south runner.
	for sign_x: float in [-1,1]:
		var paper := center+Y*.009-Z*.333
		var edge := X*sign_x*.55
		k.quad(paper,paper+edge-Z*.122,paper+edge+Z*.611,paper+Z*.722,BRASS)
		var page := paper+Y*.004+X*.014*sign_x
		k.quad(page,page+edge*.84-Z*.09,page+edge*.84+Z*.577,page+Z*.642,IVORY)
		for i in 3:
			var at := page+Y*.004+Z*(.141+i*.122)
			k.line(at+edge*.115,at+edge*.714-Z*.065,.027,TEAL)
	for pos: Vector3 in [DUMMY,BOARD,TAVI]:
		var tint := GLOW if pos==BOARD else GOLD
		k.ring(pos+Y*.006,.987,.078,DARK)
		for i in 4:
			k.arc(pos+Y*.011,.962,.027,i*PI*.5+.073,(i+1)*PI*.5-.073,tint)
		k.light_pool(pos,tint,1.121,1.083,.176)

func _desk(k: Kit) -> void:
	for s: float in [-1,1]:
		for z: float in [.051,.466]:
			k.box(Vector3(.482*s,.384,z),Vector3(.084,.768,.084),HEART)
			k.box(Vector3(.482*s,.097,z),Vector3(.104,.097,.105),BRASS)
	k.box(Vector3(0,.704,.243),Vector3(1.149,.109,.638),HEART)
	k.box(Vector3(0,.763,.239),Vector3(1.176,.054,.689),OAK)
	k.box(Vector3(0,.572,.444),Vector3(1.072,.235,.074),HEART)
	k.box(Vector3(0,.598,.493),Vector3(.973,.046,.052),BRASS)
	k.tube(Y*.052-Z*.325,Y*.441-Z*.325,.12,.077,OAK)
	k.tube(Y*.421-Z*.325,Y*.495-Z*.325,.286,.261,CLOTH,10)
	k.box(Vector3(.015,.81,.181),Vector3(.542,.04,.344),IVORY)
	for j in 4: k.panel(-.111,.09+.051*j,.192,.013,.831,INDIGO)
	k.panel(.012,.181,.022,.336,.832,BRASS)
	for i in 3:
		var p := Vector3(.426,.829+.082*i,.359)
		k.box(p,Vector3(.237,.079,.287),BOOKS[(i+1)%5],Y*(i-1)*.25)
		k.box(p+X*.016,Vector3(.228,.049,.279),IVORY,Y*(i-1)*.25)
	var lamp := Vector3(-.423,.802,.337)
	k.tube(lamp,lamp+Y*.075,.142,.098,BRASS)
	k.tube(lamp+Y*.075,lamp+Y*.178,.047,.028,OAK)
	k.neon(lamp+Y*.16,lamp+Y*.404,.089,IVORY)
	k.tube(lamp+Y*.408,lamp+Y*.523,.169,.042,BRASS)
	k.glint(lamp+Y*.30,AMBER,.461)
	k.halo(lamp+Y*.051,X*.79,Z*.58,AMBER,.273)

func _quill(k: Kit) -> void:
	var point := Vector3(.146,.374,-.155)
	k.tube(Vector3.ZERO,point,.009,.013,BRASS,5)
	var c := point*.63
	var plume := Vector3(-.043,.014,.037)
	k.quad(point*.33,c+plume,point*1.184,c-plume,IVORY)

func _frame(k: Kit) -> void:
	for side: float in [-1,1]:
		k.box(RIGHT*side*.3+Y*.098,Vector3(.183,.165,.859),HEART,Y*.78)
		k.tube(RIGHT*side*.357+Y*.11,Y*.429,.052,.043,OAK,7)
	k.tube(Y*.066,Y*.415,.202,.121,BRASS)
	k.tube(Y*.239,Y*.319,.193,.188,INK)

func _target(k: Kit) -> void:
	k.tube(Vector3.ZERO,Y*1.248,.112,.08,DARK)
	k.tube(Y*.697-RIGHT*.717,Y*.697+RIGHT*.717,.093,.095,OAK)
	for i in 5:
		var p := Y*(.237+i*.152)
		k.tube(p,p+Y*.152,.254,.263 if i<3 else .238,Color("d9a156").darkened(.024*i),9)
		k.tube(p,p+Y*.032,.263,.264,HEART,9)
	for side: float in [-1,1]:
		k.tube(Y*.697+RIGHT*side*.499,Y*.697+RIGHT*side*.739,.131,.138,CLOTH,9)
		for j in 2:
			var p := Y*.697+RIGHT*side*(.528+.152*j)
			k.tube(p,p+RIGHT*side*.034,.144,.144,BRASS,9)
	k.pot(Y*1.162,Vector3(.239,.233,.238),Color("d9a156"))
	k.tube(Y*1.191,Y*1.28,.267,.238,INK)
	k.tube(Y*1.26,Y*1.41,.258,.104,Color("768395"))
	k.tube(Y*1.393,Y*1.49,.078,.022,BRASS,8)
	for side: float in [-1,1]:
		var eye := Y*1.23+FORWARD*.247+RIGHT*side*.088
		k.patch(eye,RIGHT*.045,Y*.024,GOLD)
	for i in 5:
		var p := Y*.666+FORWARD*(.213+i*.028)
		var r := [.403,.375,.293,.218,.112][i] as float
		k.tube(p,p+FORWARD*.029,r,r,[BRASS,CLOTH,IVORY,CLOTH,BRASS][i],16)

func _contact(k: Kit) -> void:
	for i in 9:
		var angle := TAU*i/9
		var d := RIGHT*cos(angle)+Y*sin(angle)
		var axis := d.cross(FORWARD)
		k.lit.tri(d*.086+axis*.061,d*.086-axis*.061,d*(.46+.23*(i%2)),IVORY if i%2 else GOLD)
	k.glint(Vector3.ZERO,GOLD,.728)

func _board(k: Kit) -> void:
	for side: float in [-1,1]:
		var post := RIGHT*.61*side
		k.box(post+Y*1.107,Vector3(.096,2.22,.118),OAK,Y*.785)
		k.box(post+Y*.054,Vector3(.154,.105,.595),HEART,Y*.785)
		k.box(post+Y*2.161,Vector3(.178,.132,.122),BRASS,Y*.785)
	k.box(Y*1.476,Vector3(1.856,1.463,.128),HEART,Y*.785)
	k.box(Y*1.476+FORWARD*.059,Vector3(1.749,1.351,.072),Color("133c43"),Y*.785)
	k.box(Y*.763+FORWARD*.147,Vector3(1.881,.089,.23),OAK,Y*.785)
	for side: float in [-1,1]:
		for i in 4:
			var p := Y*(1.15+.182*i)+RIGHT*side*.719+FORWARD*.105
			k.patch(p,RIGHT*.083,Y*.009,IVORY)
			k.patch(p+Y*.046-RIGHT*.021,RIGHT*(.041+i*.009),Y*.008,IVORY)
		var chalk := Y*.837+RIGHT*.491*side+FORWARD*.219
		k.tube(chalk,chalk+RIGHT*.176,.021,.021,IVORY,5)
	k.halo(Y*1.557+FORWARD*.122,RIGHT*.863,Y*.668,GLOW,.275)
	# Mathematical diagrams stay fixed while the compass turns.
	for i in 6:
		var d := RIGHT*cos(i*TAU/6)+Y*sin(i*TAU/6)
		var v := RIGHT*cos((i+2)*TAU/6)+Y*sin((i+2)*TAU/6)
		var center := Y*1.562+FORWARD*.119
		k.neon(center+d*.473,center+v*.473,.01,IVORY)

func _sigil(k: Kit) -> void:
	for i in 24:
		var d := RIGHT*cos(i*PI/12)+Y*sin(i*PI/12)
		var v := RIGHT*cos((i+1)*PI/12)+Y*sin((i+1)*PI/12)
		k.lit.quad(d*.522,v*.522,v*.495,d*.495,GLOW)
		if i%4==0:
			k.patch(d*.506,(d+FORWARD.cross(d))*.037,(d-FORWARD.cross(d))*.037,GOLD)
	k.lit.quad(-Y*.272,-RIGHT*.118,Y*.272,RIGHT*.118,GLOW)
	k.lit.quad(-Y*.197+FORWARD*.01,-RIGHT*.071+FORWARD*.01,Y*.197+FORWARD*.01,RIGHT*.071+FORWARD*.01,INDIGO)
	k.glint(FORWARD*.016,GLOW,.414)

func _cart(k: Kit,chapter: int) -> void:
	# Each day signed off adds a part to the model over the gallery workbench.
	match chapter:
		0:
			k.box(Y*.254,Vector3(.956,.421,2.273),DARK)
			k.box(Y*.466,Vector3(.98,.063,2.34),OAK)
			k.box(Y*.512,Vector3(.741,.027,1.802),Color("47718a"))
			for i in 6:
				k.patch(Y*.528+X*(i*.121-.3),X*.006,Z*.851,FROST.darkened(.33))
			for i in 10:
				k.patch(Y*.528+Z*(i*.181-.81),Z*.005,X*.374,FROST.darkened(.31))
		1:
			var center := Y*.811-Z*.36
			k.tube(center-X*.407,center+X*.407,.035,.035,INK,6)
			for side: float in [-1,1]:
				var o := center+X*.359*side
				for i in 14:
					var a := Vector3(0,cos(TAU*i/14),sin(TAU*i/14))
					var b := Vector3(0,cos(TAU*(i+1)/14),sin(TAU*(i+1)/14))
					k.tube(o+a*.237,o+b*.237,.028,.028,OAK,5)
					if i%2==0: k.beam(o,o+a*.231,.014,BRASS)
				k.pot(o,Vector3.ONE*.060,BRASS,7)
		2:
			for d: float in [-1,1]:
				k.tube(Vector3(.248*d,.82,-.845),Vector3(.248*d,.926,1.08),.021,.036,OAK,6)
				k.tube(Vector3(.248*d,.913,.889),Vector3(.248*d,.926,1.09),.043,.043,HEART,6)
		3:
			k.tube(Y*.854-Z*.775,Y*1.329-Z*.775,.031,.03,INK,7)
			k.tube(Y*1.314-Z*.775,Y*1.314-Z*.564,.022,.021,BRASS,7)
			k.tube(Y*1.155-Z*.564,Y*1.30-Z*.564,.112,.028,GOLD,8)
			k.pot(Y*1.13-Z*.564,Vector3.ONE*.033,BRASS,6)
		4:
			for i in 6:
				k.box(Vector3(0,.887,.163*i-.714),Vector3(.60,.052,.151),OAK.lightened(.09*(i%2)))
			k.box(Y*.955-Z*.652,Vector3(.526,.109,.244),IVORY)
		5:
			k.box(Y*.966-Z*.17,Vector3(.592,.092,.553),CLOTH)
			k.box(Y*1.018-Z*.17,Vector3(.35,.022,.091),IVORY)
			k.box(Y*1.019-Z*.17,Vector3(.089,.023,.389),IVORY)
			k.neon(Y*1.068+Z*.338,Y*1.273+Z*.338,.075,AMBER)
			k.glint(Y*1.186+Z*.338,AMBER,.301)
