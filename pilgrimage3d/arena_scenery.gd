extends Node3D
## All coordinates derive from the duel simulation. Static relief is baked once.
const Patterns = preload("res://arena/patterns.gd")
const Batch = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const SCALE := 22.0
const MID := Patterns.WIDTH / (SCALE*2.0)
const COURT := ["marcus","grimm","steel","wanderer"]
const COLORS := {
	"marcus": ["897768","3f3835","35423a","ffc577"],
	"grimm": ["88625a","454051","583432","ff8737"],
	"steel": ["858995","394151","405662","ffd392"],
	"wanderer": ["818577","384554","354e45","f4b65b"],
	"herald": ["a1765e","473d44","6a4042","f68d48"],
	"slime": ["516769","233036","101e2f","7ae9b1"],
	"harvest": ["86704e","403942","635033","ffb451"],
	"blight": ["735d70","353348","352441","df91ec"],
	"stone": ["6b6261","34353e","502927","ffa85b"],
	"kraken": ["786654","2b3642","153846","63ddd7"],
	"wyrm": ["a87954","694537","694637","ffd784"],
	"sovereign": ["595474","252541","221c3c","ae8bff"],
	"source": ["6e6781","37324e","221c35","ffd888"]
}
var world_env: Environment
var _random := RandomNumberGenerator.new()
var _id := ""
var _floor: Color
var _mortar: Color
var _outer: Color
var _flame: Color
var _ledges := Node3D.new()
var _state_key := -1
var _lamps: Array[OmniLight3D] = []
var _pads: Array[MeshInstance3D] = []
var _veil: StandardMaterial3D
# One 27 KiB monochrome contact map per stage. Coordinates cover the whole
# lane and collar, six texels per metre. Avoid a screen-space pass on mobile.
const MASK_SIZE := Vector2i(288,96)
var _shade := PackedByteArray()

func _anchor(p: Vector3, radius: float) -> void:
	var at := Vector2(p.x + 6.0,p.z + 8.0)*6.0
	var amount := 6.0*(radius+0.32)
	var inv := 1.0/(amount*amount)
	for z in range(maxi(0,floori(at.y-amount)),mini(MASK_SIZE.y,ceili(at.y+amount))):
		var v := z+0.5-at.y
		for x in range(maxi(0,floori(at.x-amount)),mini(MASK_SIZE.x,ceili(at.x+amount))):
			var u := x+0.5-at.x
			var d := maxf(0.0,1.0-(u*u+v*v)*inv)
			var index := z*MASK_SIZE.x+x
			_shade[index] = maxi(_shade[index],roundi(d*d*255.0))

func configure(id: String) -> void:
	_id = id
	_random.seed = id.hash()
	var colors: Array = COLORS[id]
	_floor = Color(colors[0])
	_mortar = Color(colors[1])
	_outer = Color(colors[2])
	_flame = Color(colors[3])
	_lighting()
	_shade.resize(MASK_SIZE.x*MASK_SIZE.y)
	var b := Batch.new()
	_stones(b)
	if id in COURT:
		_training_square(b)
	else:
		_catacombs(b)
	b.commit(self)
	var masonry := get_node("Masonry") as MeshInstance3D
	masonry.material_override = _weathering()
	_ledges.name = "CombatBounds"
	add_child(_ledges)
	sync_terrain({"id":id,"phase":1,"duel":id in Patterns.DUELS,"erased":0})

