extends RefCounted
## Mammals share a rig, not a silhouette. Sections run from pelvis to nose.
## The same rest lengths drive the mesh and the animated elbow and stifle.
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const INK := "15131c"
const BONE := "eddeba"
const MOSS := "91c55f"
const FIRE := "ff7136"
const SEA := "61dec1"
const REACH := .277
const HEIGHT := {"wolf":.644, "deer":.941, "bear":.805, "rabbit":.355}
const SOCKET := {"wolf":Vector3(0,.192,.525), "deer":Vector3(0,.542,.538),
	"bear":Vector3(0,.158,.6), "rabbit":Vector3(0,.138,.271)}
const HIPS := {"wolf":Vector2(.148,.326), "deer":Vector2(.146,.385),
	"bear":Vector2(.221,.392), "rabbit":Vector2(.102,.167)}
const WIDTH := {"wolf":.092, "deer":.081, "bear":.146, "rabbit":.065}
const PAD := {"wolf":.056, "deer":.06, "bear":.081, "rabbit":.032}
const HEAD_SCALE := {"wolf":Vector3.ONE, "deer":Vector3(.83,.94,1.17),
	"bear":Vector3(1.39,1.26,1.08), "rabbit":Vector3(.71,.79,.56)}
const BARREL := {
	"wolf":[[-.518,.032,.038,.065],[-.472,.014,.125,.155],[-.368,.015,.182,.204],
		[-.23,.018,.166,.188],[-.13,.027,.153,.168],[-.02,-.013,.169,.205],
		[.111,-.028,.194,.247],[.227,-.021,.205,.266],[.328,.003,.189,.269],
		[.415,.066,.168,.24],[.489,.14,.134,.172],[.557,.174,.098,.109]],
	"bear":[[-.628,.005,.08,.146],[-.547,-.032,.216,.266],[-.395,-.026,.301,.327],
		[-.224,-.042,.317,.33],[-.049,-.052,.314,.32],[.124,-.017,.323,.347],
		[.277,.017,.337,.384],[.417,.043,.31,.392],[.52,.048,.274,.293],
		[.632,.102,.179,.18]],
	"rabbit":[[-.319,-.052,.024,.053],[-.287,-.031,.107,.139],[-.185,-.014,.158,.207],
		[-.074,-.002,.153,.222],[.019,.01,.138,.189],[.111,.022,.127,.148],
		[.202,.063,.112,.151],[.268,.119,.084,.102]],
	"deer":[[-.557,.031,.076,.127],[-.503,.011,.138,.191],[-.383,.014,.184,.22],
		[-.243,-.011,.173,.216],[-.029,-.041,.181,.234],[.156,-.046,.198,.248],
		[.286,-.006,.188,.277],[.376,.064,.153,.268],[.458,.174,.129,.213],
		[.529,.356,.102,.206],[.567,.481,.087,.11]]
}

static var _coat: StandardMaterial3D

