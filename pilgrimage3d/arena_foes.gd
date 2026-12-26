extends Node3D
## Boss silhouettes and joints are built once per encounter. Every pose comes
## from the battle clock, so pause, dodging and the end of a tell stay aligned.
const Clay = preload("res://pilgrimage3d/hero_mesh.gd")
const Patterns = preload("res://arena/patterns.gd")
const INK := Color("21192c")
const IVORY := Color("ffe8b0")
const AMBER := Color("ffba46")
const BRASS := Color("ad5a34")
const LAVA := Color("ff5729")
const TEAL := Color("42aeb0")
const DEEP := Color("21365b")
const MINT := Color("a5f7d2")

var _id := ""
var _body: Node3D
var _special: Node3D
var _head: Node3D
var _jaw: Node3D
var _core: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
const HIDE := preload("res://pilgrimage3d/guardian_hide.gdshader")
static var _grain: ImageTexture
var _surface := ShaderMaterial.new()
var _lit := StandardMaterial3D.new()
var _aura := Color.WHITE
var _response := Vector3.INF
var _shells: Array[MeshInstance3D] = []

func configure(id: String) -> void:
	if id == _id and is_instance_valid(_body):
		return
	if is_instance_valid(_body):
		_body.free()
	_id = id
	_aura = Color(Patterns.FOES[id][5]) if id in Patterns.FOES else Color.WHITE
	_arms.clear()
	_legs.clear()
	_shells.clear()
	_response = Vector3.INF
	_special = null
	_body = Node3D.new()
	add_child(_body)
	_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit.vertex_color_use_as_albedo = true
	_lit.vertex_color_is_srgb = true
	_lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish()
	match id:
		"slime": _slime()
		"stone": _stone()
		"kraken": _kraken()
		"wyrm": _wyrm()
		"harvest", "blight":
			_special = load("res://pilgrimage3d/arena_creature_wild.gd").new()
		"source", "sovereign":
			_special = load("res://pilgrimage3d/arena_creature_eternal.gd").new()
		_:
			push_error("Unknown monster: "+id)
			return
	if _special:
		_body.add_child(_special)
		_special.call("configure",id)
	for part: Node in _body.find_children("*","MeshInstance3D",true,false):
		var shell := part as MeshInstance3D
		if not shell.material_override:
			shell.material_override = _surface
		_shells.append(shell)
	pose(0.0,"ready",0.0,1,0.0,false)

# One deterministic, mipmapped pigment tile across every encounter.
# The folds of the crown, underside of the tentacles and iris are geometry.
func _finish() -> void:
	if not _grain:
		var grain := Image.create(64,64,false,Image.FORMAT_RG8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 55113
		var seed_map := PackedFloat32Array()
		for i in 256:
			seed_map.append(rng.randf())
		for y in 64:
			for x in 64:
				var a := (x >> 2)+(y >> 2)*16
				var b := ((x >> 2)+1)%16+(y >> 2)*16
				var u := smoothstep(0.0,4.0,x%4)
				var v := smoothstep(0.0,4.0,y%4)
				var value := lerpf(lerpf(seed_map[a],seed_map[b],u),
					lerpf(seed_map[(a+16)%256],seed_map[(b+16)%256],u),v)
				grain.set_pixel(x,y,Color(value,rng.randf(),0))
		grain.generate_mipmaps()
		_grain = ImageTexture.create_from_image(grain)
	_surface.shader = HIDE
	_surface.set_shader_parameter("grain",_grain)
	var light := _aura.lerp(Color("cee5ff"),0.56)
	_surface.set_shader_parameter("glimmer",Vector3(light.r,light.g,light.b))
	_surface.set_shader_parameter("lacquer",0.88 if _id in ["slime","kraken"] else 0.46 if _id in ["sovereign","source"] else 0.15)
	_surface.set_shader_parameter("scale",0.39 if _id=="kraken" else 0.75)

func _joint(parent: Node3D, clay: Clay, pos := Vector3.ZERO, radiant := false) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = clay.finish()
	shape.position = pos
	if radiant:
		shape.material_override = _lit
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shape)
	return shape

