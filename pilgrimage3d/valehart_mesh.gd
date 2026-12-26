extends RefCounted
## Cross-sections follow the skeleton in metres. Dorsal, flank and belly
## pigments are baked into the same indexed surface as the coat.
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const COATS := [
	["985433","4d2e29","e5c493","713d2a"],
	["c6c8c9","515269","fff0d0","928c94"],
	["b6793e","553425","f7d491","78462b"]
]
const LEATHER := "532e27"
const BAND := "dfa95d"
const BUD := "79deed"
const MOUTH := "241920"

static var _fur:StandardMaterial3D
var m := Ink.new()
var coat:Color
var shade:Color
var cream:Color
var dusk:Color

# Each section is longitudinal distance, centre height, width radius,
# height radius, then optional dorsal and underside colors.
func _skin(rows:Array, sides:int, frame:=Basis.IDENTITY, origin:=Vector3.ZERO) -> void:
	var c:Array[Vector3]=[]
	var a:Array[Vector3]=[]
	var b:Array[Vector3]=[]
	for row:Array in rows:
		c.append(origin+frame*Vector3(0,row[1],row[0]))
		a.append(frame.x*row[2])
		b.append(-frame.y*row[3])
	var start:=m._verts.size()
	m._sweep(c,a,b,coat,sides,false)
	for i:int in c.size():
		var row:Array=rows[i]
		var back:Color=row[4] if row.size()>4 else dusk
		var under:Color=row[5] if row.size()>5 else cream
		var flank:Color=row[6] if row.size()>6 else coat
		for j:int in sides:
			var top:float=-sin(TAU*j/sides)
			var pigment:=flank.lerp(back,smoothstep(0.10,1.0,top))
			pigment=pigment.lerp(under,smoothstep(.46,.98,-top))
			m._colors[start+i*sides+j]=pigment

# One shared mipmapped hair grain. Generate it only for a rendered run.
# Taper the strokes into their neighbours to avoid a tiled seam on the neck.
static func _grain(base:StandardMaterial3D)->StandardMaterial3D:
	if _fur:return _fur
	var image:=Image.create(96,96,false,Image.FORMAT_RGB8)
	image.fill(Color(.96,.96,.96))
	var rng:=RandomNumberGenerator.new()
	rng.seed=8127
	for i:int in 1730:
		var x:=rng.randi_range(0,95)
		var y:=rng.randi_range(0,95)
		var length:=rng.randi_range(3,9)
		var v:=rng.randf_range(.78,1.0)
		var slope:=rng.randf_range(-.26,.2)
		for j:int in length:
			var value:=lerpf(v,1.0,float(j)/length)
			image.set_pixel((x+j)%96,posmod(y+roundi(j*slope),96),Color(value,value,value))
	image.generate_mipmaps()
	_fur=base.duplicate() as StandardMaterial3D
	_fur.albedo_texture=ImageTexture.create_from_image(image)
	_fur.roughness=.90
	return _fur

func _coat_mesh(tilt:float)->ArrayMesh:
	var piece:=m.finish()
	if DisplayServer.get_name()=="headless":return piece
	var data:=piece.surface_get_arrays(0)
	var uv:=PackedVector2Array()
	for p:Vector3 in data[Mesh.ARRAY_VERTEX]:
		uv.append(Vector2(p.z+.65*p.x,p.y+.21*p.x).rotated(tilt)*2.34)
	data[Mesh.ARRAY_TEX_UV]=uv
	var out:=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	out.surface_set_material(0,_grain(piece.surface_get_material(0)))
	return out