func _lighting() -> void:
	var sunlit := _id in COURT or _id in ["harvest","wyrm","herald"]
	world_env = Environment.new()
	world_env.background_mode = Environment.BG_COLOR
	world_env.background_color = _outer.darkened(0.50)
	world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env.ambient_light_color = Color("aac0de") if sunlit else Color("9cacdc")
	world_env.ambient_light_energy = 0.37 if sunlit else 0.38
	var sun := DirectionalLight3D.new()
	sun.name = "LateSun"
	sun.light_color = Color("ffe6c8") if sunlit else Color("cbdcff").lerp(_flame,0.17)
	sun.light_energy = 0.81 if sunlit else 0.70
	sun.rotation_degrees = Vector3(-39.0,-51.0,0.0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.82
	sun.shadow_bias = 0.075
	sun.shadow_normal_bias = 1.20
	sun.shadow_blur = 1.65
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 59.0
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.name = "Rim"
	rim.light_color = Color("9dc9fc") if sunlit else _flame.lerp(Color("aadeff"),0.26)
	rim.light_energy = 0.39 if sunlit else 0.36
	rim.rotation_degrees = Vector3(-13,146,0)
	add_child(rim)

func _light(p: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = _flame
	lamp.light_energy = 0.96
	lamp.omni_range = 4.6
	lamp.omni_attenuation = 1.35
	lamp.position = p
	add_child(lamp)
	_lamps.append(lamp)

func _value(a: float,b: float) -> float:
	return _random.randf_range(a,b)

func _stain(tint: Color, spread: float) -> Color:
	var tone := _value(-spread,spread)
	return tint.lightened(tone*0.75) if tone>0 else tint.darkened(-tone)

static var _patina: ImageTexture
const RELIEF = preload("res://pilgrimage3d/arena_relief.gdshader")

func _weathering() -> ShaderMaterial:
	if not _patina:
		var rng := RandomNumberGenerator.new()
		rng.seed = 19753
		var grit := Image.create(128,128,false,Image.FORMAT_RGB8)
		for y: int in 128:
			for x: int in 128:
				grit.set_pixel(x,y,Color(rng.randf(),rng.randf(),rng.randf()))
		grit.generate_mipmaps()
		_patina = ImageTexture.create_from_image(grit)
	var mat := ShaderMaterial.new()
	mat.shader = RELIEF
	var finish := 1
	if _id in COURT or _id=="harvest":
		finish = 0
	elif _id=="wyrm":
		finish = 2
	elif _id=="kraken":
		finish = 3
	elif _id in ["sovereign","source"]:
		finish = 4
	var mask := Image.create_from_data(MASK_SIZE.x,MASK_SIZE.y,false,Image.FORMAT_R8,_shade)
	mask.generate_mipmaps()
	_shade.clear()
	mat.set_shader_parameter("hollows",ImageTexture.create_from_image(mask))
	mat.set_shader_parameter("field",_patina)
	mat.set_shader_parameter("finish",finish)
	mat.set_shader_parameter("ember_tint",Vector3(_flame.r,_flame.g,_flame.b))
	return mat

func _stones(b: Batch) -> void:
	# Place fine dressed stones underfoot. Coarser slabs recede into the background.
	b.panel(MID,0,116,104,-0.09,_outer)
	b.panel(MID,0,68,17,-0.036,_mortar)
	for j: int in range(-12,12):
		var z := (j+0.5)*0.70
		var x := -9.5+_value(-0.4,0.4)
		var center := absf(z) < 1.4
		while x < 46.0:
			var w := _value(1.08,1.74) if _id!="kraken" else _value(2.65,4.15)
			var c := _stain(_floor,0.058 if center else 0.125)
			if not center:
				c = c.lerp(_outer,minf(0.68,0.08*absf(z)))
			var h := _value(-0.012,0.0)
			# Keep the expensive edge profile on the usable part of the stage.
			if _id=="wyrm":
				b.panel(x+w*0.5,z,w+0.018,0.71,h,_floor.lerp(c,0.13))
			elif absf(z)<4.4 and x > -4 and x < 41:
				b.slab(x+w*0.5,z,w-0.014,0.687,h,0.016 if _id=="kraken" else 0.028,c)
				if _id=="kraken":
					for k: float in [-1.0,1.0]:
						var peg := x+w*0.5+k*(w*0.5-0.096)
						b.panel(peg,z-0.19,0.052,0.049,h+0.002,_mortar)
						b.panel(peg,z+0.19,0.052,0.049,h+0.002,_mortar)
			else:
				b.panel(x+w*0.5,z,w-0.014,0.687,h,c)
			# Short chiselled faces and veins keep the paving legible on the
			# closer sparring camera. No per-frame texture or material work.
			if absf(z)<4.0 and x >-1.5 and x <38 and _id not in ["kraken","wyrm"]:
				var origin := Vector3(x+0.038,h+0.002,z-0.312)
				var long := Vector3(w-0.076,0,0)
				var broad := Vector3(0,0,0.63)
				var chip := broad*_value(0.12,0.55)
				b.tri(origin,origin+chip,origin+long*_value(0.26,0.96),c.darkened(_value(0.024,0.078)))
				if _random.randf()<0.64:
					for k in 3:
						var q := origin+chip+long*_value(0.1,0.68)+broad*(0.1*k)
						var chip_width := _value(0.025,0.2)
						b.tri(q,q+Vector3.BACK*_value(0.01,0.045),q+Vector3.RIGHT*chip_width,_stain(c,0.14))
			if _random.randf() < 0.22 and _id not in ["kraken","wyrm"]:
				var p := Vector3(x+0.02,h+0.003,z+0.33)
				b.tri(p,p+Vector3(_value(0.04,0.22),0,0),p-Vector3(0,0,_value(0.04,0.1)),_mortar)
			x += w
	var line := _floor.lerp(_flame,0.56)
	if _id=="wyrm":
		_sand(b,line)
		return
	if _id not in COURT:
		_ritual(b,line)
		return
	for side: float in [-1.0,1.0]:
		b.panel(MID,side*1.4,Patterns.WIDTH/SCALE,0.045,0.008,line)
		b.panel(MID,side*1.51,Patterns.WIDTH/SCALE,0.028,0.008,_mortar)
		for i in 36:
			var p := Vector3(i+0.6,0.018,side*1.64)
			b.tri(p-Vector3.RIGHT*0.084,p+Vector3.BACK*0.16,p+Vector3.RIGHT*0.084,line)
	# The eight-pointed brass inlay anchors the midpoint when the camera tracks.
	var origin := Vector3(MID,0.012,0)
	b.ring(origin,2.76,0.095,_mortar)
	b.ring(origin,2.62,0.042,line)
	b.ring(origin,0.73,0.08,line)
	for j: int in 36:
		var d := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/36.0)
		var side := d.cross(Vector3.UP)*0.038
		b.tri(origin+d*2.48-side,origin+d*2.48+side,origin+d*2.36,line)
	for i: int in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8)
		var f := dir.cross(Vector3.UP)*0.24
		var p := origin + dir*0.83
		var tip := origin + dir*(2.32 if i%2==0 else 1.68)
		b.tri(p,p+f,tip,_mortar.lerp(_floor,0.38))
		b.tri(p,tip,p-f,line)
	var a := origin+Vector3.RIGHT*0.35
	var c := origin+Vector3.FORWARD*0.57
	var e := origin+Vector3.LEFT*0.35
	var g := origin+Vector3.BACK*0.57
	b.tri(a,c,e,line)
	b.tri(a,e,g,_mortar)