func pose(time: float, state: String, phase: float, stage: int, hit: float, reduced: bool) -> void:
	if not is_instance_valid(_body):
		return
	var t := 0.0 if reduced else time
	var p := clampf(phase,0.0,1.0)
	var wind := smoothstep(0.0,0.84,p) if state=="tell" else 0.0
	var strike := 0.0
	if state=="strike":
		wind = 1.0-smoothstep(0.0,0.4,p)
		strike = smoothstep(0.0,0.4,p)
	elif state=="rest":
		strike = 1.0-smoothstep(0.0,0.26,p)
	var shift := sin(PI*p) if state=="shift" else 0.0
	var down := smoothstep(0,1,p) if state=="death" else 0.0
	# The contact flash is immediate. The mass of the body follows the
	# blow, settling after the head. Keep attack silhouettes readable.
	var flash := clampf(hit,0,1)
	var age := 1.0-flash
	var weight := 0.44 if state in ["strike","tell"] else 1.0
	if reduced: weight *= 0.42
	var flinch := weight*(smoothstep(0.0,0.19,age)-smoothstep(0.19,0.92,age))
	var settle := weight*(smoothstep(0.23,0.66,age)-smoothstep(0.66,1.0,age))
	var stun := 1.0 if state=="stunned" else 0.0
	var walk := sin(p*TAU) if state=="close" else 0.0
	var accent := maxf(shift,maxf(0.65*wind,flash))
	if reduced:
		accent *= 0.24
	var hue := Color("ffe1ac") if flash>0.0 else _aura
	var energy := accent*(0.50 if flash>0.0 else 0.28)
	var response := Vector3(hue.r,hue.g,hue.b)*energy
	if not response.is_equal_approx(_response):
		_surface.set_shader_parameter("response",response)
		_response = response
	_body.position = Vector3(0,0,-flinch*0.091)
	_body.rotation = Vector3(-0.095*flinch+0.027*settle+0.16*stun+0.13*down,0.053*flinch,down*0.13)
	_body.scale = Vector3(1+down*0.1,1-0.83*down-0.08*stun+shift*0.06,1+0.10*down)
	if _special:
		_special.call("pose",t,state,p,stage,flinch,reduced)
		return
	var beat := sin(t*(2.3+stage*0.15))
	var nod := 0.16*weight*(smoothstep(0.0,0.1,age)-smoothstep(0.10,0.59,age))
	match _id:
		"slime":
			var squash := 1.0+0.043*beat-0.17*wind+0.16*strike-0.13*flinch+0.06*absf(walk)
			_body.scale *= Vector3(1.0/sqrt(squash),squash,1.0/sqrt(squash))
			_body.rotation.x += -0.06*wind+0.19*strike
			_head.rotation = Vector3(-0.10+strike*0.23,0.22*beat,0.13+0.10*sin(t*3.1))
			_core.scale.y = 1.0-0.32*wind
		"stone":
			_head.position.y = 1.53+0.042*beat-0.14*wind-0.22*strike
			_head.rotation.x = -0.16*wind+0.29*strike-nod
			_head.rotation.y = -0.25*wind+0.13*strike
			_core.scale = Vector3.ONE*(1.0+0.09*beat+0.32*wind)
			for i: int in 2:
				var step := walk if i==0 else -walk
				_legs[i].position.y = 0.22*maxf(0,step)
				_legs[i].position.z = 0.24*step
				_arms[i].rotation.x = -0.14+0.20*step-(2.36 if i==0 else 1.71)*wind-strike*0.80
				_arms[i].rotation.z = (1.0 if i==0 else -1.0)*(0.23+0.28*wind+0.05*beat)
		"kraken":
			_head.position.y = 2.45+0.10*beat+0.21*wind-0.21*strike
			_head.rotation.x = -0.21*wind+0.15*strike-nod
			_core.scale.y = 1.0-0.32*wind+0.07*strike
			_core.rotation.y = -0.054*sin(t*1.6)*(1.0-wind)
			for i: int in _arms.size():
				var sign_x := 1.0 if i%2==0 else -1.0
				var wave := sin(t*2.65+i*1.34)
				var high := 1.0 if i<4 else 0.20
				_arms[i].rotation = Vector3(high*(wave*0.15-0.46*wind+0.97*strike),
					sign_x*(0.16*wave-0.54*strike),sign_x*high*(0.12*wave+0.27*wind-0.39*strike))
		"wyrm":
			_head.position.y = 2.84+0.10*beat+0.17*wind-0.25*strike
			_head.position.z = 0.26+0.05*sin(t*2.6)-0.34*wind+0.62*strike
			_head.rotation.x = -0.34*wind+0.23*strike+0.055*beat-nod
			_head.rotation.y = 0.17*sin(t*1.6)*(1.0-strike)
			_jaw.rotation.x = 0.11+0.040*beat+0.66*wind-0.10*strike
			_core.scale.y = 1.0-0.28*wind
			for i: int in _arms.size():
				var u := i/float(_arms.size()-1)
				_arms[i].position.x = 0.08*sin(t*2.5-i*0.58)
				_arms[i].position.z = -0.69*sin(u*PI)+u*_head.position.z
				_arms[i].position.y = 0.37+u*(_head.position.y-0.8)
				_arms[i].rotation.x = -0.22*cos(PI*u)+0.13*u*strike