# An opaque mipmapped nap. The brush directions are baked at rest, so a
# fleck moves with the shoulder, never across its surface while running.
static func _fur_material()->StandardMaterial3D:
	if _coat:return _coat
	var nap:=Image.create(128,128,false,Image.FORMAT_RGB8)
	nap.fill(Color("eeeef0"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=27318
	for strand in 1500:
		var x:=rng.randi_range(0,127)
		var y:=rng.randi_range(0,127)
		var n:=rng.randi_range(4,17)
		var tone:=rng.randf_range(.68,1.0)
		var lean:=rng.randf_range(-.21,.26)
		for i in n:
			var v:=lerpf(tone,.97,float(i)/n)
			nap.set_pixel((x+i)%128,(y+roundi(i*lean)+128)%128,Color(v,v,v))
	nap.generate_mipmaps()
	_coat=StandardMaterial3D.new()
	_coat.vertex_color_use_as_albedo=true
	_coat.vertex_color_is_srgb=true
	_coat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_coat.roughness=.86
	_coat.metallic_specular=.26
	_coat.albedo_texture=ImageTexture.create_from_image(nap)
	_coat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return _coat

static func _fur(m:Ink,vertical:=false)->ArrayMesh:
	var uv:=PackedVector2Array()
	uv.resize(m._verts.size())
	for i in m._verts.size():
		var p:=m._verts[i]
		var u:=p.y if vertical else p.z
		var v:=p.z if vertical else p.y
		uv[i]=Vector2(u+.53*absf(p.x),v-.51*absf(p.x)-.27*u)*2.85
	var arrays:=m.finish().surface_get_arrays(0)
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_fur_material())
	return mesh

static func shade(c:String, f:float)->String:
	return Color(c).lerp(Color("19182b") if f<0 else Color("ead9b7"),absf(f)).to_html(false)

# [Z, centre Y, half-width, half-depth]. Low light on the spine and a pale
# bib under the throat are part of the vertex paint even on reduced settings.
static func _length(m:Ink, rows:Array, coat:String, bib:String, segments:int, slope:float=.31)->void:
	var centers:Array[Vector3]=[]
	var x:Array[Vector3]=[]
	var y:Array[Vector3]=[]
	for r:Array in rows:
		centers.append(Vector3(0,r[1],r[0]))
		x.append(Vector3.RIGHT*r[2])
		y.append(Vector3.DOWN*r[3])
	var start:=m._verts.size()
	m._sweep(centers,x,y,Color(coat),segments)
	for i:int in rows.size():
		for j:int in segments:
			var up:float=-sin(TAU*j/segments)
			var c:=Color(coat).lerp(Color(bib),smoothstep(.16,.85,-up))
			var ridge:=smoothstep(.19,.98,up)
			var strand:=sin(11.0*i+7.0*j)*.038
			m._colors[start+i*segments+j]=c.darkened(maxf(0.0,slope*ridge+strand))

static func _ears(m:Ink, kind:String, x:float, c:String)->void:
	var dark:=shade(c,-.59)
	if kind=="bear":
		m.oval(Vector3(.13*x,.112,-.047),Vector3(.061,.066,.039),dark,9,5)
		m.oval(Vector3(.136*x,.116,-.022),Vector3(.044,.047,.024),shade(c,.14),8,4)
		return
	var root:=Vector3(.103*x,.107,-.013)
	var tip:=Vector3(.156*x,.285,-.093)
	var w:=.065
	if kind=="rabbit":
		tip=Vector3(.19*x,.554,-.244)
		w=.082
	elif kind=="deer":
		tip=Vector3(.411*x,.215,-.112)
		w=.073
	var axis:=tip-root
	var across:=Vector3(axis.y,-axis.x,0).normalized()*w
	var out:=Vector3(.14*x,0,1).normalized()
	var centers:Array[Vector3]=[]
	var side:Array[Vector3]=[]
	var depth:Array[Vector3]=[]
	for row:Array in [[0,.84],[.25,1.0],[.65,.64],[.91,.25],[1,.027]]:
		centers.append(root+axis*row[0])
		side.append(across*row[1])
		depth.append(out*.036*row[1])
	m._sweep(centers,side,depth,Color(dark),8)
	for sign_x:float in [-1.0,1.0]:
		var a:=root+axis*.15+out*.042
		var b:=root+axis*.32+out*.027+across*.74*sign_x
		var f:=root+axis*.85+out*.017
		var mid:=root+axis*.44+out*.041
		m.tri(a,b,mid,Color("624649"))
		m.tri(mid,b,f,Color("a57662"))
		m.tube([a,b,f],[.011,.008,.002],Color(shade(c,.33)),5)

static func _orbit(m:Ink, side:float, kind:String, c:String, trim:String)->void:
	var at:=Vector3(.133*side,.033,.117)
	var n:=Vector3(.86*side,.14,.51).normalized()
	var edge:=Vector3(.51*side,.22,-.86).normalized()
	var iris:="d69d49" if kind=="wolf" and trim=="464367" else trim
	var r:=.045 if kind=="wolf" else .043
	var inner:=at-edge*r
	var outer:=at+edge*r
	var crest:=at+Vector3.UP*.022+n*.006
	var base:=at-Vector3.UP*.018+n*.006
	var pupil:=at+n*.016
	for p:Array in [[inner,base],[base,outer],[outer,crest],[crest,inner]]:
		m.tri(p[0],p[1],pupil,Color(INK))
	var rot:=Vector3(-.15,side*1.02,0)
	m.oval(pupil,Vector3(.015,.016,.005),iris,8,4,rot)
	m.oval(pupil+n*.004,Vector3(.007,.011,.003),INK,7,4,rot)
	m.oval(pupil+n*.007+Vector3.UP*.005-edge*.003,Vector3.ONE*.0036,"fff4d7",6,3)
	m.tube([inner,inner.lerp(crest,.61)+Vector3.UP*.003,crest,crest.lerp(outer,.43)+Vector3.UP*.003,outer],[.002,.006,.008,.006,.001],Color(INK),6)
	m.tube([inner,base,outer],[.003,.005,.002],Color(shade(c,-.56)),5)
	m.tube([inner-Vector3.UP*.008,base-Vector3.UP*.014,outer],[.004,.011,.002],Color(shade(c,.49)),6)
	m.tube([inner,crest+Vector3.UP*.015,outer+edge*.018],[.003,.018,.002],Color(shade(c,-.26)),7)
	m.tube([inner+Vector3.UP*.023,crest+Vector3.UP*.028,crest.lerp(outer,.72)+Vector3.UP*.034,outer+edge*.021],[.004,.009,.008,.001],Color(shade(c,.19)),6)

static func _crown(m:Ink,x:float,t:String)->void:
	var p:=Vector3(.086*x,.122,-.065)
	var root:=p+Vector3(.051*x,.116,-.043)
	var bar:=root+Vector3(.141*x,.164,-.098)
	var tine:=bar+Vector3(.044*x,.104,-.02)
	m.tube([p,root,bar,tine,tine+Vector3(-.079*x,.126,.017)],[.034,.026,.021,.013,.001],Color("674634"),8)
	for q:Vector3 in [root,bar,tine]:
		var direction:=Vector3(.021*x,.151,.139)
		m.tube([q,q+direction*.45,q+direction],[.022,.012,.001],Color("ca9661"),7)
		m.tube([q+direction*.65,q+direction,q+direction*1.09],[.009,.006,.001],Color(t),6)

static func _head(parts:Dictionary, kind:String,c:String,t:String)->void:
	var m:=Ink.new()
	var teeth:=kind=="bear" or kind=="wolf"
	var scale:Vector3=HEAD_SCALE[kind]
	var cream:=shade(c,.62)
	var mask:=shade(c,-.5)
	_length(m,[[-.173,0,.06,.084],[-.132,.013,.117,.128],[-.055,.022,.153,.157],
		[.02,.013,.162,.169],[.076,.012,.153,.156],[.117,.007,.134,.137],
		[.158,-.006,.112,.107],[.195,-.018,.09,.078],[.239,-.034,.084,.062],
		[.283,-.047,.081,.053],[.321,-.046,.066,.041],[.342,-.037,.035,.027]],c,cream,14,.22)
	for side:float in [-1.0,1.0]:
		_ears(m,kind,side,c)
		_orbit(m,side,kind,c,t)
		if kind=="deer":_crown(m,side,t)
		# A sweep over the masseter widens behind the eye, narrowing along the lip.
		var cheek:=Vector3(side*.132,-.025,.075)
		m.tube([cheek+Vector3(0,.015,.032),cheek,Vector3(side*.137,-.047,.008),Vector3(side*.148,-.066,-.041),Vector3(side*.154,-.092,-.089)],
			[.009,.027,.038,.024,.003],Color(shade(c,.17)),8)
		for i:int in 3:
			var along:=Vector3(0,-.018*i,-.009*i)
			m.tube([cheek+along,Vector3(side*.161,-.041,.015)+along,Vector3(side*.164,-.065-.023*i,-.087+.009*i)],
				[.013,.014,.001],Color(shade(c,.14+.04*i)),5)
		m.tube([Vector3(side*.118,-.034,.091),Vector3(side*.095,-.045,.162),Vector3(side*.073,-.059,.232),Vector3(side*.063,-.061,.293),Vector3(side*.034,-.06,.327)],
			[.005,.018,.032,.027,.009],Color(cream),8)
		m.tube([Vector3(side*.103,-.069,.112),Vector3(side*.086,-.087,.235),Vector3(side*.05,-.087,.315)],
			[.003,.009,.005],Color(INK),6)
		m.tube([Vector3(side*.093,.024,.166),Vector3(side*.059,.038,.191),Vector3(side*.044,.011,.244)],
			[.002,.012,.006],Color(mask),5)
		if teeth:
			m.tube([Vector3(side*.063,-.079,.266),Vector3(side*.061,-.108,.268),Vector3(side*.057,-.126,.258)],[.012,.009,.001],Color(BONE),7)
			for z:float in [.175,.204,.227]:
				m.rod(Vector3(.072*side,-.084,z),Vector3(.068*side,-.103,z),.008,.001,BONE)
		for j in 3:
			var dot:=Vector3(side*(.101-.006*j),-.058-.005*(j%2),.234+.017*j)
			m.oval(dot,Vector3(.003,.003,.004),mask,5,3)
	_length(m,[[.291,-.027,.046,.03],[.329,-.029,.057,.038],[.353,-.029,.044,.029],
		[.36,-.034,.019,.02]],"29222a","14131a",10,.16)
	for x:float in [-1.0,1.0]:
		m.oval(Vector3(.032*x,-.028,.35),Vector3(.019,.011,.008),"09080a",7,4,Vector3(0,x*.42,x*.24))
		m.rod(Vector3(.017*x,-.009,.35),Vector3(.047*x,-.013,.34),.004,.001,"645864",5)
	m.tube([Vector3(0,.165,.033),Vector3(0,.139,.121),Vector3(0,.065,.192),Vector3(0,.011,.288)],
		[.011,.013,.008,.002],Color(shade(c,.42)),6)
	_length(m,[[.091,-.086,.07,.013],[.151,-.086,.087,.028],[.221,-.096,.077,.023],
		[.294,-.093,.061,.017],[.318,-.084,.037,.01]],"251920","452028",10,.04)
	_transform(m,scale)
	parts.head=[SOCKET[kind],_fur(m)]
	var pivot:=Vector3(0,-.092,.086)
	_length(m,[[.043,-.082,.06,.04],[.109,-.107,.078,.044],[.177,-.119,.073,.029],[.23,-.118,.067,.025],[.29,-.108,.059,.021],[.319,-.095,.032,.014],[.324,-.094,.009,.004]],
		cream,shade(cream,-.2),10,.20)
	m.tube([Vector3(0,-.095,.159),Vector3(0,-.101,.225),Vector3(0,-.093,.303)],[.031,.03,.019],Color("713e42"),8)
	_transform(m,scale,pivot)
	parts.jaw=[pivot*scale,m.finish()]

static func _transform(m:Ink,scale:Vector3, offset:=Vector3.ZERO)->void:
	for i in m._verts.size():
		m._verts[i]=(m._verts[i]-offset)*scale
		m._normals[i]=(m._normals[i]/scale).normalized()

static func _body(parts:Dictionary,kind:String,c:String,t:String)->void:
	var m:=Ink.new()
	_length(m,BARREL[kind],c,shade(c,.45),16,.38)
	var size:Vector2=HIPS[kind]
	var r:=size.x
	var z:=size.y
	var top:=float(WIDTH[kind])
	if kind in ["wolf","bear"]:
		# Swept guard hairs break up the ruff on either side of the neck.
		for side:float in [-1.0,1.0]:
			for i:int in 4:
				var p:=Vector3(.71*side*r,(1.53-.42*i)*top,z+.145)
				var q:=Vector3((1.53-.087*i)*side*r,(.59-.63*i)*top,z-.098+.037*i)
				m.tube([p,p.lerp(q,.31),p.lerp(q,.64)+Vector3(r*.12*side,.022,.01),p.lerp(q,.82),q],
					[r*.23,r*.46,r*.39,r*.25,.004],Color(shade(c,-.11+.056*i)),8)
	if kind=="wolf" and t in [FIRE,SEA] or kind=="bear":
		for n:int in 6:
			var p:=Vector3(0,top*(2.46-.088*n),z*(1-.33*n))
			var tip:=Vector3(top*.8*(1 if n%2 else -1),top*1.32,-.157)
			m.tube([p,p+tip*.52,p+tip],[top*.55,top*.29,.001],Color(t),6)
			m.tube([p+tip*.56,p+tip*.98],[top*.285,.001],Color(shade(t,.64)),6)
	elif t==MOSS:
		for side:float in [-1.0,1.0]:
			var p:=Vector3(.092*side,.217,.16-.056*side)
			m.rod(p,p+Vector3(0,.113,0),.019,.012,BONE)
			m.oval(p+Vector3(0,.117,0),Vector3(.073,.04,.062),t,8,4)
	parts.body=[Vector3(0,HEIGHT[kind],0),_fur(m)]
	var trail:=Vector3(0,BARREL[kind][1][1]+r*.5,BARREL[kind][1][0])
	if kind=="wolf":
		_length(m,[[-.593,-.364,.003,.004],[-.565,-.363,.026,.033],[-.506,-.347,.056,.069],[-.415,-.291,.081,.099],
			[-.288,-.211,.104,.137],[-.18,-.113,.087,.124],[-.08,-.04,.065,.078],[.03,0,.041,.054]],c,shade(c,.53),12,.44)
	else:
		_length(m,[[-r*.79,-r*.68,.006,.006],[-r*.49,-r*.32,r*.55,r*.72],
			[.003,-r*.1,r*.51,r*.54],[r*.28,0,.022,.025]],shade(c,.14),BONE,8,.34)
	parts.tail=[trail,_fur(m)]

static func _limb(parts:Dictionary,kind:String,c:String,front:bool,side:int)->void:
	var m:=Ink.new()
	var h:float=HEIGHT[kind]
	var paw:float=PAD[kind]
	var size:Vector2=HIPS[kind]
	var r:=float(WIDTH[kind])*(1.0 if front else 1.19)
	var joint:=Vector3(0,-h*.44,h*(-.142 if front else .169))
	var direction:=1 if front else -1
	var dark:=shade(c,-.39)
	var suffix:="_r" if side==1 else "_l"
	var thigh:=[]
	# Follow the blade of the shoulder into the forearm, or the pelvis
	# into the knee. The overlap at each end closes the moving joint.
	for row:Array in [[1.18,.22,.04,.03],[1.06,.55,.52,.55],[.95,.81,.65,.73],
			[.68,.97,.76,.89],[.36,.8,.97,1.27],[.04,.21,1.09,1.44],
			[-.25,-.12,.88,1.24],[-.54,.19,.49,.73],[-.63,.23,.08,.11]]:
		thigh.append([joint.y*row[0],r*row[2],r*row[3],0,joint.z*row[1]])
	m.loft(thigh,Color(c),10)
	parts[("arm" if front else "leg")+suffix]=[Vector3(side*size.x,0,size.y*direction),_fur(m,true)]
	var down:=Vector3(0,-h+paw,0)-joint
	var leg:=[]
	var hook:=h*(.022 if front else -.103)
	for row:Array in [[1.0-.71*paw/down.y,.072,.08],[1.0,.41,.56],[.87,.368,.44],[.68,.32,.37],
			[.51,.41,.488],[.36,.414,.541],[.18,.505,.659],[0,.561,.641],[-.13,.371,.41],[-.16,.06,.1]]:
		var u:float=row[0]
		var offset:=hook*(1.0-absf(clampf(u,0.0,1.0)-.46)/(.46 if u<.46 else .54))
		leg.append([u*down.y,r*row[1],r*row[2],0,down.z*u+offset])
	m.loft(leg,Color(shade(c,-.115)),8)
	parts[("wrist" if front else "shin")+suffix]=[joint,_fur(m,true)]
	# Give the pad and claws their own pivot at the end of the shin.
	m=Ink.new()
	var pad:=Vector3(0,-.13*paw,r*.23)
	var length:=r*(1.15 if kind=="rabbit" and not front else .65)
	m.oval(pad,Vector3(r*.633,paw*.849,length),dark,9,5)
	if kind=="deer":
		for x:float in [-.25,.25]:
			m.oval(pad+Vector3(x*r,-.006,r*.31),Vector3(r*.29,paw*.71,r*.65),INK,7,4,Vector3(.28,x*.2,0))
	else:
		for i:int in 4:
			var factor:=float(i)-1.5
			var p:=pad+Vector3(r*factor*.315,-.292*paw,length*(.9-.12*absf(factor)))
			m.oval(p,Vector3(.228*r,.531*paw,r*.412),shade(c,-.27),6,3)
			var claw:=p+Vector3(0,.005,r*.29)
			m.rod(claw,claw+Vector3(0,-.29*paw,r*.29),r*.10,.0005,INK,5)
	parts[("forepaw" if front else "hindpaw")+suffix]=[Vector3.ZERO,_fur(m,true)]

static func build(kind:String,c:String,t:String)->Dictionary:
	var parts:={}
	_body(parts,kind,c,t)
	_head(parts,kind,c,t)
	for side:int in [-1,1]:
		_limb(parts,kind,c,true,side)
		_limb(parts,kind,c,false,side)
	return parts

static func _fold(upper:MeshInstance3D, lower:MeshInstance3D, floor_point:Vector3,
		h:float, pad:float, front:bool)->void:
	var hinge:=lower.position
	var shin:=Vector3(0,-h+pad,0)-hinge
	var a:=hinge.length()
	var b:=shin.length()
	var foot:=floor_point-upper.position
	# Both the shoulder and the hip can splay as the animal corners.
	var length:=foot.length()
	if length>a+b-.001:
		# The shoulder slides with the planted foot at full extension.
		upper.position+=foot*((length-(a+b-.001))/length)
		foot=floor_point-upper.position
	var tilt:=atan2(foot.x,-foot.y)
	foot=foot.rotated(Vector3.BACK,-tilt)
	var d:=clampf(foot.length(),absf(a-b)+.001,a+b-.001)
	var lift:=acos(clampf((d*d+a*a-b*b)/(2*d*a),-1,1))*(1.0 if front else -1.0)
	var angle:=atan2(-foot.z,-foot.y)+lift-atan2(-hinge.z,-hinge.y)
	upper.basis=Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,angle)
	var back:=foot.rotated(Vector3.RIGHT,-angle)-hinge
	lower.rotation.x=atan2(-back.z,-back.y)-atan2(-shin.z,-shin.y)