func _ritual(b: Batch,line: Color) -> void:
	# An interrupted containment seal. The Slime King's coronet is cracked.
	var n := 6 if _id in ["slime","blight","stone"] else 9
	var center := Vector3(MID,0.015,0)
	for side: float in [-1.0,1.0]:
		for i in 36:
			b.panel(i+0.51,side*1.55,0.80,0.043,0.012,_mortar)
			b.panel(i+0.4,side*1.55,0.45,0.018,0.015,line)
	for i in n:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/n)
		var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/n)
		for band: float in [2.4,2.66]:
			var p := center+band*a.lerp(d,0.09)
			var q := center+band*a.lerp(d,0.91)
			var t := (a+d).normalized()*0.065
			b.quad(p,p+t,q+t,q,_mortar if band<2.5 else line)
		var u := center+a*2.67
		var v := a.cross(Vector3.UP)*0.19
		b.tri(u-v,u+v,u+a*0.4,line)
	if _id == "slime":
		# Three incised crown points cut into the mineral glaze.
		for i: int in range(-1,2):
			var p := center+Vector3(i*0.62,0,0.3)
			var tip := center+Vector3(i*1.22,0,-1.03+absf(i)*0.34)
			b.tri(p-Vector3.RIGHT*0.33,p+Vector3.RIGHT*0.33,tip,line)
			b.tri(p+Vector3.RIGHT*0.12,p+Vector3.RIGHT*0.34,tip,_mortar)
			b.ring(tip+Vector3.FORWARD*0.15,0.11,0.065,line)
		b.panel(MID,0.57,1.82,0.22,0.025,line)
		return
	for i in n:
		var d := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/n)
		var r := d.cross(Vector3.UP)*0.36
		b.tri(center+d*0.32,center+d*1.82-r,center+d*1.41,line)