# Sloping black orbital rims and a vertical slit let the gaze read from
# either side of the lane. All lit details sit in front of the socket.
func _predator_eye(b: Clay, origin: Vector3, side: float, angle: float, r: float) -> void:
	var tilt := Vector3(-0.21,side*angle,side*0.41)
	var frame := Basis.from_euler(tilt)
	b.ell(origin,Vector3(0.34,0.17,0.11)*r,INK,tilt)
	b.ell(origin+frame.z*r*0.066,Vector3(0.264,0.119,0.087)*r,LAVA,tilt)
	b.ell(origin+frame.z*r*0.117,Vector3(0.196,0.080,0.067)*r,AMBER,tilt)
	b.ell(origin+frame.z*r*0.164,Vector3(0.037,0.099,0.031)*r,INK,tilt)
	b.ell(origin+frame.z*r*0.17+Vector3(0.046,0.04,0)*r,Vector3.ONE*0.028*r,IVORY,Vector3.ZERO,6)

func _slime() -> void:
	var b := Clay.new()
	var gel := Color("19634f")
	b.loft([[0.04,1.06,1.0,0,0],[0.30,1.33,1.17,0,0],[0.72,1.28,1.15,0,0.04],[1.05,1.19,1.11,0,0.07],[1.38,0.92,0.86,0.04,0.02],[1.59,0.51,0.5,0.09,0],[1.66,0.08,0.08,0.09,0]],gel,20)
	for i: int in 11:
		var dir := Vector3(sin(TAU*i/11.0),0,cos(TAU*i/11.0))
		b.ell(dir*1.06+Vector3.UP*0.22,Vector3(0.40,0.22,0.39),Color("216d63") if i%2 else Color("359269"),Vector3.ZERO,8)
	for side: float in [-1.0,1.0]:
		for i: int in 5:
			var a := 0.97+0.48*i
			var n := Vector3(sin(a)*side,0,cos(a))
			var root := n*1.08+Vector3.UP*(0.79+0.13*(i%2))
			b.tube([root+n*0.12-Vector3.UP*0.51,root,root-n*0.26+Vector3.UP*0.47,root+n*0.19+Vector3.UP*(0.69+0.08*(i%2))],[0.18,0.29,0.20,0.01],Color("296446") if i%2 else Color("194743"),7)
			b.tube([root+n*0.20-Vector3.UP*0.42,root+n*0.24,root-n*0.16+Vector3.UP*0.43],[0.02,0.077,0.01],Color("6eba74"),6)
		b.tube([Vector3(0,1.06,1.21),Vector3(0.54*side,1.26,0.98),Vector3(0.93*side,1.44,0.53)],[0.086,0.144,0.025],Color("133739"),7)
		b.tube([Vector3(0.035*side,1.10,1.24),Vector3(0.52*side,1.35,0.99),Vector3(0.83*side,1.42,0.66)],[0.027,0.061,0.006],Color("87c363"))
	b.ell(Vector3(0,0.63,1.10),Vector3(0.77,0.25,0.25),INK)
	for i: int in range(-3,4):
		var u := i/3.0
		var p := Vector3(u*0.61,0.80-0.10*absf(u),1.31-0.12*u*u)
		b.tube([p,p+Vector3(-0.044*u,-0.25+0.09*(i%2),0.042)],[0.080,0.001],Color("eedfa4"),5)
	_joint(_body,b)
	for side: float in [-1.0,1.0]:
		_predator_eye(b,Vector3(0.526*side,0,1.084),side,0.55,1.09)
	_core = _joint(_body,b,Vector3(0,1.03,0),true)
	b.loft([[0,0.435,0.43,0,0],[0.07,0.5,0.5,0,0],[0.20,0.49,0.49,0,0]],BRASS)
	for i: int in 7:
		var dir := Vector3(sin(TAU*i/7.0),0,cos(TAU*i/7.0))
		var summit := dir*0.68+Vector3.UP*(0.73 if i==0 else 0.52)
		b.tube([dir*0.41+Vector3.UP*0.09,dir*0.48+Vector3.UP*0.26,summit],[0.25,0.16,0.008],Color("ca8436"),5)
		b.tube([dir*0.54+Vector3.UP*0.06,dir*0.62+Vector3.UP*0.24,summit],[0.048,0.046,0.008],AMBER,5)
		b.ell(summit,Vector3.ONE*0.047,IVORY,Vector3.ZERO,6)
		b.ell(dir*0.555+Vector3.UP*0.20,Vector3(0.10,0.142,0.10),Color("b72f49"),Vector3.ZERO,6)
	_head = _joint(_body,b,Vector3(0.08,1.51,0))

