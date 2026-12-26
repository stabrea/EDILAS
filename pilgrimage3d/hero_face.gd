extends RefCounted
## Facial landmarks, hair and hood are authored in millimetres from the neck pivot.
const Sculpt = preload("res://pilgrimage3d/hero_sculpt.gd")
const INK := Color("#261c2c")
const GOLD := Color("#f8bf59")
const LIGHT := Color("#ffebae")

static func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x,y,z)*0.001

static func _line(g: RefCounted, pts: Array, width: Array, tint: Color, sides: int = 5) -> void:
	var path: Array[Vector3] = []
	var radii: Array[float] = []
	for pt: Array in pts:
		path.append(_p(pt[0],pt[1],pt[2]))
	for n: float in width:
		radii.append(n*0.001)
	g.tube(path,radii,tint,sides)

static func build(g: RefCounted, look: Dictionary, detailed: bool, years: int = 23, parts: Array = [], anchors: Dictionary = {}) -> void:
	var hood: int = look.get("hood",0)
	var cut: int = look.get("hair",0)
	var beard: int = look.get("beard",0)
	var ornament: int = look.get("accessory",0)
	var hooded := hood != 1
	var skin: Color = g.skin
	# Silver first reaches the temples, then the beard and crown. The
	# selected pigment is never replaced in the appearance dictionary.
	var age := smoothstep(32.0,78.0,years)
	var hair: Color = g.hair.lerp(Color("#d9d6cd"),age*0.82)
	var temple: Color = hair.lerp(Color("#e6e5df"),0.82*smoothstep(31,58,years))
	if hooded:
		hair = hair.lerp(INK,0.42)
		temple = temple.lerp(INK,0.42)
	var jaw: float = [1.0,0.93,1.06][clampi(look.get("body",0),0,2)]
	var resident:bool=look.get("resident",false)
	var distant:bool=look.get("distant",false) and not detailed
	Sculpt.build(g,skin,hair,jaw,detailed,hooded,age,resident,distant)
	anchors.parts = parts
	anchors.skull_end = g._verts.size()
	_contour(g,skin,age,jaw,beard,anchors.skull_end)
	if hooded:
		skin = skin.lerp(Color("#251b35"),0.27)
	_features(g,skin,hair,hooded,detailed,age,parts,resident)
	if beard:
		_whiskers(g,beard,hair.lerp(temple,0.43),skin,detailed,resident)
	anchors.beard_end = g._verts.size()
	_locks(g,hair,cut,hooded,detailed,temple,distant)
	if hooded:
		_mantle(g,hood,detailed)
	_jewels(g,ornament,hooded,detailed)

# Round the cheek and soften the transition from jaw to chin.
# Older faces have less cheek fullness and a lower nasal tip.
static func _contour(g: RefCounted,skin: Color,age: float,jaw: float,beard: int,end: int) -> void:
	for i in end:
		var p: Vector3 = g._verts[i]*1000.
		if p.z<36. or p.y>47.:
			continue
		var x := absf(p.x)
		var cheek := exp(-pow((x-63.)/27.,2.)-pow((p.y+40.)/21.,2.))
		var temple := smoothstep(71.,110.,x)*smoothstep(-48.,-11.,p.y)
		var nose := smoothstep(132.,155.,p.z)*smoothstep(0.,37.,-p.y)
		var chin := smoothstep(84.,121.,-p.y)*smoothstep(24.,73.,x)
		p.z += (1.7-3.8*age)*cheek
		p.x *= 1.-.019*temple-(.018+.11*(1.-jaw))*chin
		p.y -= 3.6*age*nose
		g._verts[i] = p*.001
		var tint: Color = g._colors[i]
		var flush := Color(skin.r*1.04,skin.g*.58,skin.b*.64)
		tint = tint.lerp(flush,.17*cheek)
		if beard:
			var stubble := smoothstep(68.,112.,-p.y+.22*x)
			tint = tint.lerp(g.hair,.19*stubble)
		g._colors[i] = tint.darkened(.058*temple)

