extends RefCounted
## Adult residents use the pilgrim's facial landmarks. Measurements are in metres.
const Ink=preload("res://pilgrimage3d/figure_mesh.gd")
const Face=preload("res://pilgrimage3d/hero_face.gd")
const TEA:="493129"
const BOOT:="3f2928"
const BRONZE:="c38a46"
const CORD:="e2ad66"
const NPC:={
	"marcus":[55,0,3,2],"lily":[25,3,0,1],"elena":[38,3,0,1],"martha":[44,2,0,1],
	"garrett":[42,1,2,2],"eldric":[66,0,3,0],"silas":[39,0,1,0],"rosalind":[30,0,0,1],
	"harold":[52,1,3,2],"thomas":[58,0,2,0],"rowan":[29,1,1,0],"server":[23,3,0,1],
	"cleaner":[39,2,0,0],"local_florist":[28,2,0,1],"local_woodman":[52,1,3,2]
}

const Motion = preload("res://pilgrimage3d/face_motion.gd")

# Nose projection, cheek breadth, chin height and brow arch in mm.
# Preserve these landmarks across work clothes and seated or walking poses.
const PROFILE := {
	"marcus": Vector4(4.,3.,-4.,-1.5), "garrett": Vector4(-4.,5.,2.,-2.),
	"lily": Vector4(-3.,2.,3.,2.), "elena": Vector4(1.,-2.,-2.,3.),
	"martha": Vector4(-1.,5.,4.,1.), "eldric": Vector4(6.,-3.,-5.,2.),
	"silas": Vector4(3.,-2.,-1.,-1.), "rosalind": Vector4(-2.,-1.,1.,1.5),
	"harold": Vector4(1.,4.,2.,.6), "rowan": Vector4(-1.,-2.,-3.,-1.2)
}

static func _profile(m: Ink,id: String,anchors: Dictionary) -> void:
	var seed_id := id.hash()
	var shape: Vector4 = PROFILE.get(id,Vector4(posmod(seed_id,9)-4,posmod(seed_id>>4,7)-3,
			posmod(seed_id>>8,9)-4,posmod(seed_id>>12,5)-2))
	var parts: Array = anchors.parts
	for i in anchors.skull_end:
		var p := m._verts[i]*1000.
		if p.z<40. or p.y>27.:
			continue
		p.z += shape.x*smoothstep(128.,154.,p.z)*smoothstep(9.,38.,-p.y)
		p.y += shape.z*smoothstep(106.,147.,-p.y)
		p.x += signf(p.x)*shape.y*smoothstep(45.,89.,absf(p.x))*exp(-pow((p.y+49.)/31.,2.))
		m._verts[i] = p*.001
	var tint: Color = [Color("9d7049"),Color("607066"),Color("746451"),Color("77432a")][posmod(seed_id,4)]
	for offset: int in [0,6]:
		for i in range(parts[offset+3],parts[offset+4]):
			var outer := smoothstep(.019,.071,absf(m._verts[i].x))
			m._verts[i].y += shape.w*.001*(outer+.36)
		# Seven rim segments and their centre, followed by the pupil.
		for i in range(parts[offset+2]+8,parts[offset+2]+16):
			m._colors[i] = m._colors[i].lerp(tint,.49)