# Hammered, bevelled slabs are cheaper than subdividing the titan's armor.
func _slab(b: Clay, at: Vector3, half: Vector3, stone: Color, slope := 0.0) -> void:
	var r := Basis(Vector3.BACK,slope)
	var lower: Array[Vector3] = []
	var upper: Array[Vector3] = []
	var cap: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-0.7,1),Vector2(0.7,1),Vector2(1,0.6),Vector2(1,-0.7),Vector2(0.65,-1),Vector2(-0.6,-1),Vector2(-1,-0.7),Vector2(-1,0.55)]:
		var v := Vector3(corner.x,0,corner.y)
		lower.append(at+r*((v*0.78-Vector3.UP)*half))
		upper.append(at+r*((v+Vector3.UP*0.58)*half))
		cap.append(at+r*((v*0.73+Vector3.UP)*half))
	for i: int in 8:
		b.quad(lower[i-1],lower[i],upper[i],upper[i-1],stone.darkened(0.08*(i%3)))
		b.quad(upper[i-1],upper[i],cap[i],cap[i-1],stone.lightened(0.13))
		b.tri(at+r*(Vector3.UP*half.y),cap[i-1],cap[i],stone.lightened(0.04))
		b.tri(at-r*(Vector3.UP*half.y),lower[i],lower[i-1],stone.darkened(0.18))