# Maintain a dark pupil under the hood. The former additional amber
# highlight sat directly on the pupil, making the wearer look luminous.
static func _pigment(g: RefCounted,s: int,parts: Array,hooded: bool,detail: bool) -> void:
	var start: int = parts[-6]
	var iris: int = parts[-4]
	var end: int = parts[-3]
	var n := 21 if detail else 8
	var glint := end-(7 if detail else 5)
	var hue := Color("98633e") if hooded else Color("875536")
	for i in range(start,parts[-5]):
		var p: Vector3 = g._verts[i]*1000.
		var u := clampf((absf(p.x)-23.)/44.,0.,1.)
		var lid := smoothstep(-13.,-3.,p.y)
		var pearl := Color("ded6c9").darkened(.25*lid+.24*pow(2.*u-1.,2.))
		g._colors[i] = pearl.lerp(g.skin.darkened(.18),.64*(1.-smoothstep(.015,.21,u)))
	for i in range(iris,end):
		var v: Vector3 = g._verts[i]*1000.
		if i>=glint:
			var offset := Vector3(v.x-(44.2*s-3.1),v.y+4.9,0.)
			v += offset*(.05 if detail else .27)
			g._verts[i] = v*.001
			g._colors[i] = Color("fff8e6")
		elif i<iris+n:
			g._colors[i] = Color("35242a")
		elif i<iris+2*n:
			var light := smoothstep(7.,15.,-v.y)
			g._colors[i] = hue.lightened(light*.22).darkened(.36*(1.-light)+.077*(i%2))
		else:
			g._colors[i] = Color("181419")

static func _features(g: RefCounted, skin: Color, hair: Color, hooded: bool, detail: bool, age: float, parts: Array,resident:bool) -> void:
	for s: int in [-1,1]:
		g.ell(_p(s*117,-24,9),_p(19,35,18),skin,Vector3(0,0,-0.25*s),8 if detail else 5)
		if resident and not detail:
			_line(g,[[6*s,-58,134],[11*s,-55,136],[17*s,-54,133],[22*s,-56,125]],[0.3,2.25,2.12,0.2],skin.darkened(0.59),4)
		if detail:
			g.ell(_p(s*125,-23,22),_p(9,21,6),skin.darkened(0.29),Vector3(0,0,-0.3*s),7)
			_line(g,[[121*s,-36,28],[119*s,-13,29],[128*s,-7,29],[130*s,-22,28]],[0.1,3.5,2,0.1],skin)
			_line(g,[[6*s,-58,134],[11*s,-55,136],[17*s,-54,133],[22*s,-56,125]],[0.3,2.25,2.12,0.2],skin.darkened(0.63))
			# The lids meet the socket in a soft crease above the lashes.
			_line(g,[[23*s,-6,116],[34*s,2,119],[46*s,5,119],[56*s,4,115],[70*s,-6,101]],[0.1,0.8,0.95,0.8,0.1],skin.darkened(0.35))
			_line(g,[[26*s,-14,114],[43*s,-18,117],[55*s,-18,113],[67*s,-11,104]],[0.1,1.3,1.3,0.1],skin.lightened(0.04))
		Sculpt.eye(g,s,skin,hair,hooded,detail,parts)
		_pigment(g,s,parts,hooded,detail)
		if age>0.0:
			var shade:=skin.darkened(0.43*age)
			g.tri(_p(78*s,-8,102),_p(97*s,-4,79),_p(79*s,-11,102),shade)
			g.tri(_p(77*s,-14,104),_p(96*s,-24,86),_p(76*s,-17,104),shade)
			if detail:
				_line(g,[[33*s,-29,117],[58*s,-33,115],[77*s,-26,107]],[0.1,1.3,0.1],shade)
				_line(g,[[25*s,-59,120],[47*s,-79,114],[49*s,-95,107]],[0.1,1.3,0.1],shade)
	parts.append(g._verts.size())
	# Closed lips with a central tubercle, paired peaks and tapered corners.
	# Shade the lower lip against the chin rather than outlining the whole mouth.
	var lip:=skin.lerp(Color("7d3034"),.32)
	var count:=12 if detail else 4
	var start:int=g._verts.size()
	for i in range(-count,count+1):
		var u:=float(i)/count
		var a:=absf(u)
		var fullness:=1-a*a
		var seam:=-87.0-1.0*a+.94*sin(a*PI*1.75)-.53*cos(a*PI*2.0)
		var peak:=1.77*exp(-pow((a-.27)/.17,2))
		var front:=123.0-7.65*a*a
		var x:=36.0*u
		# A recessed, dark inner strip opens between independently moving
		# upper and lower lips. A narrow enamel edge shows only on a bite.
		var tones := [skin.lerp(lip,.82),lip.darkened(.09),lip.darkened(.31),Color("c4ab90").darkened(.57*a),
				Color("40212a"),Color("351d29"),lip.darkened(.36),lip.lightened(.11),skin.darkened(.2)]
		for j in 9:
			var y: float = [5.7+peak,2.25,.67,.25,.18,-.61,-1.06,-4.8,-9.1][j]
			var z: float = [-3.36,1.64,.84,-.18,-.52,-.82,1.51,2.45,-4.5][j]
			var up: float = [.65,-.15,-.66,-.34,0.,.01,.33,.28,-.86][j]
			g._v(_p(x,seam+y*fullness,front+z*fullness),Vector3(u*.42,up,1).normalized(),tones[j])
			if i>-count and j>0:
				var n:=start+(i+count)*9+j
				g._face(n-10,n-9,n)
				g._face(n-10,n,n-1)
	parts.append(g._verts.size())

