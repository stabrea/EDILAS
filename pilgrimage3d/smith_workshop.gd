extends RefCounted
## Fixtures share the smith's local frame. Water level, coal bed and the
## bare slat on the stock rack are the contact surfaces for the moving steel.
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const WOOD := ["93512f","80432d","a66039","875032"]
const IRON := "383c48"
const COPPER := "d58b4c"

static func build(m: Ink, id: String) -> void:
	match id:
		"trough": _trough(m)
		"coals": _coals(m)
		"rack": _rack(m)
		"gauntlet": _gauntlet(m)
		"bracer": _bracer(m)
		"steam": _steam(m)
		"hilt": _hilt(m)
		"whetstone": _whetstone(m)
		"bench": _stand(m,.18,.46,.815,false)
		"cradle": _stand(m,.2,.59,.78,true)
		_: push_error("Unknown forge fixture "+id)

static func _trough(m: Ink) -> void:
	# A raised coopered bath on a pair of timber saddles.
	for side: float in [-1.,1.]:
		var z := side*.315
		m.box(Vector3(0,.272,z),Vector3(.414,.06,.08),"613826")
		for foot: float in [-1.,1.]:
			m.box(Vector3(.146*foot,.121,z),Vector3(.078,.242,.08),WOOD[1])
		for i: int in 10:
			m.box(Vector3(.18*side,.546,(i-4.5)*.084),Vector3(.03,.488,.084),WOOD[i%4])
		for i: int in 4:
			m.box(Vector3((i-1.5)*.0975,.546,.435*side),Vector3(.0975,.488,.03),WOOD[(i+2)%4])
		for y: float in [.36,.706]:
			m.box(Vector3(.2*side,y,0),Vector3(.012,.045,.92),IRON)
			m.box(Vector3(0,y,.455*side),Vector3(.388,.045,.012),IRON)
			for end: float in [-1.,1.]:
				var pin := Vector3(.205*side,y,.372*end)
				m.rod(pin,pin+Vector3.RIGHT*.008*side,.012,.008,COPPER,4)
	m.box(Vector3(0,.317,0),Vector3(.33,.03,.84),"633b2d")
	m.box(Vector3(0,.747,0),Vector3(.33,.016,.84),"2e8d95")
	# Broken skylight reflections, leaving the long central channel clear.
	for i: int in 8:
		var p := Vector3(.109*cos(i*3.0),.7555,.094*(i-3.5))
		m.tri(p-Vector3.BACK*.038,p+Vector3.RIGHT*.012,p+Vector3.BACK*.03,Color("98daca"))

static func _coals(m: Ink) -> void:
	# Splayed tripod under a flared cast bowl with a rolled rim.
	for i: int in 3:
		var axis := Vector3(cos(i*TAU/3),0,sin(i*TAU/3))
		var foot := axis*.155
		var neck := axis*.096+Vector3.UP*.63
		m.rod(foot,foot+Vector3.UP*.034,.033,.025,IRON,6)
		m.rod(foot+Vector3.UP*.028,neck,.017,.024,"545462",6)
		m.rod(foot.lerp(neck,.37),Vector3.UP*.31,.012,.017,IRON,4)
	m.loft([[.616,.117,.117,0,0],[.643,.139,.139,0,0],[.747,.186,.186,0,0]],Color(IRON),12)
	m.rod(Vector3.UP*.728,Vector3.UP*.753,.19,.19,"8d6047",12)
	m.rod(Vector3.UP*.753,Vector3.UP*.763,.169,.165,"ff5a14",12)
	for i: int in 10:
		var a := TAU*i/10
		var edge := Vector3(.141*cos(a),.77,.141*sin(a))
		m.box(edge,Vector3(.067,.039,.076),"5c322c" if i%2 else "392832",Vector3(.15,-a,.16*sin(i)))
	for i: int in 5:
		var a := TAU*i/5
		var x := .083*cos(a)
		var z := .083*sin(a)
		m.box(Vector3(x,.779,z),Vector3(.079,.032,.073),"fff078" if i%2 else "ffa22d",Vector3(0,-a,0))
		var h := .843+.032*sin(3.7*i)
		m.loft([[.779,.027,.023,x,z],[.805,.019,.016,x+.009,z],
			[h,.001,.001,x-.013,z+.011]],Color("ff6c1c" if i%2 else "ffc13d"),5)