func _stone() -> void:
	var b := Clay.new()
	var basalt := Color("514758")
	var ash := Color("837076")
	for s: float in [1.0,-1.0]:
		b.tube([Vector3(0,0.20,0),Vector3(s*0.14,0.99,0.15),Vector3(-s*0.10,1.77,0)],[0.38,0.35,0.42],INK)
		_slab(b,Vector3(0,0.26,0.16),Vector3(0.58,0.25,0.74),basalt)
		_slab(b,Vector3(0,0.75,0.06),Vector3(0.48,0.32,0.52),ash,-s*0.14)
		_slab(b,Vector3(s*0.08,1.33,0.01),Vector3(0.51,0.34,0.50),basalt,s*0.23)
		for i: int in 3:
			_slab(b,Vector3((i-1)*0.335,0.16,0.86),Vector3(0.16,0.14,0.22),ash)
		b.tube([Vector3(-0.29,0.95,0.44),Vector3(0,1.05,0.51),Vector3(0.29,0.95,0.44)],[0.052],LAVA)
		_legs.append(_joint(_body,b,Vector3(s*0.73,0,0)))
	b.loft([[-0.10,0.81,0.59,0,0],[0.54,0.96,0.74,0,0],[1.77,1.39,0.86,0,0],[2.28,0.99,0.67,0,0]],INK,8)
	for k: int in 4:
		_slab(b,Vector3(0,0.13+0.305*k,0),Vector3(0.92+0.08*k,0.17,0.78+0.05*k),basalt)
		b.tube([Vector3(-0.78,0.27+k*0.3,0.68),Vector3(0,0.14+k*0.3,0.79+0.05*k),Vector3(0.78,0.27+k*0.3,0.68)],[0.035],LAVA)
	for s: float in [-1.0,1.0]:
		_slab(b,Vector3(s*0.78,1.77,0.14),Vector3(0.78,0.55,0.83),ash,s*0.4)
		b.tube([Vector3(s*0.98,2.0,-0.29),Vector3(s*1.27,2.99,-0.50)],[0.42,0.01],basalt,5)
		b.tube([Vector3(s*0.57,1.62,0.96),Vector3(s*1.18,1.97,0.99)],[0.052],AMBER)
	_slab(b,Vector3(0,2.69,0.15),Vector3(0.75,0.63,0.71),basalt)
	for s: float in [-1.0,1.0]:
		_slab(b,Vector3(s*0.32,2.97,0.30),Vector3(0.46,0.31,0.79),ash,s*0.35)
		b.tube([Vector3(s*0.58,2.88,0.61),Vector3(s*0.49,3.20,0.31),Vector3(s*0.57,3.44,0.08)],[0.094,0.073,0.01],AMBER,5)
	b.tube([Vector3(0,1.56,0.76),Vector3(0,1.56,1.09),Vector3(0,1.56,1.16)],[0.69,0.63,0.53],BRASS,12)
	b.tube([Vector3(0,1.56,1.16),Vector3(0,1.56,1.21)],[0.52],INK,12)
	for i: int in 10:
		var a := TAU*i/10.0
		b.ell(Vector3(sin(a)*0.56,1.56+cos(a)*0.56,1.12),Vector3.ONE*0.059,AMBER,Vector3.ZERO,6)
	_head = _joint(_body,b,Vector3.UP*1.53)
	for s: float in [-1.0,1.0]:
		b.tube([Vector3(0,2.4,0.87),Vector3(s*0.62,2.62,0.88),Vector3(s*0.75,2.67,0.48)],[0.052,0.091,0.028],LAVA)
	_joint(_head,b,Vector3.ZERO,true)
	b.ell(Vector3.ZERO,Vector3(0.38,0.38,0.17),LAVA)
	b.ell(Vector3(0,0,0.108),Vector3(0.235,0.235,0.12),AMBER)
	b.ell(Vector3(0,0,0.20),Vector3.ONE*0.109,IVORY)
	_core = _joint(_head,b,Vector3(0,1.56,1.22),true)
	for s: float in [1.0,-1.0]:
		b.tube([Vector3.ZERO,Vector3(s*0.14,-0.94,-0.09),Vector3(s*0.13,-1.8,0.38)],[0.38,0.33,0.41],INK)
		_slab(b,Vector3.ZERO,Vector3(0.65,0.64,0.77),basalt,-s*0.17)
		_slab(b,Vector3(s*0.04,0.25,0.0),Vector3(0.68,0.39,0.75),ash,-s*0.16)
		for j: int in 4:
			_slab(b,Vector3(s*0.10,-0.65-j*0.257,0.11*j),Vector3(0.44,0.135,0.44),BRASS if j%2 else basalt,s*0.11)
		_slab(b,Vector3(s*0.12,-1.89,0.41),Vector3(0.65,0.54,0.61),ash)
		for j: int in 4:
			_slab(b,Vector3((j-1.5)*0.254+s*0.13,-2.13,0.92),Vector3(0.125,0.30,0.24),basalt)
		b.tube([Vector3(-0.41,-1.84,0.97),Vector3(0,-1.67,1.02),Vector3(0.49,-1.82,0.98)],[0.055],AMBER)
		_arms.append(_joint(_head,b,Vector3(s*1.33,1.79,0)))

