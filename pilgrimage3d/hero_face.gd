extends RefCounted
## Facial landmarks, hair and hood are authored in millimetres from the neck pivot.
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

static func build(g: RefCounted, look: Dictionary, detailed: bool) -> void:
	var hood: int = look.get("hood",0)
	var cut: int = look.get("hair",0)
	var beard: int = look.get("beard",0)
	var ornament: int = look.get("accessory",0)
	var hooded := hood != 1
	var skin: Color = g.skin
	var hair: Color = g.hair
	if hooded:
		skin = skin.lerp(Color("#211a31"),0.67)
		hair = hair.lerp(INK,0.42)
	_skull(g,skin,hair,look.get("body",0),detailed)
	_features(g,skin,hair,hooded,detailed)
	if beard:
		_whiskers(g,beard,hair,skin,detailed)
	_locks(g,hair,cut,hooded,detailed)
	if hooded:
		_mantle(g,hood,detailed)
	_jewels(g,ornament,hooded,detailed)

static func _skull(g: RefCounted, skin: Color, hair: Color, body: int, detail: bool) -> void:
	# From the chin through the cheekbones to the crown. The front arc is
	# flatter across the brow and cheeks and narrows below the mouth.
	var jaw: float = [1.0,0.93,1.06][clampi(body,0,2)]
	var rows := [
		[-151,27*jaw,103,39],[-141,51*jaw,114,9],[-115,82*jaw,116,-29],
		[-84,99*jaw,117,-61],[-43,115,120,-96],[-20,120,120,-110],
		[1,119,114,-121],[23,119,120,-125],[59,118,116,-125],
		[88,107,98,-118],[119,78,69,-93],[140,36,29,-51],[144,1,-11,-13]]
	if not detail:
		rows = [rows[0],rows[2],rows[4],rows[6],rows[8],rows[10],rows[12]]
	for s: int in [-1,1]:
		var prev: Array[Vector3] = []
		for r: Array in rows:
			var y: float = r[0]
			var x: float = r[1]*s
			var z: float = r[2]
			var back: float = r[3]
			var d := z-back
			var ring: Array[Vector3] = [
				_p(0,y,z),_p(x*0.32,y,z-d*0.013),_p(x*0.61,y,z-d*0.059),
				_p(x*0.85,y,z-d*0.158),_p(x,y,z-d*0.43),
				_p(x*0.88,y,z-d*0.76),_p(x*0.52,y,z-d*0.95),_p(0,y,back)]
			if prev.size() > 0:
				for i in ring.size()-1:
					var tint := skin.darkened(0.09 if y < -115 else 0.0)
					if y > 65:
						tint = hair
					if s>0:
						g.quad(prev[i],prev[i+1],ring[i+1],ring[i],tint)
					else:
						g.quad(prev[i+1],prev[i],ring[i],ring[i+1],tint)
			prev = ring
		g.ell(_p(s*117,-24,9),_p(20,36,19),skin,Vector3(0,0,-0.25*s),8 if detail else 5)
		if detail:
			g.ell(_p(s*126,-23,22),_p(9,21,6),skin.darkened(0.29),Vector3(0,0,-0.3*s),7)