func _sand(b: Batch,line: Color) -> void:
	# Winding scours and shed carapace along the fighting path.
	for side: float in [-1.0,1.0]:
		for x: int in 36:
			var p := Vector3(x,0.013,side*1.62)
			var q := p+Vector3(0.53,0.0,side*0.23)
			b.quad(p,p+Vector3.FORWARD*0.08,q+Vector3.FORWARD*0.08,q,_mortar)
		for j in 11:
			var p := Vector3(MID+(j-5)*0.43,0.024,sin(j*0.74)*0.29)
			var q := p+Vector3(-0.42,0,side*(1.02-absf(j-5)*0.14))
			b.tri(p-Vector3.RIGHT*0.20,p+Vector3.RIGHT*0.03,q,line if side<0 else _mortar)
		for j in 43:
			var p := Vector3(_value(0.0,36.0),-0.12,side*_value(2.0,4.6))
			b.stone(p,Vector3(_value(0.24,0.75),_value(0.18,0.48),0.32),_stain(_floor,0.19),_value(0,9))

func _lamp(b: Batch,p: Vector3) -> void:
	_anchor(p,0.59)
	var dark := Color("352939")
	var brass := Color("c69059")
	b.tube(p,p+Vector3.UP*0.22,0.41,0.35,_mortar,8)
	b.tube(p,p+Vector3.UP*1.82,0.145,0.092,dark,8)
	for h: float in [0.26,1.43,1.65,2.12]:
		b.tube(p+Vector3.UP*h,p+Vector3.UP*(h+0.06),0.23,0.23,brass,8)
	b.glow(p+Vector3.UP*1.92,Vector3(0.34,0.45,0.34),_flame)
	for x: float in [-0.18,0.18]:
		for z: float in [-0.18,0.18]:
			b.box(p+Vector3(x,1.92,z),Vector3(0.038,0.51,0.038),dark)
	b.tube(p+Vector3.UP*2.18,p+Vector3.UP*2.48,0.43,0.04,dark,8)
	b.tube(p+Vector3.UP*2.43,p+Vector3.UP*2.55,0.09,0.04,brass,6)