static func face(m:Ink,id:String,spec:Array)->Dictionary:
	var anchors := {}
	var role:String=spec[4]
	var slim:=role in ["flowers","doctor","glasses","apron"]
	var look:Array=NPC.get(id,[32+posmod(id.hash(),15),posmod(id.hash(),4),0 if slim else 1,1 if slim else 0])
	var accent:String=spec[1]
	m.skin=Color(spec[3]).lerp(Color("#975242"),.13)
	m.hair=Color(spec[2]).darkened(.12)
	m.scarf=Color(accent)
	m.base=Color(spec[0])
	m.cloth=Color(spec[0]).darkened(.23)
	m.trim=Color(TEA)
	Face.build(m,{"distant":id in ["Toma","Mina","Suri","Florist","Porter"],"resident":id not in ["Toma","Mina","Suri","Florist","Porter"],"hair":look[1],"beard":look[2],"body":look[3],"hood":2 if role=="hood" else 1,
			"accessory":1 if role in ["flowers","doctor"] else 0},false,look[0],[],anchors)
	_profile(m,id,anchors)
	# Scale the sculpt from the eye plane about the neck pivot. The lip
	# in actor space stays at (0,-.077,.208), shared with both utensils.
	var width:float=[.793,.746,.828][look[3]]
	var scale:=Vector3(width,.875,.914)
	anchors.scale = scale
	anchors.shift = Vector3(0,0,.0947)
	for i in m._verts.size():
		m._verts[i]=m._verts[i]*scale+anchors.shift
		m._normals[i]=(m._normals[i]/scale).normalized()
	if role in ["doctor","glasses","smith"]:
		var goggles:=role=="smith"
		var y:=.068 if goggles else -.008
		var radius:=Vector2(.037,.032) if goggles else Vector2(.028,.021)
		var z:=.207 if goggles else .218
		for side:float in [-1.,1.]:
			var c:=Vector3(side*(.046 if goggles else .037),y,z)
			if goggles:
				m.oval(c,Vector3(.04,.037,.021),"1c3742",10)
				c.z+=.021
			m.ring(c,radius,.005 if goggles else .0028,BRONZE)
			m.rod(c+Vector3(side*radius.x,0,0),Vector3(side*.102,y+.005,.087),.003,.002,TEA,5)
		m.rod(Vector3(-.018,y+.004,z),Vector3(.018,y+.004,z),.003,.003,BRONZE)
	if role in ["wizard","angler","flowers"]:
		var mage:=role=="wizard"
		var crown:String=spec[0] if mage else "b67a39" if role=="angler" else "d5a653"
		m.loft([[.077,.181,.206,0,.079],[.086,.188,.211,0,.079],[.095,.127,.144,0,.079],
			[.143,.12,.14,0,.068],[.195,.091,.103,-.01,.061],[.2,.06,.07,-.012,.057]],Color(crown),16)
		m.loft([[.103,.129,.148,0,.073],[.125,.125,.147,0,.068]],Color(TEA),16)
		m.loft([[.105,.13,.149,0,.073],[.111,.129,.148,0,.071]],Color(CORD),16)
		if mage:
			m.loft([[.16,.117,.133,0,.065],[.262,.073,.082,-.022,.037],[.353,.038,.055,-.062,-.018],
				[.379,.012,.02,-.129,-.029],[.367,.002,.002,-.17,-.037]],Color(crown),12)
		else:
			for i in 3:
				m.rod(Vector3(-.105,.115,.144),Vector3(-.14-i*.014,.24-.023*i,.126),.018,.001,["ac3935","eff4d2","de8035"][i])
	if role in ["guard","forge"]:
		m.loft([[.031,.128,.148,0,.069],[.048,.13,.158,0,.072],[.131,.12,.14,0,.057],[.186,.077,.088,0,.049],[.207,.022,.022,0,.045]],Color("#495968"),16)
		m.loft([[.03,.132,.155,0,.071],[.041,.134,.159,0,.072]],Color(BRONZE),16)
		m.tube([Vector3(0,.201,.078),Vector3(0,.285,.023),Vector3(.027,.261,-.085),Vector3(.03,.132,-.16)],[.024,.051,.039,.005],Color(accent),7)

	# Points at a tapered lock or closed eyelid can coincide after the head
	# is fitted. Leave the original normals intact and omit zero-area caps.
	var valid := PackedInt32Array()
	for i in range(0,m._indices.size(),3):
		var a:=m._indices[i]
		var b:=m._indices[i+1]
		var c:=m._indices[i+2]
		var normal:Vector3=(m._verts[b]-m._verts[a]).cross(m._verts[c]-m._verts[a])
		if normal.length_squared()>0.0:
			valid.append(a)
			valid.append(b)
			valid.append(c)
	m._indices=valid
	return anchors