func _body() -> ArrayMesh:
	var liver:=coat.lerp(dusk,.50)
	# Rounded croup, tucked flank, deep chest, narrowing brisket.
	var sections: Array=[
		[-.719,.841,.003,.004,cream,cream,cream],
		[-.692,.859,.110,.128,dusk,cream,cream],
		[-.641,.863,.192,.196,dusk,cream,coat.lerp(cream,.35)],
		[-.554,.873,.247,.232,dusk,cream],
		[-.448,.875,.271,.258,dusk,cream],
		[-.336,.870,.242,.243,dusk,cream],
		[-.248,.869,.215,.221,dusk,cream],
		[-.135,.858,.202,.220,dusk,cream,liver],
		[0,.835,.235,.250,dusk,cream],
		[.130,.829,.250,.270,dusk,cream],
		[.252,.832,.243,.283,dusk,cream],
		[.367,.836,.221,.301,dusk,cream],
		[.481,.836,.201,.285,dusk,cream],
		[.566,.823,.159,.238,dusk,cream,coat.lerp(cream,.24)],
		[.630,.817,.108,.149,coat,cream,cream],
		[.678,.827,.006,.008,coat,cream,cream]
	]
	_skin(sections,16)
	# Broken coat markings sit flush on the haunch instead of raised studs.
	for s:float in [-1.,1.]:
		for k:int in 11:
			var idx:=3+k%4
			var j:=15-k/4 if s>0 else 9+k/4
			var base:=idx*16
			var z:=.18+.62*(.5+.5*sin(k*1.7))
			var h:=.38+.13*cos(k*1.9)
			var x:=m._verts[base+j].lerp(m._verts[base+j+16],z)
			var next:=(j+int(s))%16
			var y:=m._verts[base+next].lerp(m._verts[base+next+16],z)
			var normal:=m._normals[base+j].lerp(m._normals[base+j+16],z)
			var center:=x.lerp(y,h)+normal*.005
			var span:=(m._verts[base+j+16]-m._verts[base+j]).normalized()*(.018+.007*sin(k*2.1))
			var wide:=(y-x).normalized()*.011
			var tint:=cream.lerp(coat,.17+.08*sin(k))
			m.tri(center-span,center+wide,center+span,tint)
			m.tri(center-span,center+span,center-wide,tint)
	return _coat_mesh(.28)

func _neck() -> ArrayMesh:
	var mane:=coat.lerp(shade,.63)
	_skin([
		[-.143,.005,.165,.163,coat,cream],
		[-.045,-.004,.213,.246,dusk,cream],
		[.118,-.015,.199,.248,dusk,cream],
		[.245,-.015,.167,.223,mane,cream],
		[.365,.002,.133,.189,mane,cream],
		[.507,.016,.104,.148,mane,cream],
		[.594,.008,.094,.129,mane,cream],
		[.682,0,.085,.081,dusk,cream],
		[.706,0,.004,.006,dusk,cream]
	],12,Basis(Vector3.RIGHT,-.97))
	# Fine ridge of guard hairs down the spine.
	for i:int in 8:
		var v:=i/7.0
		var p:=Vector3(0,.561-v*.335,.219-v*.234)
		m.tube([p,p+Vector3(0,-.047,-.050),p+Vector3(.014*sin(i),-.131,-.116)],[.044,.036,.002],mane.lerp(shade,.2*cos(i)+.25),4)
	m.tube([Vector3(-.053,.389,.031),Vector3(-.118,.346,.092),Vector3(-.155,.311,.182),Vector3(-.127,.262,.312),Vector3(0,.171,.411),
			Vector3(.127,.262,.312),Vector3(.155,.311,.182),Vector3(.118,.346,.092),Vector3(.053,.389,.031)],[.014],Color(LEATHER),6)
	m.box(Vector3(0,.153,.42),Vector3(.063,.063,.024),BAND,Vector3(0,0,PI/4))
	m.box(Vector3(0,.153,.435),Vector3(.042,.042,.012),BUD,Vector3(0,0,PI/4))
	return _coat_mesh(-1.11)

func _face() -> ArrayMesh:
	var mask:=coat.lerp(shade,.64)
	var pale:=cream.lerp(coat,.24)
	# Width peaks behind the eyes. The concave nose bridge leads into the
	# upper lip, while the lower jaw pulls back toward the throat.
	_skin([
		[-.124,.018,.012,.014,dusk,dusk],
		[-.088,.025,.101,.105,dusk,dusk],
		[-.021,.020,.137,.139,dusk,dusk],
		[.056,.003,.151,.154,dusk,cream],
		[.112,-.009,.146,.151,dusk,cream],
		[.167,-.030,.127,.129,mask,pale],
		[.217,-.070,.101,.112,mask,pale],
		[.261,-.105,.086,.094,mask,pale],
		[.308,-.140,.073,.079,dusk,pale],
		[.357,-.17,.078,.073,coat,pale,pale],
		[.398,-.182,.076,.057,coat,cream,pale],
		[.433,-.181,.053,.039,shade,cream,pale],
		[.444,-.18,.008,.004,shade,cream,pale]
	],14)
	# Low-contrast bridge blaze follows the brow, narrowing on the nose.
	var bridge: Array=[[-.012,.163,.009],[.059,.162,.028],[.112,.149,.039],[.169,.105,.028],[.217,.048,.011],[.26,-.005,.004]]
	for i:int in range(1,bridge.size()):
		var a:Array=bridge[i-1]
		var b:Array=bridge[i]
		var base:=Vector3(0,a[1],a[0])
		var tip:=Vector3(0,b[1],b[0])
		for side:float in [-1.,1.]:
			var p:=base+Vector3(side*a[2],-.008,0)
			var q:=tip+Vector3(side*b[2],-.008,0)
			m.quad(base,p,q,tip,pale.lerp(cream,.12*i))
	# Rounded wet muzzle with lateral nostril grooves and a pale lip.
	_skin([[.356,-.135,.044,.022],[.394,-.146,.080,.042],[.432,-.158,.070,.039],[.45,-.162,.052,.029],[.46,-.161,.006,.006]],
		10,Basis.IDENTITY)
	for i:int in range(m._colors.size()-50,m._colors.size()):
		m._colors[i]=Color("312528").lerp(Color("625052"),maxf(0,m._normals[i].y)*.6)
	for s:float in [-1.,1.]:
		var nose:=Vector3(.057*s,-.152,.437)
		m.oval(nose,Vector3(.011,.009,.024),"17131a",6,3,Vector3(-.6,-s*.66,0))
		m.tube([Vector3(.046*s,-.204,.432),Vector3(.072*s,-.202,.407),Vector3(.078*s,-.203,.372),Vector3(.073*s,-.193,.328)],
				[.003,.005,.004,.001],Color(MOUTH),4)
		_eye(s)
	return _coat_mesh(.66)