func _training_square(b: Batch) -> void:
	preload("res://pilgrimage3d/arena_grounds_facades.gd").build(b)
	var wood := Color("58382c")
	var brass := Color("ca9a5e")
	var flags := Color(Patterns.FOES[_id][5])
	for i in 21:
		var p := Vector3(2*i-2,0,-3.65)
		if i==10:
			continue
		_anchor(p,0.23)
		b.box(p+Vector3.UP*0.54,Vector3(0.19,1.15,0.18),wood)
		b.box(p+Vector3.UP*1.13,Vector3(0.21,0.11,0.21),brass)
		if i!=9 and i!=20:
			for h: float in [0.4,0.92]:
				b.box(p+Vector3(1,h,0),Vector3(2,0.14,0.12),wood)
			if i%2==0:
				b.beam(p+Vector3.UP*1.0,p+Vector3(2,0.14,0),0.068,wood.lightened(0.10))
		if i%4==1:
			_lamp(b,p+Vector3(0.38,0,0.36))
			_light(p+Vector3(0.38,1.7,0.82))
		if i in [4,9,11,16]:
			b.beam(p,p+Vector3.UP*4.45,0.074,wood)
			b.beam(p+Vector3(-0.8,4.26,0),p+Vector3(0.8,4.26,0),0.065,brass)
			var q := p+Vector3(0,4.17,0.11)
			b.box(q-Vector3.UP*0.88,Vector3(1.13,1.76,0.046),Color("80333b"))
			for x: float in [-0.48,0.48]:
				b.box(q+Vector3(x,-0.89,0.03),Vector3(0.035,1.75,0.021),flags)
			b.tri(q+Vector3(-0.56,-1.74,0),q+Vector3(0,-2.24,0),q+Vector3(0.56,-1.74,0),Color("80333b"))
			var crest := q+Vector3(0,-0.91,0.07)
			for x: float in [-1.0,1.0]:
				for y: float in [-1.0,1.0]:
					b.beam(crest+Vector3(0,y*0.56,0),crest+Vector3(0.30*x,0,0),0.033,flags)
	for i in 23:
		var p := Vector3(_value(-6,42),0,_value(-17,-11))
		var height := _value(4.5,10.0)
		b.tube(p,p+Vector3.UP*height*0.6,0.22,0.13,wood,6)
		var shade := _stain(Color("275143"),0.09)
		for j in 4:
			b.tube(p+Vector3.UP*(0.21+j*0.15)*height,p+Vector3.UP*(0.62+j*0.15)*height,2.0-j*0.33,0.06,shade.lightened(0.036*j),9)
	for i in 85:
		var x := _value(-6.0,42.0)
		var p := Vector3(x,0,_value(4.5,12.0) if i%2==0 else _value(-6.0,-3.6))
		var span := Vector3(_value(0.3,1.1),_value(0.18,0.8),_value(0.4,1.2))
		_anchor(p,span.x*0.86)
		b.stone(p,span,_stain(Color("375341"),0.10),_value(-1,1))
		if p.z<0:
			# Small sprigs come through the fence, below the fighting line.
			for j in 8:
				var t := j*2.40+i
				var unit := Vector3(cos(t),0,sin(t))
				var offset := p+Vector3(unit.x,0,0.45+0.52*unit.z)*span
				var bend := Vector3.UP*(0.10+span.y*0.64)+unit*0.13
				var spread := unit.cross(Vector3.UP)*0.072
				var crown := offset+bend
				b.tri(offset-spread,offset+spread,crown,Color("6b8547").darkened(0.12*(j%4)))
				if (j+i)%5==0:
					b.tri(crown+spread*0.6,crown+Vector3.UP*0.08,crown-spread*0.6,Color("deb060"))
	for i in 75:
		var p := Vector3(_value(0.0,36.0),0.023,_value(1.9,4.4)*(-1 if i%2 else 1))
		var twig := Vector3.RIGHT.rotated(Vector3.UP,_value(0.0,TAU))
		b.tri(p,p+twig*0.15,p+twig*0.04+twig.cross(Vector3.UP)*0.08,_stain(Color("be773c"),0.16))

