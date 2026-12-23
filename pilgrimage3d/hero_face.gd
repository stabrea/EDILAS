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

static func build(g: RefCounted, look: Dictionary, detailed: bool, years: int = 23, parts: Array = []) -> void:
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
	Sculpt.build(g,skin,hair,jaw,detailed,hooded,age)
	if hooded:
		skin = skin.lerp(Color("#251b35"),0.27)
	_features(g,skin,hair,hooded,detailed,age,parts)
	if beard:
		_whiskers(g,beard,hair.lerp(temple,0.43),skin,detailed)
	_locks(g,hair,cut,hooded,detailed,temple)
	if hooded:
		_mantle(g,hood,detailed)
	_jewels(g,ornament,hooded,detailed)

static func _features(g: RefCounted, skin: Color, hair: Color, hooded: bool, detail: bool, age: float, parts: Array) -> void:
	for s: int in [-1,1]:
		g.ell(_p(s*117,-24,9),_p(19,35,18),skin,Vector3(0,0,-0.25*s),8 if detail else 5)
		if detail:
			g.ell(_p(s*125,-23,22),_p(9,21,6),skin.darkened(0.29),Vector3(0,0,-0.3*s),7)
			_line(g,[[121*s,-36,28],[119*s,-13,29],[128*s,-7,29],[130*s,-22,28]],[0.1,3.5,2,0.1],skin)
			_line(g,[[6*s,-57,132],[12*s,-54,133],[17*s,-54,130],[21*s,-56,122]],[0.4,2.1,2.2,0.2],skin.darkened(0.63))
			# The lids meet the socket in a soft crease above the lashes.
			_line(g,[[22*s,-6,116],[34*s,4,118],[49*s,9,116],[62*s,7,111],[79*s,-4,101]],[0.1,0.9,1.15,1.1,0.1],skin.darkened(0.35))
			_line(g,[[26*s,-15,115],[43*s,-21,117],[58*s,-20,113],[76*s,-11,104]],[0.1,1.6,1.4,0.1],skin.lightened(0.04))
		Sculpt.eye(g,s,skin,hair,hooded,detail,parts)
		if age>0.0:
			var shade:=skin.darkened(0.43*age)
			g.tri(_p(78*s,-8,102),_p(97*s,-4,79),_p(79*s,-11,102),shade)
			g.tri(_p(77*s,-14,104),_p(96*s,-24,86),_p(76*s,-17,104),shade)
			if detail:
				_line(g,[[33*s,-29,117],[58*s,-33,115],[77*s,-26,107]],[0.1,1.3,0.1],shade)
				_line(g,[[25*s,-59,120],[47*s,-79,114],[49*s,-95,107]],[0.1,1.3,0.1],shade)
	parts.append(g._verts.size())
	var lip := skin.lerp(Color("#8a3941"),0.40)
	if detail:
		for s: int in [-1,1]:
			_line(g,[[0,-84,120],[10*s,-82,120],[24*s,-84,118],[37*s,-85,114]],[3.4,5,3,0.1],lip,7)
		_line(g,[[-34,-86,114],[-17,-91,118],[0,-92,119],[17,-91,118],[34,-86,114]],[0.1,4,5,4,0.1],lip.lightened(0.09),7)
	_line(g,[[-38,-84,115],[-16,-87,123],[0,-88,125],[16,-87,123],[38,-84,115]],[0.5,1.6,1.8,1.6,0.5],lip.darkened(0.52),4)
	parts.append(g._verts.size())

static func _whiskers(g: RefCounted, style: int, hair: Color, skin: Color, detail: bool) -> void:
	var tint := hair.lerp(skin,0.56 if style==1 else 0.0)
	for s: int in [-1,1]:
		_line(g,[[0,-72,121],[s*19,-73,120],[s*39,-81,114],[s*49,-98,103]],
			[2,5 if style==1 else 8,5,0.1],tint,6 if detail else 4)
		if detail:
			for i in 6:
				var strand := tint.lerp(skin,0.07+0.09*(i%3))
				_line(g,[[s*(4+4*i),-66-i,122],[s*(8+5*i),-73-i,129-0.35*i*i],[s*(17+5*i),-79-i*2,124-0.39*i*i]],
					[0.3,1.35,0.1],strand,4)
		if style!=2:
			_line(g,[[s*108,-26,58],[s*93,-69,79],[s*72,-103,94],[s*37,-128,108],[0,-134,113]],
				[3,12,12,12,12] if style==1 else [5,17,24,29,28],tint,8 if detail else 4)
			g.ell(_p(s*53,-117,74),_p(32,37,35) if style==3 else _p(28,26,31),tint,Vector3(0,0,-s*0.43),7 if detail else 4)
	if style>1:
		var end := -174 if style == 3 else -162
		_line(g,[[0,-102,116],[0,-126,116],[0,end,99]],[9,22 if style==3 else 17,8],tint,8 if detail else 4)
		if detail:
			for x in range(-30,31,5):
				var u := absf(x)/30.0
				_line(g,[[x,-110-u*5,121],[x,-133,139-u*u*7],[x*0.72,end+17*u,107]],[0.4,3,0.15],tint.lightened(0.024*(x%4+2)),4)