func _kraken() -> void:
	var b := Clay.new()
	var sea := Color("245e79")
	var coral := Color("af365a")
	# The lower curl sockets need a continuous mantle when the skull rises.
	b.loft([[0.23,0.67,0.60,0,-0.05],[0.53,1.12,0.94,0,-0.12],[1.03,1.17,0.99,0,-0.11],[1.77,0.81,0.79,0,0.04]],Color("20375d"),14)
	for i in 9:
		var dir := Vector3(sin(i*TAU/9.0),0,cos(i*TAU/9.0))
		b.tube([dir*0.73+Vector3.UP*1.43,dir*0.90+Vector3.UP*0.89,dir*0.84+Vector3.UP*0.48],
			[0.18,0.22,0.06],Color("25536a"),6)
	_joint(_body,b)
	b.loft([[-1.48,0.51,0.60,0,0],[-0.95,1.16,1.09,0,0],[-0.10,1.47,1.30,0,0],[0.71,1.21,1.11,0,-0.12],[1.52,0.62,0.66,0,-0.32],[1.91,0.06,0.11,0,-0.43]],sea,16)
	for side: float in [-1.0,1.0]:
		for k: int in 4:
			var root := Vector3(side*(1.00-0.06*k),0.81-0.39*k,-0.42)
			b.tube([root,root+Vector3(side*0.42,0.34,-0.41),root+Vector3(side*0.62,0.52,-0.69)],[0.34,0.16,0.001],TEAL,5)
		# An orbital ridge surrounds the enormous golden eye.
		for k: int in 7:
			var a := TAU*k/14.0
			var p := Vector3(sin(a)*side,cos(a)*0.80,1.0)
			b.tube([p,p+Vector3(p.x*0.16,p.y*0.16,-0.03)],[0.115,0.06],coral,6)
		for i: int in 5:
			var p := Vector3(side*(0.46+i*0.117),1.32-i*0.13,0.03+0.11*i)
			b.ell(p,Vector3.ONE*0.123,TEAL if i%2 else MINT,Vector3.ZERO,6)
		b.tube([Vector3(0,0.94,1.02),Vector3(side*0.82,0.73,0.98),Vector3(side*1.32,0.21,0.63)],[0.17,0.21,0.04],DEEP)
	b.ell(Vector3(0,0,1.01),Vector3(1.06,0.91,0.61),Color("101626"),Vector3.ZERO,16)
	for sign_x: float in [-1.0,1.0]:
		# Tapered bony plates follow the hood over the eye.
		for i in 3:
			var x := sign_x*(0.18+i*0.18)
			var p := Vector3(x,0.77,0.94-0.12*i)
			b.tube([p,p+Vector3(x*0.27,0.38,-0.24),p+Vector3(-x*0.52,0.88-i*0.084,-0.84)],
				[0.032,0.073,0.007],Color("328592"),5)
		var lid := [Vector3(0,0.77,1.23),Vector3(0.44*sign_x,0.66,1.33),Vector3(0.83*sign_x,0.37,1.25),Vector3(1.02*sign_x,0,0.98)]
		b.tube(lid,[0.075,0.098,0.071,0.023],Color("2a5261"),7)
		b.tube([lid[0]+Vector3(0,0,0.072),lid[1]+Vector3(0,0,0.088),lid[2]+Vector3(0,0,0.064)],
			[0.007,0.024,0.005],Color("72e8d6"),5)
	for k: int in 5:
		var x := (k-2)*0.34
		b.tube([Vector3(x,-0.70,0.66),Vector3(x+0.18,-1.35,0.85),Vector3(x,-1.89,0.97),Vector3(x-0.18,-1.98,1.27)],[0.21,0.15,0.085,0.006],TEAL,7)
	_head = _joint(_body,b,Vector3.UP*2.45)
	# A convex iris of amber rays narrowing to the vertical pupil.
	var strata := [Vector3(0.84,0.69,0.00),Vector3(0.78,0.65,0.19),
		Vector3(0.68,0.58,0.32),Vector3(0.51,0.49,0.42),Vector3(0.26,0.48,0.48),Vector3(0.156,0.46,0.50)]
	var colors := [Color("421e32"),Color("a13e25"),Color("ea7426"),Color("ffb52e"),Color("ffe677")]
	for i in 36:
		var t := TAU*i/36.0
		var v := TAU*(i+1)/36.0
		var left := Vector3(cos(t),sin(t),1)
		var right := Vector3(cos(v),sin(v),1)
		for k in colors.size():
			var pigment: Color = colors[k]
			var shade := clampf(0.11+0.15*sin(i*18.3+k*0.43)+0.09*sin(t),0,0.34)
			b.quad(left*strata[k],right*strata[k],right*strata[k+1],left*strata[k+1],pigment.darkened(shade))
		b.tri(left*strata[-1],right*strata[-1],Vector3(0,0,0.555),Color("150e25"))
	b.ell(Vector3(-0.18,0.24,0.49),Vector3(0.11,0.076,0.038),Color("fff5dd"),Vector3(0,0,0.4),8)
	b.ell(Vector3(0.16,-0.18,0.515),Vector3.ONE*0.035,Color("d8fff7"),Vector3.ZERO,6)
	_core = _joint(_head,b,Vector3(0,0,1.41),true)
	# Four arched limbs strike in alternating pairs above four grounded curls.
	for i: int in 8:
		var s := 1.0 if i%2==0 else -1.0
		var high := i<4
		var fore := i%4<2
		var path: Array[Vector3] = []
		var radii: Array[float] = []
		for k: int in 13:
			var u := k/12.0
			var x := s*(u*2.25+sin(PI*u)*0.41)
			var y := 2.72*smoothstep(0.07,0.89,u)-0.59*u if high else -0.33*sin(PI*u)+pow(u,4)*0.73
			var z := (1.0 if fore else -1.0)*(1.35*u+0.65*sin(TAU*u))
			if not fore and high:
				y += 0.56*sin(PI*u)
				x *= 0.86
			var p := Vector3(x,y,z)
			var r := lerpf(0.44,0.013,pow(u,1.30))
			path.append(p)
			radii.append(r)
			if k<10 and k>0:
				var pad := p+Vector3(0,0.56,0.81)*r
				b.ell(pad,Vector3.ONE*r*0.42,MINT if fore else coral,Vector3.ZERO,5)
				b.ell(pad+Vector3(0,0.14,0.20)*r,Vector3.ONE*r*0.22,DEEP,Vector3.ZERO,5)
		b.tube(path,radii,sea if fore else Color("80406b"),8)
		_arms.append(_joint(_body,b,Vector3(s*0.74,1.72 if high else 0.58,0.25 if fore else -0.47)))