# Three ribbons of pigment form a lock. Its edge blends into the underlying
# cap, while the lifted central ridge picks up the light. No exposed tube ends.
static func _lock(g:RefCounted, path:Array, widths:Array, tint:Color, axis:Vector3) -> void:
	var last:Vector3
	for i in path.size():
		var v:Vector3=path[i]
		var d:Vector3=(path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
		var outside:=(axis+Vector3(v.x*.005,maxf(v.y,0)*.005,0)).normalized()
		var span:=d.cross(outside).normalized()
		if i and span.dot(last)<0.0:span=-span
		last=span
		var w:float=widths[i]
		for j in range(-1,2):
			var color:=tint.lightened(.046) if j==0 else tint.darkened(.07 if j<0 else .14)
			var p:Vector3=v+span*w*j+outside*w*(.47 if j==0 else -.09)
			g._v(p*.001,(outside+span*j*.45).normalized(),color)
			if i and j>=0:
				var index:int=g._verts.size()-1
				g._face(index-4,index-3,index)
				g._face(index-4,index,index-1)

static func _whiskers(g: RefCounted, style: int, hair: Color, skin: Color, detail: bool,resident:bool) -> void:
	var tint:=hair.lerp(skin,.47 if style==1 else .03)
	for s:int in [-1,1]:
		var arch:=[Vector3(1*s,-73,121),Vector3(11*s,-73,123),Vector3(21*s,-75,123),Vector3(33*s,-80,121),Vector3(39*s,-84,118),Vector3(45*s,-94,111),Vector3(47*s,-101,105)]
		_lock(g,arch,[2,4,5,4,3,2,0] if style==1 else [3,6,8,7,6,5,0],tint,Vector3.BACK)
		if style==2:
			_lock(g,[Vector3(2*s,-102,117),Vector3(13*s,-119,125),Vector3(10*s,-144,115),Vector3(0,-161,96)],[5,16,17,4],tint,Vector3.BACK)
			continue
		# Beard surface extends from the sideburn to the chin, with a
		# rounded underside following the mandibular arch.
		var points:=[Vector3(0,-100,115),Vector3(18,-105,115),Vector3(43,-98,108),Vector3(60,-90,102),Vector3(77,-78,89),Vector3(94,-62,68),Vector3(107,-32,46)]
		var tips:=[Vector3(0,-174,88),Vector3(21,-171,82),Vector3(44,-164,68),Vector3(64,-153,47),Vector3(82,-133,26),Vector3(96,-107,17),Vector3(106,-66,18)]
		var rows:=8 if detail else (5 if resident else 3)
		var slices:=6 if detail else (2 if resident else 1)
		for j in 6*slices+1:
			var b:=float(j)/slices
			var at:=mini(5,floori(b))
			var f:=b-at
			var near:=maxi(0,at-1)
			var far:=mini(6,at+2)
			var origin:Vector3=points[at].cubic_interpolate(points[at+1],points[near],points[far],f)
			var end:Vector3=tips[at].cubic_interpolate(tips[at+1],tips[near],tips[far],f)
			var grain:=sin(3.78*j)*sin(1.23*j)
			origin.y+=grain*1.15
			end.y+=grain*1.55
			if style==1:end.y+=19.0*(1.0-b/6.0)
			for k in rows:
				var t:=float(k)/(rows-1)
				var v:=origin.lerp(end,t)
				var bulge:=Vector3(.12*b,0,1).normalized()
				var volume:=lerpf(21.0 if style==1 else 35.0,6.0,smoothstep(2.1,6.0,b))
				v+=bulge*sin(PI*t)*(volume+grain*1.75)
				v.x*=s
				var normal:=Vector3(s*(b*.24+.18*grain),.56-t*1.70,1.0-.12*b).normalized()
				var color:=tint.lerp(skin,.38 if k==0 else 0.0).darkened(.25*t*t+.087*(j%2)+.062*grain)
				g._v(v*.001,normal,color)
				if j and k:
					var n:int=g._verts.size()-1
					if s>0:
						g._face(n-rows-1,n-rows,n)
						g._face(n-rows-1,n,n-1)
					else:
						g._face(n-rows-1,n,n-rows)
						g._face(n-rows-1,n-1,n)

# The rear silhouette fills most of the follow camera. Carry the part
# around the crown in overlapping tapered locks, with smaller ridges baked
# directly into the low resolution scalp.
static func _crown(g: RefCounted,start: int,hair: Color,cut: int,detail: bool) -> void:
	for i in range(start,g._verts.size()):
		var v: Vector3 = g._verts[i]
		var a := atan2(v.x,-v.z)
		var lift := smoothstep(.16,.085,v.y)
		var wave := sin(a*7.+v.y*31.)*.5+.5
		var ridge := (.0015+.0045*wave)*lift
		v += Vector3(sin(a),.28,-cos(a))*ridge
		v.y -= .012*wave*smoothstep(.005,-.05,v.y)
		g._verts[i] = v
		g._colors[i] = hair.darkened(.18-.16*wave).lightened(.035*smoothstep(.05,.152,v.y))
	if not detail:
		return
	var count := 10 if cut==3 else 13
	for j in count:
		var u := float(j)/(count-1)*2.-1.
		var angle := u*1.51
		var drift := -.23 if cut==0 else .05*sin(2.36*j)
		var direction := Vector3(sin(angle),0,-cos(angle))
		var root := Vector3(sin(angle+drift),0,-cos(angle+drift))
		var sweep := direction.cross(Vector3.UP)
		var wave := sin(j*1.91)
		var ladder := [root*18.+Vector3(8,157,-7),root*74.+Vector3(0,145,-8),
				direction*114.+Vector3(0,104,-8)+sweep*6.,
				direction*122.+Vector3(0,61,-10)+sweep*wave*7.,
				direction*116.+Vector3(0,11,-33)+sweep*wave*9.,
				direction*88.+Vector3(0,-44+14.*wave,-48)+sweep*wave*4.]
		if cut==3:
			ladder[4] = Vector3(39*u,57,-128)
			ladder[5] = Vector3(30*u,35,-130)
		var shade := hair.lightened(.056*(wave+1.)*.5).darkened(.087*(j%2))
		_lock(g,ladder,[3,11,14,14,9,.3],shade,direction)

static func _braid(g: RefCounted,s: int,hair: Color,detail: bool) -> void:
	# Counter-winding locks cross the narrow core of each plait.
	var steps := 8 if detail else 4
	for lane: int in [-1,1]:
		var path: Array[Vector3] = []
		var radii: Array[float] = []
		for i in steps:
			var t := float(i)/(steps-1)
			var radius := lerpf(11.,4.5,t)
			var phase := t*TAU*(2.4 if detail else 1.46)
			var core := Vector3(s*(31.+7.*sin(t*5.)),43.-201.*t,-133.-66.*t)
			var strand := Vector3(cos(phase),0,sin(phase))*lane*radius
			path.append((core+strand)*.001)
			radii.append(.001*radius*1.22)
		g.tube(path,radii,hair.lightened(.04) if lane>0 else hair.darkened(.09),5 if detail else 3)
	_line(g,[[s*31,46,-133],[s*31,32,-137]],[23,22],GOLD,6 if detail else 4)
	_line(g,[[s*24,-143,-195],[s*24,-151,-197],[s*29,-172,-202]],[11,10,1],hair,5 if detail else 3)

static func _locks(g: RefCounted, hair: Color, cut: int, hooded: bool, detail: bool, temple: Color,distant:bool) -> void:
	var n:=6 if detail else 4
	if not hooded:
		var cap: int = g._verts.size()
		g.loft([[-.062,.086,.069,0,-.057],[.004,.119,.103,0,-.041],
			[.059,.123,.114,0,-.010],[.081,.116,.118,0,-.007],[.111,.109,.111,0,-.008],
			[.138,.084,.088,0,-.009],[.153,.054,.059,0,-.009],[.161,.003,.005,0,-.009]],hair.darkened(.085),20 if detail else (7 if distant else 9))
		_crown(g,cap,hair,cut,detail)
		for s:int in [-1,1]:
			_lock(g,[Vector3(77*s,92,68),Vector3(105*s,67,59),Vector3(112*s,28,49),Vector3(113*s,-14,48),Vector3(108*s,-28,49)],[16,21,16,8,1],temple,Vector3(s*.85,0,.56))
			if cut==3:
				if distant:
					_line(g,[[s*28,61,-120],[s*30,-3,-148],[s*17,-97,-173],[s*32,-165,-201]],[23,19,16,4],hair,n)
					_line(g,[[s*31,43,-133],[s*31,30,-137]],[23,23],GOLD,n)
				else:
					_braid(g,s,hair,detail)
			if cut==4:
				_line(g,[[s*15,114,83],[s*19,166,44],[s*17,167,-67],[s*17,90,-138],[s*11,-11,-154]],[21,29,24,18,1],hair.lightened(.04),n)
		var locks:=17 if detail else (3 if distant else 5)
		for i in locks:
			var u:=float(i)/(locks-1)*2-1
			var w:=sin(1.76*i)
			var drift:=(-19.0 if cut==0 or cut==1 else 3.0)*sin(PI*(u+1)*.5)
			var tip:=71-25*pow(absf(u),4)+4.4*w+(u*6.0 if cut==0 else 0.0)
			var strand:=[Vector3(34*u,151-16*u*u,37),Vector3(66*u+3,130-17*u*u,80-16*u*u),
				Vector3(94*u+drift*.4,103-u*u*27,108-38*u*u),Vector3(104*u+drift*.84,tip+12,117-45*u*u),
				Vector3(108*u+drift,tip,110-49*u*u)]
			var color:=hair.lightened(.024*(i%3)) if i%2 else hair.darkened(.057)
			_lock(g,strand,[4,12,12,8,.1] if detail else [8,24,25,22,1],color,Vector3.BACK)
	if distant or (not detail and hooded):return
	match cut:
		0:
			for i in 6 if detail else 3:
				var dy:=i*5.5
				_lock(g,[Vector3(49,97,78),Vector3(27,120-dy,113),Vector3(-17,113-dy,126),Vector3(-69,86-dy,111),Vector3(-95,45-dy*.8,78)],[2,14,12,9,.1],hair.lightened(i*.013),Vector3.BACK)
		1:
			for i in range(-3,4,1 if detail else 2):
				var x:=i*23
				_lock(g,[Vector3(x-8,104,91-i*i*3),Vector3(x-7,87,113-i*i*3),Vector3(x+8,65,119-i*i*3),Vector3(x+22,60+5*sin(i*1.5),108-i*i*3)],[4,16,10,.2],hair.lightened(.021*(i%3)),Vector3.BACK)
		2:
			var number:=20 if detail else 7
			for i in number:
				var a:=i*TAU/number
				var c:=Vector3(cos(a),0,sin(a))
				if hooded and c.z<.66:continue
				var side:=Vector3(c.z,0,-c.x)
				var center:=c*106+Vector3.UP*(85+8*sin(i*2.47))
				var strand:=[center*.59+Vector3.UP*88,center-c*5+Vector3.UP*44+side*12,center+c*14+Vector3.UP*20+side*17,
					center+c*21-side*6,center+c*14-Vector3.UP*15-side*12,center-Vector3.UP*22+side*5]
				_lock(g,strand,[8,25,23,24,17,2],hair.lightened(.032*(i%3)),c)
		3:
			for s:int in [-1,1]:
				_lock(g,[Vector3(12*s,90,95),Vector3(56*s,91,108),Vector3(94*s,59,85),Vector3(108*s,10,72),Vector3(103*s,-63,78)],[5,14,19,11,.3],temple,Vector3.BACK)
		4:
			_lock(g,[Vector3(4,99,78),Vector3(12,90,106),Vector3(23,43,126)],[16,23,.2],hair,Vector3.BACK)

# Subdivide the circumference independently from the depth of the cowl.
# The trim and lining live on these very same cross sections.
static func _arc(points:Array[Vector3],detail:bool)->Array[Vector3]:
	if not detail:return points
	var result:Array[Vector3]=[]
	for i in points.size()-1:
		var l:=points[maxi(0,i-1)]
		var r:=points[mini(i+2,points.size()-1)]
		result.append(points[i])
		result.append(points[i].cubic_interpolate(points[i+1],l,r,.5))
	result.append(points[-1])
	return result

static func _mantle(g: RefCounted, hood: int, detail: bool) -> void:
	var cloth := Color("#f3dfbb") if hood == 0 else Color("#354062")
	# Seven consecutive cross sections turn the rim into a folded cowl.
	var cuts := [
		[[0,98,152],[60,69,141],[97,28,121],[108,-34,99],[92,-110,99],[72,-151,118]],
		[[0,123,169],[66,93,155],[111,45,129],[131,-21,111],[115,-98,118],[85,-157,138]],
		[[0,156,108],[71,133,94],[128,74,86],[153,-12,79],[154,-86,66],[130,-150,56]],
		[[0,180,9],[83,153,6],[149,90,12],[165,-3,2],[157,-83,11],[184,-162,-10]],
		[[0,177,-77],[77,159,-81],[141,85,-83],[151,-14,-78],[162,-89,-88],[160,-160,-90]],
		[[0,139,-151],[48,116,-162],[92,61,-166],[107,3,-158],[98,-89,-174],[114,-152,-143]],
		[[0,87,-209],[24,69,-204],[40,44,-199],[44,0,-196],[29,-82,-186],[26,-151,-175]]]
	for s: int in [-1,1]:
		var rings:Array[Array]=[]
		for j in cuts.size()+1:
			var ring:Array[Vector3]=[]
			for xyz:Array in cuts[mini(j,cuts.size()-1)]:
				ring.append(_p(xyz[0]*s,xyz[1],xyz[2]) if j<cuts.size() else _p(0,xyz[1],-210))
			rings.append(_arc(ring,detail))
		var start:int=g._verts.size()
		var width:int=rings[0].size()
		for j in rings.size():
			var ring:Array[Vector3]=rings[j]
			for i in width:
				var along:Vector3=rings[mini(j+1,rings.size()-1)][i]-rings[maxi(j-1,0)][i]
				var round_hood:=ring[mini(i+1,width-1)]-ring[maxi(i-1,0)]
				if i==0:round_hood=Vector3.RIGHT*s
				var normal:=round_hood.cross(along).normalized()*s
				if normal.is_zero_approx():normal=Vector3.FORWARD
				var v:=float(i)/(width-1)
				var tone:=cloth.darkened(.06+.12*v+.065*sin(v*PI*3.2)+(.34 if j==0 else 0.0))
				g._v(ring[i],normal,tone)
				if i and j:
					var k:int=g._verts.size()-1
					if s>0:
						g._face(k-width-1,k-width,k)
						g._face(k-width-1,k,k-1)
					else:
						g._face(k-width-1,k,k-width)
						g._face(k-width-1,k-1,k)
		# Keep the indexed cowl contiguous before appending edging.
		g.tube(rings[1],[.004],GOLD,6 if detail else 3)
		g.tube(rings[0],[.006],Color("#4a3242"),5 if detail else 3)
		for k in width-1:
			var a:Vector3=rings[0][k]
			var b:Vector3=rings[0][k+1]
			var inner:=Vector3(.78,.9,.45)
			g.quad(a,b,b*inner,a*inner,Color("#301f31"))
	_line(g,[[0,123,169],[0,156,108],[0,180,9],[0,177,-77],[0,139,-151],[0,87,-209]],[4,3,3,3,3,2],cloth.darkened(0.14))
	g.quad(_p(0,76,-213),_p(-18,21,-213),_p(0,-35,-213),_p(18,21,-213),GOLD)
	g.quad(_p(-41,21,-214),_p(0,9,-214),_p(41,21,-214),_p(0,33,-214),GOLD)
	g.quad(_p(0,44,-215),_p(-8,21,-215),_p(0,-1,-215),_p(8,21,-215),LIGHT)

static func _jewels(g: RefCounted, choice: int, hooded: bool, detail: bool) -> void:
	for s: int in [-1,1]:
		match choice:
			1:
				var x := 115 if hooded else 126
				var z := 121 if hooded else 14
				_line(g,[[x*s,-40,z-13],[x*s,-56,z]],[3,3],GOLD,4)
				var loop: Array[Vector3] = []
				var segments := 10 if detail else 7
				for i in segments+1:
					var a := i*TAU/segments
					loop.append(_p(s*(x+12*cos(a)),-74+18*sin(a),z+4*cos(a)))
				g.tube(loop,[0.003],GOLD,5 if detail else 3)
				g.ell(_p(x*s,-56,z),_p(6,6,9),GOLD,Vector3.ZERO,5)
			2:
				for j in 2:
					var x := 55+15*j
					g.tri(_p(s*x,-35,118-j*7),_p(s*(x+12),-28,113-j*8),_p(s*(x+3),-74+j*8,113-j*7),Color("#cc4540"))
			3:
				_line(g,[[0,45,130],[s*43,57,124],[s*83,56,101],[s*112,42,62]],[4,4,4,3],GOLD)
	if choice==3:
		g.quad(_p(0,74,136),_p(-16,47,137),_p(0,23,135),_p(16,47,137),GOLD)
		g.ell(_p(0,47,139),_p(9,15,6),Color("#4fcebd"),Vector3.ZERO,7)