static func pose(kind:String,body:MeshInstance3D,head:MeshInstance3D,tail:MeshInstance3D,
		parts:Dictionary,t:float,speed:float,draw:float,slash:float,hurt:float,travel:float=-1.)->void:
	var h:float=HEIGHT[kind]
	var pad:float=PAD[kind]
	var size:Vector2=HIPS[kind]
	var pulse:=sin(2.84*t)
	var hare:=kind=="rabbit"
	var phase:=t*(15.1 if hare else (9.8 if kind=="bear" else 12.2))
	# A moving stance sweeps back by twice the limb's reach in half
	# a cycle. Standalone previews still have a clock but no travel.
	if travel>=0.:phase=TAU*fposmod(travel/(4.*REACH*h),1.)
	var lift:=h*speed*(.23*maxf(0,sin(phase)) if hare else .043*absf(sin(phase))-.032)
	body.scale=Vector3.ONE
	body.position=Vector3(0,h*(1+.009*pulse-.135*draw-.08*hurt+.044*slash)+lift,.195*slash-.107*draw-.127*hurt)
	body.rotation=Vector3(.122*draw-.08*slash-.16*hurt,.019*pulse+.091*draw-.17*slash,.154*hurt+.017*speed*sin(phase))
	head.rotation=Vector3(.071+sin(t*2.18)*.032+.09*draw-.117*slash-.35*hurt,.119*sin(t*1.67)*(1-speed),hurt*.16)
	var gap:=.008 if kind in ["deer","rabbit"] else .049+.018*pulse+.20*draw+.275*slash
	parts.jaw.transform=head.transform*Transform3D(Basis(Vector3.RIGHT,gap),Vector3(0,-.092,.086)*Vector3(HEAD_SCALE[kind]))
	tail.rotation=Vector3(.04*pulse+.137*speed-.265*draw,.104*sin(t*3.5)+.068*sin(phase),0)
	var spread:=1. if travel>0. else speed
	var local:=body.transform.affine_inverse()
	var frame:Transform3D=body.get_parent().transform
	var inverse:=frame.affine_inverse()
	for side:int in [-1,1]:
		var suffix:="_l" if side<0 else "_r"
		for front:bool in [true,false]:
			var advance:=phase+(0.0 if front else PI)
			if not hare and side<0:advance+=PI
			var z:=size.y*(1 if front else -1)
			var cycle:=fposmod(advance,TAU)/TAU
			var swing:=maxf(0.,2.*cycle-1.)
			# Match ground speed at both ends of the airborne return.
			var reach:=1.-4.*cycle if cycle<=.5 else 4.*smoothstep(0.,1.,swing)-2.*swing-1.
			var step:=speed*.159*sin(PI*swing)
			var ground:=Vector3(side*size.x,pad*.979+h*step+(.113*slash if front else 0.)+(lift if hare else 0.),
				z+h*spread*REACH*reach+.21*slash-.06*draw-.114*hurt)
			var upper:MeshInstance3D=parts[("arm" if front else "leg")+suffix]
			var lower:MeshInstance3D=parts[("wrist" if front else "shin")+suffix]
			var paw:MeshInstance3D=parts[("forepaw" if front else "hindpaw")+suffix]
			var target:=Transform3D(Basis(Vector3.RIGHT,step*1.8*cos(PI*swing)),ground)
			# Hold the planted pad in the parent's space through small turns.
			# Release on swing, interruption or a move beyond the limb's arc.
			if travel>0. and swing==0. and not hare:
				var mark:Transform3D=paw.get_meta(&"plant",frame*target)
				if (inverse*mark.origin).distance_to(ground)>.12*h:mark=frame*target
				paw.set_meta(&"plant",mark)
				target=inverse*mark
			elif paw.has_meta(&"plant"):
				if swing>0. and swing<.35 and travel>0.:
					# A turn can leave the loaded paw to one side of its
					# straight track. Lift before bringing it back in line.
					var from:Transform3D=inverse*paw.get_meta(&"plant")
					target=from.interpolate_with(target,smoothstep(0.,.35,swing))
					target.origin.y=ground.y
				else:
					paw.remove_meta(&"plant")
			paw.transform=local*target
			upper.position=Vector3(side*size.x,0,z)
			_fold(upper,lower,paw.position,h,pad,front)
