extends RefCounted
## Original relief versions of art/atelier/flora.mjs. Midnight shadows,
## midtone, sunlit tips and mineral colors follow the seven regional palettes.
const CROWNS := [
	["194139","477839","bace65","ec8f4b","89482e"],
	["302036","7a3f65","d27c8e","afe963","674155"],
	["46202a","ae4235","ed8336","ff5942","703844"],
	["124654","349278","8df1b6","56e2cf","99605c"],
	["854a42","cc8d50","f5d884","feda71","c5a781"],
	["2f1a44","714788","b3aaf8","d386ff","715299"],
	["14544d","55b95f","efe980","fff4cc","c58c57"]
]
const GOLDEN_ANGLE := 2.39996323
var _rng := RandomNumberGenerator.new()
var _low: Color
var _mid: Color
var _tip: Color
var _gem: Color
var _bark: Color
var _region: int
var _position := PackedVector3Array()
var _normal := PackedVector3Array()
var _color := PackedColorArray()
var _uv := PackedVector2Array()
var _solid := Vector2(-1.0,0.0)

func build(kind: String, region: int, form: int) -> ArrayMesh:
	_region = region
	_rng.seed = 1277 + region*239 + form*113
	var palette: Array = CROWNS[region]
	_low = Color(palette[0])
	_mid = Color(palette[1])
	_tip = Color(palette[2])
	_gem = Color(palette[3])
	_bark = Color(palette[4])
	match kind:
		"tree","stump","roots":
			_bole(kind == "stump",form,kind=="roots")
		"bush":
			_bramble()
		"ore":
			_outcrop()
		"mushroom":
			_toadstools()
		"herb":
			_rosette()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _position
	data[Mesh.ARRAY_NORMAL] = _normal
	data[Mesh.ARRAY_COLOR] = _color
	if kind in ["tree","bush","roots","stump"]:
		data[Mesh.ARRAY_TEX_UV] = _uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _rand(a: float,b: float) -> float:
	return _rng.randf_range(a,b)