static func finish_face(m: Ink,anchors: Dictionary) -> ArrayMesh:
	return Motion.bake(m.finish(),anchors)

static func limbs(m:Ink,parts:Dictionary,spec:Array,mobile:bool)->void:
	var role:String=spec[4]
	var plate:=role in ["guard","hunter","forge"]
	var slim:=role in ["doctor","apron","flowers","glasses"]
	var x:=.196 if slim else .216
	var sleeve:=Color(spec[0]).darkened(.11)
	var trim:=Color(spec[1]).darkened(.14)
	var flesh:=Color(spec[3]).lerp(Color("#975242"),.13)
	for side:float in [-1.,1.]:
		var suffix:="_l" if side<0 else "_r"
		m.finish_type=m.WOOL
		m.loft([[-.322,.041,.043,0,-.01],[-.282,.05,.052,0,-.012],[-.24,.053,.058,0,0],
			[-.204,.048,.056,.003*side,.01],[-.115,.064,.074,.006*side,.011],[-.05,.078,.084,0,.003],
			[.025,.076,.079,-.012*side,-.006],[.068,.056,.067,-.022*side,0],[.079,.031,.042,-.029*side,0]],sleeve,10)
		if plate:
			m.finish_type=m.IRON
			for i in 3:
				var h:float=.018-.042*i
				var k:float=.09-.008*i
				m.loft([[h-.038,k,.112,.012*side,0],[h-.023,k+.003,.113,.012*side,0],[h+.02,k-.006,.104,0,0],[h+.061,k*.59,.07,-.017*side,0],[h+.069,.031,.035,-.02*side,0]],Color("607382").darkened(.11*i))
				m.loft([[h-.037,k+.002,.113,.012*side,0],[h-.029,k+.004,.115,.012*side,0]],Color(BRONZE))
		for y:float in [-.194,-.182]:
			m.loft([[y,.059,.067,0,.007],[y+.006,.06,.068,0,.007]],trim,10)
		parts["arm"+suffix]=[Vector3(x*side,.468,0),m.finish()]
		m.finish_type=m.HIDE
		m.loft([[-.237,.028,.032,0,.021],[-.207,.033,.037,0,.019],[-.151,.04,.047,.005*side,.013],
			[-.088,.053,.06,.004*side,.005],[-.041,.056,.057,0,-.002],[.02,.04,.04,0,-.012]],flesh if slim else Color("634031"),10)
		for y:float in [-.207,-.108]:
			var r:=.038 if y<-.16 else .056
			m.loft([[y,r,r+.004,0,-y*.08],[y+.021,r+.002,r+.005,0,-y*.08]],Color(TEA),10)
			m.box(Vector3(side*r,y+.011,-y*.08),Vector3(.008,.016,.021),BRONZE)
		m.loft([[-.314,.022,.037,0,.024],[-.284,.025,.047,0,.026],[-.249,.029,.041,0,.025],[-.224,.025,.031,0,.021]],flesh,10)
		for finger in 4:
			var z:=.057-finger*.02
			var length:float=[.064,.074,.07,.056][finger]
			var root:=Vector3(0,-.301,z)
			m.tube([root,root+Vector3(-side*.005,-length*.51,0),root+Vector3(-side*.018,-length*.83,0),
				root+Vector3(-side*.036,-length*.91,.002)],[.012,.010,.009,.006],flesh,6)
		m.tube([Vector3(-side*.013,-.255,.053),Vector3(-side*.029,-.271,.072),Vector3(-side*.041,-.303,.066),Vector3(-side*.043,-.32,.053)],[.019,.016,.012,.007],flesh,7)
		parts["wrist"+suffix]=[Vector3(0,-.294,0),m.finish()]
		m.finish_type=m.WOOL
		m.loft([[-.349,.064,.066,0,.002],[-.301,.062,.074,0,.017],[-.228,.078,.086,0,.018],[-.132,.094,.106,0,.009],[-.036,.096,.102,0,0],[.047,.089,.09,0,-.012]],Color("302d39"),11)
		if mobile:
			for i in m._verts.size():
				m._verts[i].y*=.39/.326
		parts["leg"+suffix]=[Vector3(.099*side,0 if mobile else -.082,0),m.finish()]
		m.finish_type=m.HIDE
		m.loft([[-.382,.051,.055,0,-.008],[-.331,.049,.06,0,-.008],[-.298,.054,.065,0,-.013],
			[-.264,.048,.059,0,-.012],[-.155,.065,.085,.005*side,-.019],[-.093,.071,.087,0,-.014],[-.042,.065,.076,0,-.003],[.011,.057,.062,0,.004]],Color(BOOT),10)
		m.loft([[-.112,.075,.09,0,-.018],[-.094,.08,.093,0,-.013],[-.065,.076,.089,0,-.009]],Color("653829"),10)
		m.loft([[-.097,.081,.094,0,-.014],[-.087,.08,.095,0,-.014]],Color(BRONZE),10)
		if mobile:
			for i in m._verts.size():
				m._verts[i].y*=.385/.346
			parts["shin"+suffix]=[Vector3(0,-.390,0),m.finish()]
			m.finish_type=m.HIDE
		m.loft([[-.413,.064,.135,0,.056],[-.386,.069,.14,0,.056],[-.355,.064,.125,0,.043],
			[-.332,.056,.089,0,.019],[-.316,.047,.061,0,-.007]],Color("543329"),12)
		m.loft([[-.428,.065,.14,0,.057],[-.407,.067,.143,0,.057]],Color("251d23"),12)
		m.box(Vector3(side*.05,-.31,.026),Vector3(.012,.035,.027),BRONZE)
		if mobile:
			# The ankle is independent of the shin. Its sole is 82 mm below the pivot.
			for i in m._verts.size():
				m._verts[i].y+=.346
			parts["foot"+suffix]=[Vector3(0,-.385,0),m.finish()]
		else:
			parts["shin"+suffix]=[Vector3(0,-.326,0),m.finish()]