static func _features(g: RefCounted, skin: Color, hair: Color, hooded: bool, detail: bool) -> void:
	for s: int in [-1,1]:
		# Triangular bridge and nostril wing rise off the socket planes.
		var a := _p(0,27,120)
		var b := _p(s*11,14,118)
		var c := _p(s*19,-51,120)
		var tip := _p(0,-48,146)
		var base := _p(0,-61,123)
		g.quad(a,b,c,tip,skin)
		g.tri(base,tip,c,skin.darkened(0.15))
		if detail:
			_line(g,[[s*6,-57,130],[s*13,-55,128],[s*18,-56,121]],[1,2.5,0.2],skin.darkened(0.51))
		# Pointed almond eyes. Narrow dark outline with luminous amber iris.
		var left := _p(19*s,-13,120)
		var right := _p(83*s,-3,100)
		var top := _p(51*s,3,115)
		var lower := _p(47*s,-23,120)
		var white := Color("#d18c3f") if hooded else Color("#ffe4c8")
		g.tri(left,lower,right,white)
		g.tri(left,right,top,white)
		if detail:
			_line(g,[[20*s,-13,121],[36*s,1,119],[58*s,4,115],[76*s,0,106],[89*s,5,99]],[1,2,3,3,0.1],INK)
			_line(g,[[23*s,-14,122],[43*s,-23,121],[63*s,-19,116],[81*s,-5,103]],[0.2,1.4,1.6,2],INK)
			g.ell(_p(47*s,-9,118),_p(13,13,4),GOLD if hooded else Color("#a75423"),Vector3(0,0.27*s,0),9)
			g.ell(_p(47*s,-9,121),_p(8,11,4),Color("#ffdd87") if hooded else INK,Vector3.ZERO,8)
			g.ell(_p(47*s+3,-4,125),_p(3.4,3.4,1.6),Color("#fff9e4"),Vector3.ZERO,6)
		else:
			g.ell(_p(47*s,-9,119),_p(14,14,5),LIGHT if hooded else INK,Vector3.ZERO,5)
		_line(g,[[19*s,15,121],[58*s,24,117],[80*s,22,107],[95*s,15,87]],[4,5.5,4,0.3],hair.lerp(INK,0.55),5 if detail else 3)
	var lip := skin.lerp(Color("#762938"),0.47)
	_line(g,[[-38,-82,115],[-16,-86,119],[0,-87,121],[16,-86,119],[38,-82,115]],[0.5,2,3,2,0.5],lip.darkened(0.4),4)
	if detail:
		_line(g,[[-28,-90,116],[0,-92,120],[28,-90,116]],[0.1,3,0.1],lip.lightened(0.09))

static func _whiskers(g: RefCounted, style: int, hair: Color, skin: Color, detail: bool) -> void:
	var tint := hair.lerp(skin,0.56 if style==1 else 0.0)
	for s: int in [-1,1]:
		_line(g,[[0,-73,121],[s*21,-73,122],[s*44,-84,115],[s*49,-100,106]],
			[2,5 if style==1 else 8,5,0.1],tint,6 if detail else 4)
		if style!=2:
			_line(g,[[s*108,-26,58],[s*93,-69,79],[s*72,-103,94],[s*37,-128,108],[0,-134,113]],
				[3,12,12,12,12] if style==1 else [5,17,24,29,28],tint,8 if detail else 5)
			g.ell(_p(s*53,-117,74),_p(32,37,35) if style==3 else _p(28,26,31),tint,Vector3(0,0,-s*0.43),7 if detail else 4)
	if style>1:
		var end := -174 if style == 3 else -162
		_line(g,[[0,-102,116],[0,-126,116],[0,end,99]],[9,22 if style==3 else 17,8],tint,8 if detail else 5)
		if detail:
			for x in [-21,-9,6,17]:
				_line(g,[[x,-113,125],[x,-129,135],[x*0.5,end,106]],[3,6,2],tint.lightened(0.06))

static func _locks(g: RefCounted, hair: Color, cut: int, hooded: bool, detail: bool) -> void:
	var n := 8 if detail else 5
	if not hooded:
		g.loft([[-0.07,0.09,0.062,0,-0.054],[0.018,0.13,0.103,0,-0.041],
			[0.061,0.13,0.122,0,-0.009],[0.078,0.127,0.129,0,-0.006],[0.126,0.098,0.099,0,-0.009],
			[0.151,0.051,0.058,0,-0.01],[0.156,0.004,0.005,0,-0.009]], hair,16 if detail else 9)
		for s: int in [-1,1]:
			_line(g,[[s*101,84,36],[s*109,33,46],[s*107,-38,58]],[22,17,0.5],hair,n)
			if cut == 3:
				for i in 5 if detail else 3:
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
				_line(g,[[i*26,78,99-i*i*3],[i*26-4,67,106-i*i*3],[i*26+9,49+i%3*3,119-i*i*3]],[14,15,1],hair.lightened(0.05*(i%2)),n)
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
				_line(g,[[s*10,110,79],[s*55,85,99],[s*94,52,78],[s*106,-72,75]],[19,22,17,0.3],hair,n)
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
				for i in 11:
					var a := i*TAU/10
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