static func _locks(g: RefCounted, hair: Color, cut: int, hooded: bool, detail: bool, temple: Color) -> void:
	var n := 8 if detail else 4
	if not hooded:
		g.loft([[-0.07,0.09,0.062,0,-0.054],[0.018,0.13,0.103,0,-0.041],
			[0.061,0.13,0.115,0,-0.009],[0.078,0.127,0.129,0,-0.006],[0.126,0.098,0.099,0,-0.009],
			[0.151,0.051,0.058,0,-0.01],[0.156,0.004,0.005,0,-0.009]], hair.darkened(0.09),22 if detail else 9)
		if detail:
			# Offset tapered locks soften the hairline and follow the growth direction.
			for i in range(-8,9):
				var u := i/8.0
				var wave := sin(i*2.61)
				var x := u*97
				var tone := hair.lightened(0.024*(i%3)) if i%2 else hair.darkened(0.085)
				var drift := -14.0 if cut==0 else 5.0+wave*4
				_line(g,[[x*0.48,148-u*u*22,25],[x*0.83,119-u*u*24,83-u*u*18],
					[x,86-u*u*24,115-u*u*44],[x+drift,60-u*u*27+wave*7,119-u*u*49]],
					[1,10,8,0.2],tone,5)
		for s: int in [-1,1]:
			_line(g,[[s*101,84,36],[s*109,33,46],[s*107,-38,58]],[22,17,0.5],temple,n)
			if cut == 3:
				for i in 5 if detail else 2:
					_line(g,[[s*i*13,140-i*6,38],[s*i*19,151-i*9,-43],[s*31,63,-122]],
						[11,16,15],hair.lightened(0.035*(i%2)),n)
				_line(g,[[s*28,61,-120],[s*30,-3,-148],[s*17,-97,-173],[s*32,-165,-201]],
					[23,19,16,4],hair,n)
				_line(g,[[s*31,43,-133],[s*31,30,-137]],[23,23],GOLD,n)
			if cut == 4:
				_line(g,[[s*15,114,83],[s*19,166,44],[s*17,167,-67],[s*17,90,-138],[s*11,-11,-154]],[21,29,24,18,1],hair.lightened(0.04),n)
				if detail:
					for i in 5:
						_line(g,[[s*117,60-i*10,17],[s*119,68-i*11,-27],[s*106,48-i*10,-69]],[1,3,0.2],hair.lightened(0.16))
	if not detail and hooded:
		return
	match cut:
		0:
			for i in 4 if detail else 2:
				_line(g,[[54,94,76],[31-i*12,111-i*9,101],[-52-i*9,77-i*10,116],[-98+i*6,24-i*8,88]],
					[10,24,14,0.4],hair.lightened(i*0.03),n)
			_line(g,[[57,97,77],[78,78,92],[100,15,71]],[15,22,0.4],hair,n)
		1:
			for i in range(-3,4):
				var x := i*24
				_line(g,[[x-14,108,84-i*i*3],[x-6,82,113-i*i*3],[x+6,64,121-i*i*3],[x+14,47+8*sin(i*1.5),119-i*i*3]],
					[6,15,9,0.3],hair.lightened(0.034*(i%3)),n)
		2:
			if not hooded:
				for i in range(9 if detail else 5):
					var t := i*TAU/(9.0 if detail else 5.0)
					g.ell(_p(cos(t)*87,94+14*sin(t*3),sin(t)*89),_p(45,54,43),hair.lightened(0.04*(i%3)),Vector3.ZERO,n)
			if detail:
				for i in range(-2,3):
					g.ell(_p(i*32,66+8*sin(i*1.5),106-i*i*7),_p(26,28,27),hair.lightened(0.04*(i%3)),Vector3.ZERO,8)
		3:
			for s: int in [-1,1]:
				_line(g,[[s*10,110,79],[s*55,85,99],[s*94,52,78],[s*106,-72,75]],[19,22,17,0.3],temple,n)
		4:
			_line(g,[[4,99,78],[12,90,106],[23,43,126]],[18,26,0.2],hair,n)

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
		var prev: Array[Vector3] = []
		for j in cuts.size()+1:
			var ring: Array[Vector3] = []
			for xyz: Array in cuts[mini(j,cuts.size()-1)]:
				ring.append(_p(xyz[0]*s,xyz[1],xyz[2]) if j<cuts.size() else _p(0,xyz[1],-210))
			for i in prev.size()-1:
				var tint := cloth.darkened((0.14 if i==3 else 0.0)+(0.24 if j==1 else 0.0))
				if s>0:
					g.quad(prev[i],prev[i+1],ring[i+1],ring[i],tint)
				else:
					g.quad(prev[i+1],prev[i],ring[i],ring[i+1],tint)
			if j==1:
				g.tube(ring,[0.004],GOLD,6 if detail else 3)
			if j==0:
				g.tube(ring,[0.006],Color("#4a3242"),5 if detail else 3)
				# The hood lining sits between fabric and face, visible in profile.
				for k in ring.size()-1:
					var a := ring[k]
					var b := ring[k+1]
					var inner := Vector3(0.78,0.9,0.45)
					g.quad(a,b,b*inner,a*inner,Color("#301f31"))
			prev = ring
		if detail:
			_line(g,[[84*s,100,141],[122*s,51,123],[145*s,-17,99],[137*s,-99,88],[108*s,-155,108]],[1,3,4,4,1],cloth.lightened(0.06))
			_line(g,[[155*s,68,18],[166*s,2,9],[158*s,-81,17],[189*s,-163,0]],[0.6,1,2,4],cloth.darkened(0.27))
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