static func _rack(m: Ink) -> void:
	for side: float in [-1.,1.]:
		var x := side*.133
		for end: float in [-1.,1.]:
			var z := end*.087
			m.box(Vector3(x,.361,z),Vector3(.046,.722,.049),WOOD[1])
			m.box(Vector3(x,.044,z),Vector3(.052,.048,.055),IRON)
		m.box(Vector3(x,.741,0),Vector3(.049,.038,.25),WOOD[0])
		m.box(Vector3(0,.66,side*.115),Vector3(.316,.061,.017),WOOD[2])
		m.box(Vector3(0,.213,side*.085),Vector3(.31,.04,.03),"643824")
		for end: float in [-1.,1.]:
			var nail := Vector3(x,.66,.123*end)
			m.rod(nail,nail+Vector3.BACK*.007*end,.009,.005,COPPER,5)
	for i: int in 4:
		m.box(Vector3(0,.78,(i-1.5)*.0625),Vector3(.36,.04,.061),WOOD[i])
	# Two lower billets and a third over the seam. The front is kept free.
	for i: int in 3:
		var bar := Vector3(.011*sin(i*4),.855 if i==2 else .818,[-.09,-.032,-.061][i])
		m.box(bar,Vector3(.277,.036,.055),"505766")
		m.box(bar+Vector3.UP*.018,Vector3(.272,.002,.042),"99a7b3")

static func _steam(m: Ink) -> void:
	# Curved, tapering ribbons and small clouds share one translucent surface.
	for side: float in [-1.,1.]:
		m.tube([Vector3(.031*side,0,0),Vector3(.022*side,.046,.02),
			Vector3(.055*side,.099,-.013),Vector3(.023*side,.153,-.02),
			Vector3(.079*side,.221,.018)],[.009,.022,.031,.019,.002],Color("e9fbff"),6)
	for i: int in 5:
		var p := Vector3(.048*sin(i*2.1),.057+.032*i,.037*cos(i*3.7))
		m.oval(p,Vector3(.041,.049,.041)*(1.+.09*i),"d1eef4",7,4)

static func _hilt(m: Ink) -> void:
	const GOLD := "f9c05a"
	# Bound leather grip, a faceted pommel and brass collars.
	m.rod(Vector3.LEFT*.091,Vector3.RIGHT*.088,.019,.021,"482a2c",9)
	for i: int in 6:
		var x := i*.022-.065
		m.rod(Vector3.RIGHT*x,Vector3.RIGHT*(x+.007),.021,.021,"935038",8)
	for side: float in [-1.,1.]:
		m.rod(Vector3.RIGHT*.072*side,Vector3.RIGHT*.088*side,.023,.024,GOLD,9)
	m.oval(Vector3(-.108,0,0),Vector3(.032,.028,.034),COPPER,8,4)
	m.rod(Vector3(-.108,-.031,0),Vector3(-.108,.031,0),.017,.017,GOLD,8)
	# The quillons sweep toward the tip, with a turquoise inset on each face.
	m.tube([Vector3(.114,0,-.104),Vector3(.095,0,-.061),Vector3(.095,0,0),
		Vector3(.095,0,.061),Vector3(.114,0,.104)],[.009,.012,.02,.012,.009],Color(GOLD),8)
	m.box(Vector3(.095,0,0),Vector3(.042,.046,.044),COPPER,Vector3(0,PI/4,0))
	m.rod(Vector3(.095,-.026,0),Vector3(.095,.026,0),.013,.013,"2ad5bc",6)
	for side: float in [-1.,1.]:
		m.oval(Vector3(.114,0,.104*side),Vector3.ONE*.011,GOLD,6,3)