func _catacombs(b: Batch) -> void:
	var cave := _id in ["slime","blight","stone"]
	var timber := _id in ["kraken","harvest"]
	var ink := _outer.darkened(0.53)
	for i in 11:
		var p := Vector3(i*5.0-7.0,0,-5.8)
		if cave:
			b.box(p+Vector3(0,4,-6.5),Vector3(6,11,0.8),ink)
			for j in 7:
				var q := p+Vector3(_value(-2.6,2.6),-0.1,_value(-5.6,-2.1))
				b.stone(q,Vector3(_value(1.1,2.4),_value(3.0,9.0),_value(1.0,2.0)),_stain(_mortar,0.08),_value(0,9))
		_anchor(p,0.49 if timber else 1.12)
		if timber:
			# Sea-wall bollards or a palisade broken by the harvest.
			b.tube(p,p+Vector3.UP*1.82,0.28,0.24,Color("574039"),8)
			for h: float in [0.6,1.16]:
				var left := p+Vector3.UP*h
				var right := left+Vector3.RIGHT*5.0
				var mid := (left+right)*0.5-Vector3.UP*0.36
				b.beam(left,mid,0.038,Color("b59363"))
				b.beam(mid,right,0.038,Color("b59363"))
			if _id=="harvest":
				for j in 18:
					var q := p+Vector3(_value(-2.5,2.5),0,-_value(0.0,1.5))
					b.tube(q,q+Vector3(_value(-0.4,0.4),_value(0.9,2.1),0),0.13,0.04,_stain(Color("9b6532"),0.19),5)
			else:
				b.box(p+Vector3(0,0.1,-10),Vector3(5.1,0.2,17.5),_outer)
				for j in 7:
					b.panel(p.x+_value(-2,2),-_value(8,20),_value(0.3,1.4),0.09,0.21,_outer.lightened(0.16))
		else:
			var stone := _floor.lerp(_mortar,0.46)
			var high := 4.2 if cave else _value(2.7,6.4)
			b.box(p+Vector3.UP*0.3,Vector3(1.36,0.6,1.36),_mortar)
			for j in 6:
				b.tube(p+Vector3.UP*(0.62+high*j/6.0),p+Vector3.UP*(0.60+high*(j+1)/6.0),0.56,0.56,_stain(stone,0.06),8)
			b.box(p+Vector3.UP*(0.7+high),Vector3(1.32,0.19,1.32),stone)
			b.glow(p+Vector3.UP*(0.88+high),Vector3(1.14,0.066,1.14),_flame)
			b.box(p+Vector3.UP*(1.09+high),Vector3(1.6,0.35,1.6),_mortar)
			if cave:
				for j in 13:
					var t := PI*(j+0.5)/13.0
					var v := Vector3(2.5+cos(t)*2.5,5.4+sin(t)*2.5,0)
					b.box(p+v,Vector3(0.93 if j==6 else 0.76,0.604,0.98),_stain(stone,0.084),Vector3(0,0,t))
		var base := p+Vector3(0,0,1.1)
		if i%2 == 1:
			_lamp(b,base)
			_light(base+Vector3(0,1.8,0.4))
		for j in 15:
			var rubble := base+Vector3(_value(-2.4,2.4),-0.15,_value(-1.55,1.48))
			var r := _value(0.22,0.79)
			_anchor(rubble,r*1.18)
			b.stone(rubble,Vector3(r,r*1.12,r*0.84),_stain(_mortar,0.15),_value(0,9))
		if _id=="wyrm":
			for j in 3:
				var foot := base+Vector3(0.8+j*1.1,0,0.5)
				var bend := foot+Vector3(0,_value(1.0,1.7),0.22)
				var ivory := Color("b99c76")
				b.tube(foot,bend,0.24,0.17,ivory,7)
				b.tube(bend,bend+Vector3(-0.17,0.61,0.81),0.17,0.008,ivory,7)
		elif not timber:
			for j in 3:
				var foot := base+Vector3(1+j*0.35,0,0.64)
				var peak := foot+Vector3((j-1)*0.42,_value(1.3,2.8),0)
				_anchor(foot,0.33)
				# Uneven hexagonal mineral outcrops. Break the silhouettes
				# with asymmetric points and one reflected facet per seam.
				var tilt := Vector3((j-1)*0.14,0.0,sin(i*1.73+j)*0.15)
				var ridge := foot.lerp(peak,0.22)
				var crown := peak+tilt
				var gem := _flame.lerp(_mortar,0.63)
				var tip := crown+tilt*0.90+Vector3.UP*(0.13+0.19*float((i+j)%3))
				for k in 6:
					var axis := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/6.0)
					var next := Vector3.RIGHT.rotated(Vector3.UP,(k+1)*TAU/6.0)
					var a := crown+axis*0.147
					var d := crown+next*0.147
					var tone := gem.lerp(_flame,0.13*((k+i)%4))
					b.quad(foot+axis*0.19,foot+next*0.19,ridge+next*0.221,ridge+axis*0.221,gem.darkened(0.29))
					b.quad(ridge+axis*0.221,ridge+next*0.221,d,a,tone)
					b.tri(a,d,tip,tone.lerp(_flame,0.42))
					if k==4:
						b.lit.tri(a+axis*0.003,tip,a.lerp(d,0.14)+axis*0.003,_flame)
	for i in 55:
		var r := _value(0.32,1.15)
		var stone := Vector3(_value(-8,44),-0.12,_value(4.6,12))
		_anchor(stone,r*1.05)
		b.stone(stone,Vector3(r,r*0.77,r*0.8),_stain(_mortar,0.12),_value(0,3))