static func _rad(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

# Clockwise vertex order. Orient against a local radial rather than assuming
# the same winding for upper leaves, roots and sloping facets.
func _tri(a: Vector3,b: Vector3,c: Vector3,tint: Color,outward: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.is_zero_approx():
		return
	_position.append(a)
	if n.dot(outward)<0.0:
		n = -n
		_position.append(b)
		_position.append(c)
	else:
		_position.append(c)
		_position.append(b)
	for i: int in 3:
		_color.append(tint)
		_normal.append(n)
		_uv.append(_solid)

func _limb(a: Vector3,b: Vector3,start: float,end: float,tint: Color,sides: int = 5) -> void:
	var axis := (b-a).normalized()
	var u := (Vector3.RIGHT if absf(axis.x)<0.8 else Vector3.FORWARD).slide(axis).normalized()
	var v := axis.cross(u)
	for i: int in sides:
		var t := TAU*i/sides
		var e := TAU*(i+1)/sides
		var d := u*cos(t)+v*sin(t)
		var q := u*cos(e)+v*sin(e)
		var side := tint.darkened(_rand(0.0,0.22))
		_tri(a+d*start,a+q*start,b+d*end,side,d)
		_tri(b+d*end,a+q*start,b+q*end,side,d)

func _bole(stump: bool,form: int,roots: bool) -> void:
	var fir := _region in [0,1] and form in [1,4]
	var radius := _rand(0.174,0.223) if not fir else 0.165
	var lean := _rad(_rand(0,TAU))*_rand(0.07,0.18)
	_solid = Vector2(-2,0)
	for i: int in 7:
		var d := _rad(i*TAU/7+_rand(-0.28,0.28))
		var across := d.cross(Vector3.UP)
		var knee := d*_rand(0.25,0.39) + Vector3.UP*_rand(0.04,0.11)
		var toe := d*_rand(0.42,0.58)+across*_rand(-0.14,0.14)+Vector3.UP*0.021
		_limb(d*radius*0.43+Vector3.UP*_rand(0.24,0.39),knee,0.112,0.073,_bark,5)
		_limb(knee,toe,0.078,0.042,_bark,4)
		_limb(toe,toe+d*_rand(0.09,0.23)+across*0.07-Vector3.UP*0.052,0.044,0.009,_bark,4)
		if i%2==0:
			_limb(knee,knee+d*0.12-across*0.24-Vector3.UP*0.12,0.053,0.014,_bark,4)
	var centers := [Vector3.DOWN*0.04,lean*0.10+Vector3.UP*0.36,lean+Vector3.UP*1.26,lean*0.6+Vector3.UP*2.23,lean*1.4+Vector3.UP*3.12]
	var radii := [1.50,1.02,0.93,0.68,0.30]
	var ridge := PackedFloat32Array()
	for i: int in 12:
		ridge.append(_rand(0.87,1.11))
	var ring := PackedVector3Array()
	for j: int in (2 if stump or roots else centers.size()):
		var next := PackedVector3Array()
		for i: int in 12:
			var d := _rad(TAU*i/12 + sin(j*1.3)*0.15)
			next.append(centers[j]+d*radius*ridge[i]*radii[j])
		if j>0:
			for i: int in 12:
				var k := (i+1)%12
				var tone := _bark.darkened(0.06+float(i*7%12)*0.028)
				var out := _rad(TAU*i/12)
				_tri(ring[i],ring[k],next[k],tone,out)
				_tri(ring[i],next[k],next[i],tone.lightened(0.028),out)
				var mid := ring[i].lerp(next[i],_rand(0.28,0.73))
				_tri(ring[i],mid.lerp(ring[k].lerp(next[k],0.51),0.25)+out*0.012,next[i],tone.lightened(0.13),out)
		ring = next
	_solid = Vector2(-1,0)
	if roots:
		# Living trees keep a dark bole and leafy root collar in cutaway.
		# Only harvested timber has a pale cut surface and scattered chips.
		for i: int in 12:
			var axis := _rad(TAU*i/12)
			var trunk: Vector3 = centers[1]+Vector3.UP*0.26
			_tri(ring[i],ring[(i+1)%12],trunk,_bark.darkened(0.26),axis)
			var base := ring[i]-Vector3.UP*0.16
			_leaf(base,base+axis*_rand(0.12,0.26)+Vector3.UP*_rand(0.05,0.24),0.072,_mid.lerp(_tip,_rand(0,0.52)))
		return
	if stump:
		var center: Vector3 = centers[1]
		for i: int in 12:
			var a := ring[i]
			var b := ring[(i+1)%12]
			var p := a.lerp(center,0.12)
			var q := b.lerp(center,0.12)
			_tri(a,b,p,_bark,Vector3.UP)
			_tri(b,q,p,_bark,Vector3.UP)
			_tri(p,q,center,Color("e2a765"),Vector3.UP)
			for f: float in [0.38,0.69]:
				_tri(p.lerp(center,f)+Vector3.UP*0.003,q.lerp(center,f)+Vector3.UP*0.003,p.lerp(center,f+0.072)+Vector3.UP*0.003,Color("a36344"),Vector3.UP)
		for i: int in 8:
			var direction := _rad(_rand(0,TAU))
			var chip := direction*_rand(0.34,0.63)+Vector3.UP*0.018
			_leaf(chip,chip+direction*_rand(0.063,0.14),0.033,Color("dc994e"))
		return
	for i: int in 12:
		_tri(ring[i],ring[(i+1)%12],centers[-1],_bark,Vector3.UP)
	# Root litter and a few bracts break up the junction of timber and soil.
	for i: int in 11:
		var dir := _rad(i*GOLDEN_ANGLE)
		var foot := dir*_rand(0.28,0.46)
		_leaf(foot,foot+dir*_rand(0.11,0.24)+Vector3.UP*_rand(0.04,0.22),0.056,_mid.lerp(_tip,_rand(0,0.42)))
	if _region==1 or (_region in [0,3,6] and form%2==0):
		_shelves(lean,radius)
	if _region in [2,3,4,5]:
		_antler(lean)
	elif fir:
		_fir(lean)
	else:
		_broadleaf(lean,form)

func _shelves(lean: Vector3,radius: float) -> void:
	# A fan of bracket fungus, with a lighter outer rim.
	for j: int in 4:
		var angle := j*2.84+_rand(-0.2,0.2)
		var dir := _rad(angle)
		var center := lean*(0.31+j*0.14) + dir*radius*0.64 + Vector3.UP*(0.53+j*0.172)
		var r := radius*_rand(0.78,1.30)
		for i: int in 6:
			var a := center+_rad(angle+(i-3)*0.47)*r
			var b := center+_rad(angle+(i-2)*0.47)*r
			_tri(center+Vector3.UP*0.073,a,b,Color("c77a42"),Vector3.UP)
			_tri(center,a,b,Color("e2b67e"),Vector3.DOWN)
			_tri(a,b,b-Vector3.UP*0.037,Color("ffe5b2"),dir)
			_tri(a,a-Vector3.UP*0.037,b-Vector3.UP*0.037,Color("f7d49a"),dir)

func _broadleaf(lean: Vector3,form: int) -> void:
	if form == 5:
		_mid = _mid.lerp(_tip,0.23)
	if form == 6 and _region == 0:
		_mid = Color("4f8667")
		_tip = Color("93ba71")
	# A wide espalier, rounded orchard forms and taller upright crowns.
	# Keep the three lower picking points clear above the apple bough.
	var spread := 1.13 if form in [0,3] else 0.85 if form==6 else 1.0
	var rise := 0.85 if form in [0,3] else 1.14 if form==6 else 1.0
	for i: int in 9:
		var stage := float(i)/9
		var az := i*GOLDEN_ANGLE+_rand(-0.32,0.32)
		var d := _rad(az)
		var start := lean+Vector3.UP*(1.36+stage*1.16)
		var bend := start + d*_rand(0.31,0.50) + Vector3.UP*_rand(0.27,0.53)
		var end := lean+d*_rand(0.72,1.01)*spread*(1.0-stage*0.29)
		end.y = 2.39+stage*rise+_rand(-0.09,0.17)
		_limb(start,bend,0.11,0.075,_bark)
		_limb(bend,end,0.082,0.028,_bark)
		var fork := bend+_rad(az+_rand(0.64,1.28))*0.51+Vector3.UP*_rand(0.43,0.62)
		fork.y = maxf(2.27,fork.y)
		_limb(bend,fork,0.051,0.017,_bark,4)
		var width := _rand(0.55,0.73)
		_cluster(end,Vector3(width,width*_rand(0.67,0.88),width*0.9),0.26+stage*0.27)
		if i%2==0:
			_cluster(fork,Vector3(0.45,0.37,0.41),0.21+stage*0.25)
		if _region == 1:
			var tip := end+Vector3.DOWN*_rand(0.66,1.24)+d*0.27
			_limb(end+d*0.27,tip,0.037,0.019,_mid,4)
			_gemstone(tip,0.068,_gem)
	var top := lean*1.4+Vector3.UP*(2.55+rise)
	_limb(lean*1.4+Vector3.UP*3.07,top,0.069,0.025,_bark)
	_cluster(top,Vector3(0.73,0.65,0.71),0.58)

# A shaded interior gives each bough substance even at long distance.
# Sprigs leave gaps between the outer leaves and break up the silhouette.
func _cluster(c: Vector3,r: Vector3,light: float) -> void:
	var base := _low.lerp(_mid,light*0.75)
	var middle := _mid.lerp(_tip,light*0.21)
	var high := _mid.lerp(_tip,light)
	var phase := _rand(0,TAU)
	var belly := PackedVector3Array()
	var crown := PackedVector3Array()
	for i: int in 7:
		var angle := phase+TAU*i/7
		belly.append(c+r*(_rad(angle)*_rand(0.57,0.77)+Vector3.UP*_rand(-0.35,-0.04)))
		crown.append(c+r*(_rad(angle+0.31)*_rand(0.43,0.63)+Vector3.UP*_rand(0.24,0.51)))
	var begin := _position.size()
	for i: int in 7:
		var k := (i+1)%7
		var side := _rad(phase+TAU*i/7+0.4)
		_tri(c-Vector3.UP*r.y*0.62,belly[i],belly[k],base,Vector3.DOWN)
		_tri(belly[i],belly[k],crown[i],base,side)
		_tri(crown[i],belly[k],crown[k],base,side)
		_tri(crown[i],crown[k],c+Vector3.UP*r.y*0.72,base,Vector3.UP)
	for j: int in range(begin,_position.size()):
		var offset := (_position[j]-c)/r
		_normal[j] = (offset.normalized()+Vector3.UP*0.28+_normal[j]*0.13).normalized()
		_color[j] = base.lerp(middle,smoothstep(-0.49,0.58,offset.y))
	for i: int in 20:
		var angle := phase+i*GOLDEN_ANGLE+_rand(-0.30,0.30)
		var d := _rad(angle)
		var height := float(i)/19.0
		var aim := _rad(angle+_rand(-0.49,0.49))
		var root := c+r*(d*_rand(0.08,0.29)+Vector3.UP*(-0.21+height*0.80))
		var reach := _rand(0.93,1.28)-0.57*height*height
		var end := c+r*(aim*reach+Vector3.UP*(-0.63+height*1.72+_rand(-0.18,0.18)))
		var tint := base.lerp(middle,smoothstep(-0.2,0.57,height))
		tint = tint.lerp(high,smoothstep(0.28,1.0,height))
		_spray(root,end,r.x*_rand(0.33,0.51),tint.lerp(_tip,_rand(0.0,0.11)))

# Each card is a real branch plane. Pitch and roll vary in object space,
# avoiding any camera-facing rotation when the world turns.
func _spray(root: Vector3,tip: Vector3,width: float,tint: Color,fir: bool=false) -> void:
	var axis := (tip-root).normalized()
	var side := axis.cross(Vector3.UP).normalized().rotated(axis,_rand(-0.84,0.84))
	var n := (side.cross(axis)+Vector3.UP*0.62).normalized()
	var a := root-side*width
	var b := root+side*width
	var c := tip-side*width*0.78
	var d := tip+side*width*0.78
	var u := 2.0 if fir else 0.0
	var dark := tint.darkened(0.21)
	for point: Vector3 in [a,c,d,a,d,b]:
		_position.append(point)
		_normal.append(n)
		_color.append(dark if point==a or point==b else tint)
		_uv.append(Vector2(u+float(point==b or point==d),float(point==c or point==d)))

func _leaf(base: Vector3,tip: Vector3,width: float,tint: Color) -> void:
	var ridge := base.lerp(tip,0.48)+Vector3.UP*width*0.33
	var across := (tip-base).cross(Vector3.UP).normalized()*width
	_tri(base,ridge+across,tip,tint,Vector3.UP)
	_tri(base,ridge-across,tip,tint.darkened(0.16),Vector3.UP)

func _fir(lean: Vector3) -> void:
	_mid = _mid.lerp(Color("235550"),0.45)
	_tip = _tip.lerp(Color("82b79f"),0.47)
	var top := lean*1.45+Vector3.UP*4.47
	_limb(lean*1.4+Vector3.UP*2.88,top,0.08,0.011,_bark)
	for level: int in 9:
		var y := 1.65+level*0.329
		var c := lean*(1.03+level*0.059)+Vector3.UP*y
		var width := 1.22-0.125*level
		for i: int in 7:
			var az := TAU*i/7 + level*GOLDEN_ANGLE + _rand(-0.20,0.20)
			var d := _rad(az)
			var high := _mid.lerp(_tip,level*0.056+_rand(0.02,0.12))
			var tip := c + d*width*_rand(0.82,1.08)-Vector3.UP*_rand(0.08,0.27)*width
			var knee := c.lerp(tip,0.48)+Vector3.UP*0.13
			_limb(c,tip,0.038,0.008,_bark,3)
			_spray(c,tip,width*0.39,_low.lerp(_mid,0.76),true)
			_spray(c+Vector3.UP*0.32,tip+Vector3.UP*0.11,width*0.38,high,true)
			for side: int in [-1,1]:
				var end := knee+_rad(az+0.68*side)*width*0.58
				_spray(c.lerp(knee,0.49),end+Vector3.UP*_rand(-0.23,0.15),width*0.25,high,true)
	for i: int in 5:
		_spray(top-Vector3.UP*0.36,top+_rad(i*GOLDEN_ANGLE)*0.18+Vector3.UP*0.17,0.14,_mid.lerp(_tip,0.57),true)

# Coral, ash, bone and void groves keep the jewel-tipped antlers of the atlas.
func _antler(lean: Vector3) -> void:
	var heart := lean*1.4+Vector3.UP*3.12
	var crown := heart+lean*1.25+Vector3.UP*0.37
	_limb(heart-Vector3.UP*0.084,crown,0.068,0.023,_bark)
	_gemstone(crown,0.078,_gem)
	for i: int in 9:
		var dir := _rad(i*GOLDEN_ANGLE)
		var root := lean+Vector3.UP*_rand(1.02,2.63)
		var elbow := root+dir*_rand(0.54,0.89)+Vector3.UP*_rand(0.32,0.68)
		_limb(root,elbow,0.122,0.086,_bark)
		for side: float in [-1,1]:
			var end := elbow+_rad(i*GOLDEN_ANGLE+side*0.96)*0.44+Vector3.UP*_rand(0.38,0.83)
			var bend := elbow.lerp(end,0.53)+dir*side*0.19
			_limb(elbow,bend,0.087,0.052,_bark)
			_limb(bend,end,0.054,0.024,_bark.lightened(0.09))
			_gemstone(end,0.086,_gem)
			if _region == 3 or i%3==1:
				_cluster(bend,Vector3(0.36,0.31,0.35),0.45)

func _gemstone(c: Vector3,r: float,tint: Color) -> void:
	for i: int in 5:
		var d := _rad(TAU*i/5)
		var start := c+d*r
		var next := c+_rad(TAU*(i+1)/5)*r
		_tri(start,next,c+Vector3.UP*r*0.94,tint.lightened(_rand(0,0.29)),Vector3.UP)
		_tri(start,next,c-Vector3.UP*r,tint.darkened(0.24),Vector3.DOWN)

func _bramble() -> void:
	for i: int in 5:
		var angle := i*GOLDEN_ANGLE+_rand(-0.36,0.36)
		var p := _rad(angle)*_rand(0.21,0.34)+Vector3.UP*_rand(0.25,0.47)
		var width := _rand(0.29,0.38)
		_limb(Vector3.ZERO,p,0.03,0.018,_bark,4)
		_cluster(p,Vector3(width,0.29,width),0.34)
		for j: int in 2:
			var d := _rad(angle+_rand(-0.67,0.67))
			var fruit := p+d*width*0.87+Vector3.UP*_rand(0.07,0.20)
			var tint := Color("d565ee") if _region==1 else Color("ef4756")
			_limb(p,fruit,0.018,0.009,_bark,3)
			_gemstone(fruit,0.063,tint)
			_gemstone(fruit+d.cross(Vector3.UP)*0.071-Vector3.UP*0.047,0.048,tint.darkened(0.18))
	_cluster(Vector3.UP*0.52,Vector3(0.34,0.31,0.33),0.51)

func _rosette() -> void:
	for i: int in 16:
		var d := _rad(i*GOLDEN_ANGLE)
		var tip := d*_rand(0.22,0.46)+Vector3.UP*_rand(0.1,0.5)
		_leaf(Vector3.ZERO,tip,_rand(0.065,0.12),_mid.lerp(_tip,_rand(0.24,0.78)))
		_leaf(Vector3.ZERO,tip*1.03,0.014,_tip)
	for i: int in 3:
		var p := _rad(i*2.1)*0.17+Vector3.UP*_rand(0.43,0.63)
		_limb(Vector3.ZERO,p,0.026,0.016,_mid,4)
		for j: int in 5:
			_leaf(p,p+_rad(TAU*j/5)*0.12+Vector3.UP*0.05,0.047,_gem)
		_gemstone(p+Vector3.UP*0.047,0.048,Color("fff7bb"))

func _toadstools() -> void:
	for i: int in 3:
		var r := 0.234-i*0.044
		var root := _rad(i*2.09)*0.215
		var c := root+Vector3.UP*r*1.88+root*0.24
		_limb(root,c,r*0.34,r*0.21,Color("e8c38c"),7)
		var cap := Color("de513c") if _region==0 else _gem
		for j: int in 9:
			var d := _rad(j*TAU/9)
			var edge := _rad((j+1)*TAU/9)
			var a := c+d*r
			var b := c+edge*r
			var t := c+(d*0.66+Vector3.UP*0.58)*r
			var e := c+(edge*0.66+Vector3.UP*0.58)*r
			_tri(a,b,c+Vector3.UP*r*0.13,Color("eece9c"),Vector3.DOWN)
			_tri(a,b,t,cap.darkened(0.25),d)
			_tri(t,b,e,cap,d)
			_tri(t,e,c+Vector3.UP*r*0.79,cap.lightened(0.11),Vector3.UP)
			if j%2==0:
				_gemstone(t,r*0.134,Color("fff5cf"))

func _outcrop() -> void:
	var stone := Color("6d7181").lerp(_gem,0.14)
	for i: int in 6:
		var center := _rad(i*GOLDEN_ANGLE)*0.33 if i>0 else Vector3.ZERO
		var r := _rand(0.15,0.32) if i>0 else 0.47
		var peak := center + Vector3.UP*r*1.18
		var shoulder := PackedVector3Array()
		for j: int in 7:
			shoulder.append(center+(_rad(TAU*j/7)*_rand(0.58,0.91)+Vector3.UP*_rand(0.48,1.0))*r)
		for j: int in 7:
			var d := _rad(TAU*j/7)
			var a := center+d*r-Vector3.UP*0.022
			var b := center+_rad(TAU*(j+1)/7)*r-Vector3.UP*0.022
			var t := shoulder[j]
			var e := shoulder[(j+1)%7]
			_tri(a,b,t,stone.darkened(0.28),d)
			_tri(t,e,b,stone.darkened(_rand(0.0,0.2)),d)
			_tri(t,e,peak,stone.lightened(_rand(0.12,0.33)),Vector3.UP)
	for i: int in 4:
		var d := _rad(i*1.57)
		var length := _rand(0.53,0.78)
		var foot := d*0.17+Vector3.UP*0.16
		var facet := foot+d*0.19+Vector3.UP*length
		var tip := facet+Vector3.UP*0.18+d*0.061
		for j: int in 5:
			var p := _rad(TAU*j/5)
			var n := _rad(TAU*(j+1)/5)
			var a := foot+p*0.112
			var b := foot+n*0.112
			var t := facet+p*0.086
			var e := facet+n*0.086
			var tone := _gem.darkened(0.082*j)
			_tri(a,b,t,tone,p)
			_tri(t,e,b,tone,p)
			_tri(t,e,tip,_gem.lightened(0.26+j*0.11),Vector3.UP)
			if j%2==0:
				var offset := p*0.004
				_tri(t+offset,t.lerp(e,0.2)+offset,t.lerp(a,0.78)+offset,tone.lightened(0.56),p)