static func _whetstone(m: Ink) -> void:
	# Pale coarse grit and a dark finishing side divided by a narrow seam.
	m.box(Vector3(0,-.016,0),Vector3(.12,.028,.065),"acc2c4")
	m.box(Vector3.ZERO,Vector3(.119,.004,.064),"b78454")
	m.box(Vector3(0,.016,0),Vector3(.12,.028,.065),"495463")
	for i: int in 5:
		var p := Vector3(.019*(i-2),.03,0)
		m.tri(p+Vector3(-.008,.0003,-.022),p+Vector3(.008,.0003,.024),
			p+Vector3(.013,.0003,.02),Color("647180"))

static func _stand(m: Ink, width: float, depth: float, height: float, cradle: bool) -> void:
	var leg := height-.045
	var span := depth*.38
	for side: float in [-1.,1.]:
		var z := span*side
		m.box(Vector3(0,leg*.5,z),Vector3(.071,leg,.073),WOOD[1])
		m.box(Vector3(0,.022,z),Vector3(width,.044,.098),WOOD[0])
		m.box(Vector3(0,leg-.029,z),Vector3(width*.94,.058,.069),WOOD[2])
		m.box(Vector3(0,leg-.076,z),Vector3(.08,.033,.08),IRON)
		m.box(Vector3(width*.25*side,height-.0225,0),Vector3(width*.5,.045,depth),WOOD[2 if side>0 else 0])
		if cradle:
			m.box(Vector3((width*.5-.01)*side,height+.021,0),Vector3(.02,.042,depth),WOOD[1])
			for end: float in [-1.,1.]:
				var stud := Vector3((width*.5-.01)*side,height+.042,span*end)
				m.rod(stud,stud+Vector3.UP*.003,.007,.005,COPPER,6)
	m.box(Vector3(0,.278,0),Vector3(.038,.05,2.*span),WOOD[3])

# The gloved fist turns with the handle. The forearm still follows elbow IK,
# ending in a round cuff so the hand can pronate without twisting the sleeve.
static func _gauntlet(m: Ink) -> void:
	m.finish_type = m.HIDE
	m.loft([[-.046,.014,.015,.011,-.025],[-.039,.025,.026,.012,-.023],
		[.008,.027,.028,.014,-.019],[.034,.022,.024,.015,-.014],
		[.041,.015,.02,.014,-.013]],Color("673724"),10)
	m.oval(Vector3(.03,-.004,-.002),Vector3(.017,.045,.028),"865336",8,4)
	for i in 4:
		var row := .031-i*.021
		var r := .012-.0006*i
		var k := .002*i
		# Knuckle, two flexed joints, then the pad on the far side.
		m.tube([Vector3(.03,row,.007),Vector3(.024,row,.026-k),
			Vector3(-.003,row,.034-k),Vector3(-.023,row,.022-k),
			Vector3(-.028,row-.002,.001)],[r+.002,r,r,r-.001,r-.003],
			Color("ac7140").darkened(.06*i),7)
	m.tube([Vector3(.023,.018,-.028),Vector3(.007,.039,-.029),
		Vector3(-.022,.044,-.023),Vector3(-.036,.031,-.004),
		Vector3(-.025,.012,.028)],[.018,.016,.014,.013,.01],Color("9c5d38"),8)
	# Back of hand reinforces the seam. Keep the fingertips bare of rivets.
	m.tube([Vector3(.038,-.031,-.014),Vector3(.047,.001,-.007),
		Vector3(.041,.027,-.005)],[.002],Color("d69a5b"),5)

static func _bracer(m: Ink) -> void:
	m.finish_type = m.HIDE
	m.loft([[-.267,.027,.034,0,.024],[-.219,.037,.04,0,.02],
		[-.157,.044,.047,.005,.013],[-.086,.054,.059,.004,.005],
		[-.04,.056,.057,0,-.002],[.02,.04,.04,0,-.012]],Color("62382a"),10)
	for y:float in [-.229,-.094]:
		var r:=.037 if y<-.16 else .056
		m.finish_type=m.HIDE
		m.loft([[y,r,r+.004,0,-y*.08],[y+.026,r+.003,r+.006,0,-y*.08]],Color("362429"),10)
		m.finish_type=m.BRASS
		m.box(Vector3(r+.003,y+.011,-y*.08),Vector3(.007,.016,.02),"d5a059")