func sync_terrain(a: Dictionary) -> void:
	var key := 8*int(a.phase)+int(a.get("erased",0))
	if key != _state_key:
		_state_key = key
		_rebuild(a)
	# Keep the high ledges readable without drawing over the fighter's face
	# as they pass beneath. Their collision coordinates remain unchanged.
	for pad: MeshInstance3D in _pads:
		var span := pad.get_aabb().size.x*0.5+0.74
		var near := absf(float(a.get("x",-999))/SCALE-pad.position.x) <= span and float(a.get("y",0)) > Patterns.GROUND-pad.position.y*SCALE+4.0
		near = near or (absf(float(a.get("bx",-999))/SCALE-pad.position.x)<span and float(a.get("lift",0))/SCALE<pad.position.y)
		var overlay: Material = _veil if near else null
		if overlay!=pad.material_override:
			pad.material_override = overlay

func _rebuild(a: Dictionary) -> void:
	for child: Node in _ledges.get_children():
		_ledges.remove_child(child)
		child.queue_free()
	_pads.clear()
	var boundary := Batch.new()
	var extent := Patterns.bounds(a)/SCALE
	for x: float in [extent.x,extent.y]:
		boundary.panel(x,0,0.14,4.5,0.018,_mortar)
		for i in 9:
			boundary.glow(Vector3(x,0.035,(i-4)*0.48),Vector3(0.064,0.014,0.35),_flame)
		for z: float in [-2.0,2.0]:
			boundary.tube(Vector3(x,0,z),Vector3(x,0.28,z),0.24,0.18,_mortar,8)
			boundary.glow(Vector3(x,0.31,z),Vector3(0.24,0.08,0.24),_flame)
	boundary.commit(_ledges)
	if not _veil:
		_veil = StandardMaterial3D.new()
		_veil.vertex_color_use_as_albedo = true
		_veil.vertex_color_is_srgb = true
		_veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_veil.albedo_color = Color(1,1,1,0.18)
	for rect: Rect2 in Patterns.ledges(a):
		var pad := Batch.new()
		var w := rect.size.x/SCALE
		var depth := 2.15
		pad.box(Vector3(0,-0.22,0),Vector3(w,0.21,depth),_mortar)
		for i in 6:
			var c := _floor.lightened(0.16 if i%2==0 else 0.12)
			pad.box(Vector3((i-2.5)*w/6.0,-0.06,0),Vector3(w/6.0-0.015,0.12,depth),c)
		for z: float in [-1.0,1.0]:
			pad.glow(Vector3(0,-0.035,z*depth*0.5),Vector3(w,0.07,0.035),_flame)
		for x: float in [-1.0,1.0]:
			pad.glow(Vector3(x*w*0.5,-0.035,0),Vector3(0.032,0.07,depth),_flame)
		var root := Node3D.new()
		_ledges.add_child(root)
		pad.commit(root)
		for child: MeshInstance3D in root.get_children():
			child.position = Vector3(rect.get_center().x/SCALE,(Patterns.GROUND-rect.position.y)/SCALE,-0.20)
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if child.name=="Masonry":
				_pads.append(child)

func animate(time: float, stage: int, reduced: bool) -> void:
	for i in _lamps.size():
		var value := 0.0 if reduced else sin(time*3.6+float(i))+0.42*cos(time*7.4-float(i))
		_lamps[i].light_energy = 1.04+stage*0.035+0.095*value