func _eye(s:float) -> void:
	var anchor:=Vector3(.122*s,.013,.171)
	var normal:=Vector3(.888*s,.136,.44).normalized()
	var long:=Vector3(.44*s,.07,-.888).normalized()
	var up:=Vector3.UP.slide(normal).normalized()
	var rim:=Color("342027")
	# Three contour bands form the almond socket, darker wet lid and eye.
	var start:=m._verts.size()
	for k:int in 3:
		var axis:float=[.062,.048,.036][k]
		var height:float=[.045,.028,.022][k]
		var depth:float=[.003,.012,.015][k]
		for j:int in 12:
			var u:=Vector2.from_angle(j*TAU/12)
			var pct:=u.y*(1.0-.31*absf(u.x))
			var pigment:Color=[cream.lerp(coat,.33 if u.y<0 else .82),rim,Color("241a19")][k]
			m._v(anchor+long*axis*u.x+up*height*pct+normal*depth,normal,pigment)
			if k:
				var ai:=start+(k-1)*12+j
				var bi:=start+(k-1)*12+(j+1)%12
				m._face(ai,bi,bi+12)
				m._face(ai,bi+12,ai+12)
	var center:=anchor+normal*.024
	for j:int in 12:
		m.tri(center,m._verts[start+24+j],m._verts[start+24+(j+1)%12],Color("503327"))
	m.oval(center+normal*.002,Vector3(.009,.009,.021),"171219",7,3,Vector3(0,-s*.45,0))
	m.oval(center+normal*.012+up*.009-long*.004,Vector3.ONE*.005,"fff5da",5,2)
	m.tube([anchor-long*.063+up*.021,anchor+up*.042+normal*.008,anchor+long*.062+up*.027],
		[.002,.013,.001],coat.lerp(cream,.31),4)

func _ears() -> ArrayMesh:
	for s:float in [-1.,1.]:
		var p:=Vector3(s*.085,0,.01)
		var x:=Vector3(s*.83,.55,-.14).normalized()
		var y:=Vector3(-s*.54,.84,0).normalized()
		var front:=Vector3.BACK.slide(x).normalized()
		var outline: Array=[[0,.006],[.043,.044],[.11,.069],[.185,.048],[.242,.005]]
		# Raised ear edges shade a concave, peach-colored inner surface.
		var first:=m._verts.size()
		for i:int in outline.size():
			var row:Array=outline[i]
			for j:int in 8:
				var a:=Vector2.from_angle(j*TAU/8)
				var fold:=.026*absf(a.x)-.012 if a.y>=0 else a.y*.028
				var point:Vector3=p+x*row[0]+(y*a.x+front*fold/.067)*row[1]
				var tint:=cream.lerp(Color("a06654"),.63) if a.y>.2 else shade.lerp(coat,.6)
				m._v(point,(front*a.y+y*a.x).normalized(),tint)
				if i>0:
					var lo:=first+(i-1)*8+j
					var hi:=first+(i-1)*8+(j+1)%8
					m._face(lo,lo+8,hi)
					m._face(hi,lo+8,hi+8)
	return m.finish()