static func garment(m:Ink,spec:Array,seated:bool)->void:
	var role:String=spec[4]
	var fitted:=role in ["flowers","doctor","apron","glasses"]
	var armor:=role in ["hunter","forge","guard"]
	var apron:=role in ["doctor","apron","smith","inn"]
	var hem:float=-.045 if seated else (-.294 if fitted or role=="wizard" else -.166)
	var base:=Color(spec[0]).darkened(.11)
	var trim:=Color(spec[1]).darkened(.095)
	var fabric:=Color("#6d4031") if role in ["smith","inn"] else Color("#e2d6b4")
	var waist:=.145 if fitted else .172
	var chest:=.171 if fitted else .208
	var shoulders:=.203 if fitted else .228
	var width:=.246 if fitted else .218
	var skin:=Color(spec[3]).lerp(Color("#975242"),.13)
	m.finish_type=m.HIDE
	# The neck narrows where it joins the underside of the jaw.
	m.loft([[.462,.117,.104,0,-.018],[.525,.089,.077,0,-.021],[.576,.077,.072,0,-.013],[.61,.064,.066,0,-.013],[.668,.063,.064,0,.001],[.707,.075,.066,0,.012]],skin.darkened(.12),14)
	m.finish_type=m.WOOL
	m.loft([[hem,width,.153,0,-.009],[hem+.048,width-.012,.148,0,-.006],[-.018,.186,.138,0,0],[.071,.183,.134,0,0],[.138,waist,.12,0,0],[.192,waist+.008,.126,0,-.004],[.275,chest-.011,.14,0,0],[.37,chest,.15,0,.002],[.426,chest+.004,.138,0,-.003],[.48,shoulders,.114,0,-.014],[.532,.158,.09,0,-.023],[.562,.083,.079,0,-.023]],base,18)
	m.loft([[hem+.006,width+.001,.154,0,-.009],[hem+.019,width,.153,0,-.009]],trim,18)
	for side:float in [-1.,1.]:
		# Side seams and compression folds where the belt gathers the tunic.
		m.tube([Vector3(.028*side,hem,.144),Vector3(.032*side,.014,.14),Vector3(.025*side,.136,.114)],[.005,.005,.004],trim,5)
		for i in 3:
			var y:=.15+i*.027
			m.tube([Vector3(.036*side,y,.116),Vector3(.105*side,y+.023,.1),Vector3(.143*side,y+.053,.061)],[.002,.008,.002],base.lightened(.052),5)
	if armor or role in ["wizard","hood","chain"]:
		m.loft([[hem-.088,.249,.053,0,-.187],[.11,.215,.062,0,-.15],[.412,.205,.065,0,-.117],[.492,.201,.066,0,-.097]],base.darkened(.24),12)
		m.loft([[hem-.063,.25,.055,0,-.187],[hem-.051,.248,.054,0,-.185]],trim,12)
	if apron:
		m.finish_type=m.HIDE if role=="smith" else m.WOOL
		var leather:=Color("#72412c")
		# Wide apron conforms to ribcage, waist, and hem.
		for i in 8:
			var x:=i*.25-1.0
			var rows:=[[hem+.022,.16,.158],[.10,.136,.139],[.271,.124,.148],[.406,.103,.162]]
			for j in 3:
				var v: Array[Vector3]=[]
				for a:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
					var r:Array=rows[j+a.y]
					var u:=x+.25*a.x
					v.append(Vector3(u*r[1],r[0],r[2]-.028*u*u))
				m.quad(v[0],v[1],v[2],v[3],fabric)
		for d:float in [-1.,1.]:
			m.tube([Vector3(.096*d,.39,.137),Vector3(.122*d,.471,.098),Vector3(.108*d,.531,.046),Vector3(.114*d,.549,-.054)],[.012,.013,.015,.014],leather,7)
			m.oval(Vector3(.089*d,.392,.146),Vector3(.008,.008,.005),BRONZE,7,4)
		m.box(Vector3(.023,.203,.15),Vector3(.105,.067,.011),fabric.darkened(.17).to_html(false))
	else:
		m.finish_type=m.HIDE
		m.tube([Vector3(.154,.508,.076),Vector3(.121,.407,.139),Vector3(.017,.291,.155),Vector3(-.1,.207,.103),Vector3(-.178,.119,.029)],[.022,.025,.024,.025,.022],Color("63392b"),7)
		for y in [.265,.328,.397]:
			m.oval(Vector3(0,y,.155),Vector3(.009,.009,.005),BRONZE,7,4)
	m.finish_type=m.WOOL
	m.loft([[.464,.106,.102,0,-.004],[.49,.174,.118,0,-.006],[.523,.146,.114,0,-.005],[.576,.095,.093,0,-.009]],trim.darkened(.18),16)
	m.loft([[.505,.157,.125,0,-.017],[.542,.138,.116,0,-.009],[.559,.122,.114,0,-.005],[.596,.105,.096,0,-.015]],trim,16)
	m.finish_type=m.HIDE
	m.loft([[.067,waist+.022,.148,0,0],[.084,waist+.022,.149,0,0],[.134,waist+.012,.145,0,0]],Color(TEA),16)
	m.loft([[.079,waist+.023,.15,0,0],[.083,waist+.023,.15,0,0]],Color("#97623f"),16)
	m.box(Vector3(waist-.008,.056,.095),Vector3(.081,.103,.059),"5e3a2b",Vector3(.05,.58,0))
	m.box(Vector3(waist+.007,.089,.112),Vector3(.093,.045,.049),"8a5431",Vector3(.18,.58,0))
	m.finish_type=m.BRASS
	m.box(Vector3(0,.102,.151),Vector3(.071,.057,.014),BRONZE)
	m.box(Vector3(0,.102,.16),Vector3(.047,.032,.008),TEA)
	m.box(Vector3(.016,.101,.166),Vector3(.033,.006,.006),CORD)
	m.oval(Vector3(.079,.487,.097),Vector3(.029,.029,.012),BRONZE,10,5)
	m.oval(Vector3(.079,.487,.109),Vector3(.017,.017,.01),"74cfc3",8,4)