func _wyrm() -> void:
	var b := Clay.new()
	var sand := Color("ae7448")
	var chitin := Color("472933")
	var soot := Color("291e28")
	var horn := Color("cca36d")
	b.tube([Vector3(0,0.52,0),Vector3(1.13,0.41,-0.65),Vector3(1.21,0.39,-1.86),Vector3(-0.68,0.37,-2.08),Vector3(-0.96,1.52,-2.38)],[0.77,0.54,0.39,0.26,0.01],chitin,10)
	for i: int in 6:
		b.ell(Vector3(1.22,0.53,-0.69-0.184*i),Vector3(0.52-0.029*i,0.45,0.20),sand if i%2 else BRASS,Vector3.ZERO,8)
	_joint(_body,b)
	for i: int in 7:
		var r := 0.83+i*0.04
		b.loft([[-0.37,r*0.7,r*0.7,0,0],[0.13,r,r,0,0],[0.28,r*0.86,r*0.89,0,0]],chitin,12)
		b.loft([[-0.17,r*0.94,r*0.95,0,0],[0.09,r*1.025,r*1.025,0,0],[0.13,r*1.03,r*1.03,0,0]],sand if i%2 else BRASS,12)
		for side: float in [-1.0,1.0]:
			b.tube([Vector3(side*0.68,0,-0.35),Vector3(side*1.11,0.46,-0.91)],[0.245,0.005],IVORY,5)
		_arms.append(_joint(_body,b))
	b.ell(Vector3(0,0.36,0.38),Vector3(1.18,0.76,1.28),chitin)
	b.loft([[0.05,1.03,1.32,0,0.46],[0.36,1.18,1.55,0,0.41],[0.81,0.65,1.26,0,0.29],[1.02,0.14,0.99,0,0.16]],sand,10)
	# Dark roof of the mouth behind the opposed fang rows.
	b.ell(Vector3(0,-0.066,0.77),Vector3(0.94,0.25,1.05),INK)
	for i: int in 4:
		var rise := 0.87+0.093*i
		var z := 1.43-0.47*i
		for side: float in [-1.0,1.0]:
			var outer := Vector3((0.48+0.15*i)*side,rise-0.19,z-0.31)
			var peak := Vector3(0,rise+0.16,z-0.47)
			var front := Vector3(0,rise-0.084,z+0.30)
			b.tri(outer,front,peak,Color("855233") if side>0 else Color("965d39"))
			b.tri(outer,peak,Vector3(0,rise-0.10,z-0.56),chitin)
			b.tube([outer,front],[0.047,0.023],horn,5)
	for s: float in [-1.0,1.0]:
		for k: int in 3:
			b.tube([Vector3(0.88*s,0.67-0.30*k,0.12),Vector3(1.27*s,1.10-k*0.37,-0.53),Vector3(1.44*s,1.37-k*0.45,-0.91)],[0.36,0.22,0.003],horn if k%2==0 else BRASS,5)
		b.tube([Vector3(0.54*s,0.69,0.59),Vector3(0.84*s,1.32,0.21),Vector3(1.12*s,1.61,-0.35)],[0.235,0.124,0.001],horn,5)
		b.tube([Vector3(0.56*s,0.52,1.72),Vector3(1.02*s,0.91,1.14),Vector3(1.37*s,1.12,0.50)],[0.06,0.188,0.014],chitin,5)
		b.tube([Vector3(0.50*s,0.53,1.81),Vector3(0.94*s,0.97,1.19),Vector3(1.31*s,1.21,0.48)],[0.033,0.093,0.002],horn,5)
		b.tube([Vector3(0.21*s,0.39,1.93),Vector3(0.34*s,0.57,1.77),Vector3(0.52*s,0.67,1.49)],[0.025,0.055,0.012],soot,5)
		var tusk := Vector3(0.51*s,0.28,1.73)
		b.tube([tusk,tusk+Vector3(0.115*s,-0.48,0.09),tusk+Vector3(0.058*s,-0.81,-0.06),tusk+Vector3(-0.05*s,-0.91,-0.29)],[0.18,0.127,0.073,0.001],IVORY,7)
		for k: int in 6:
			var tip := Vector3(s*(0.95-0.016*k*k),0.15,0.56+k*0.25)
			b.tube([tip,tip+Vector3(-s*0.03,-0.45-0.13*(k%2),-0.053)],[0.145,0.002],IVORY,5)
	_head = _joint(_body,b)
	for side: float in [-1.0,1.0]:
		_predator_eye(b,Vector3(0.996*side,0,1.15),side,1.01,1.63)
	_core = _joint(_head,b,Vector3.UP*0.571,true)
	b.ell(Vector3(0,-0.33,0.69),Vector3(0.94,0.29,1.13),chitin)
	b.ell(Vector3(0,-0.20,0.78),Vector3(0.79,0.16,0.98),Color("521827"))
	for s: float in [-1.0,1.0]:
		for k: int in 5:
			var base := Vector3(s*(0.80-k*k*0.012),-0.24,0.52+k*0.26)
			b.tube([base,base+Vector3(-s*0.08,0.30,0.045)],[0.125,0.002],IVORY,5)
	_jaw = _joint(_head,b,Vector3(0,0,0.10))