func _crown() -> ArrayMesh:
	for s:float in [-1.,1.]:
		var root:=Vector3(s*.079,.112,-.006)
		var brow:=Vector3(s*.148,.236,-.049)
		var bend:=Vector3(s*.213,.317,-.145)
		var fork:=Vector3(s*.307,.382,-.225)
		var palm:=Vector3(s*.401,.451,-.242)
		var peak:=Vector3(s*.45,.586,-.105)
		var beam: Array=[root,brow,bend,fork,palm,Vector3(s*.452,.512,-.198),peak]
		var bark:=Color("624137")
		m.tube(beam,[.039,.033,.029,.025,.021,.015,.009],bark,7)
		m.rod(root.lerp(brow,.23),root.lerp(brow,.45),.042,.038,BAND,8)
		var guard:=Vector3(s*.179,.386,.089)
		var middle:=Vector3(s*.245,.553,-.058)
		var rear:=Vector3(s*.441,.508,-.424)
		m.tube([brow,Vector3(s*.169,.292,.042),guard],[.023,.015,.006],bark,6)
		m.tube([bend,Vector3(s*.22,.444,-.146),middle],[.021,.014,.005],bark,6)
		m.tube([fork,Vector3(s*.389,.420,-.358),rear],[.021,.013,.005],bark,6)
		for tine:Vector3 in [guard,middle,peak,rear]:
			var prior:=Vector3(s*.169,.292,.042) if tine==guard else Vector3(s*.22,.444,-.146) if tine==middle else Vector3(s*.452,.512,-.198) if tine==peak else Vector3(s*.389,.420,-.358)
			var aim:=(tine-prior).normalized()
			m.tube([tine-aim*.017,tine+aim*.005,tine+aim*.052],[.009,.011,.001],Color(BUD),5)
			m.rod(tine+aim*.034,tine+aim*.061,.006,.001,"fff7ce",4)
	return m.finish()

func _leg(fore:bool) -> ArrayMesh:
	# Centered radius rings encode the forearm and rear stifle independently.
	var hip:Array
	if fore:
		hip=[[-.124,.028,.075,.132,coat,dusk],[-.02,.02,.090,.135,coat,shade],[.09,-.032,.079,.101,dusk,dusk],[.196,-.023,.060,.065,dusk,dusk],[.295,.002,.037,.045,shade,shade,dusk],[.36,0,.05,.053,shade,shade,dusk],[.384,0,.038,.039,shade,shade,dusk]]
	else:
		hip=[[-.136,-.017,.103,.138],[-.008,.014,.135,.193,coat,dusk],[.102,.062,.119,.164,coat,dusk],[.205,.062,.079,.117,coat,dusk],[.301,.028,.051,.067,shade,dusk,dusk],[.39,0,.049,.054,shade,shade,dusk],[.414,0,.038,.038,shade,shade,dusk]]
	_skin(hip,8,Basis(Vector3.RIGHT,PI/2))
	return _coat_mesh(1.17)

func _shin() -> ArrayMesh:
	var light:=coat.lerp(cream,.64)
	_skin([[-.027,0,.034,.033,dusk,dusk,dusk],[.016,.002,.046,.052,dusk,shade,dusk],
		[.087,-.004,.034,.039,dusk,shade,dusk],[.214,-.003,.025,.029,shade,shade,dusk],
		[.287,-.012,.033,.034,light,dusk,light],[.314,-.011,.04,.045,light,shade,light],
		[.355,0,.036,.036,light,light,light]],7,Basis(Vector3.RIGHT,PI/2))
	return m.finish()

func _hoof() -> ArrayMesh:
	var dark:=Color("292128")
	for side:float in [-1.,1.]:
		m.loft([[-.087,.029,.074,.031*side,.023],[-.061,.029,.070,.029*side,.018],
			[-.022,.024,.052,.022*side,.003],[.006,.016,.037,.016*side,-.006]],dark,6)
	return m.finish()

func _tail() -> ArrayMesh:
	_skin([[0,0,.041,.035,shade,cream],[.073,.007,.072,.049,shade,cream],
		[.162,.015,.078,.058,dusk,cream],[.246,.009,.051,.042,shade,cream],
		[.325,.017,.003,.001,cream,cream,cream]],8,Basis(Vector3.RIGHT,1.97))
	return m.finish()

func build(index:int) -> Dictionary:
	coat=Color(COATS[index][0])
	shade=Color(COATS[index][1])
	cream=Color(COATS[index][2])
	dusk=Color(COATS[index][3])
	return {"barrel":_body(),"neck":_neck(),"head":_face(),"ears":_ears(),"crown":_crown(),
			"tail":_tail(),"fore":_leg(true),"haunch":_leg(false),"shin":_shin(),"hoof":_hoof()}
