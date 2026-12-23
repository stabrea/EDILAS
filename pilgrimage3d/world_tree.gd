extends Node3D
## The sanctuary is a stone raft held up by the living roots. Its four
## approaches share the room's ordinary integer coordinates and floor.
const Geo = preload("res://pilgrimage3d/hero_mesh.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const State = preload("res://core/state.gd")
const SUN := Color("ffdf88")
const EMBER := Color("f5b55c")
const JADE := Color("7cfbd6")
const MOON := Color("dcfff1")
const GOLD := Color("bf8740")
const OAK := Color("603e39")
const RIDGE := Color("a8754b")
const MARBLE := Color("486772")
const INK := Color("192b39")
const ROOT := Vector3(-0.48,0,-5.67)
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const FRONT := Vector3(0.70710678,0,0.70710678)
const SIDE := Vector3(0.70710678,0,-0.70710678)
const RISE := Vector3(-0.39926,0.82534,-0.39926)
const TWIST := 2.39996323
var _rng := RandomNumberGenerator.new()
var _stone := Batch.new()
var _leaves := Geo.new()
var _sparks := Geo.new()
var _spray := Geo.new()
var _ray := Geo.new()
var _winds: Array[ShaderMaterial] = []
var _halo: Node3D
var _young: Node3D
var _orb: Node3D
var _sun := OmniLight3D.new()
var _heart := OmniLight3D.new()
var _guardian: Node3D
var _ilyra_head: MeshInstance3D
var _ilyra_arm: MeshInstance3D
var _ilyra_seed: MeshInstance3D
var _threads: MeshInstance3D
var _glass: MeshInstance3D
var _fruit: MeshInstance3D
var _clock := -1.0
static var _baked: Dictionary[String,ArrayMesh] = {}

func _ready() -> void:
	_rng.seed = 147206
	if _baked.is_empty():
		_sky()
		_court()
		_shrine()
		_wellspring()
		_great_oak()
		_temple()
		var layers := _stone.bake(true)
		_baked["Basalt"] = layers[0]
		_baked["Sunstone"] = layers[1]
		_baked["Mantle"] = _leaves.finish()
		_baked["Pollen"] = _sparks.finish()
		_baked["Falls"] = _spray.finish()
		_baked["Veil"] = _ray.finish()
	for label: String in _baked:
		var surface := _piece(self,label,_baked[label])
		if label!="Basalt":
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if label in ["Mantle","Pollen","Falls","Veil"]:
			var mat := ShaderMaterial.new()
			var shader := Shader.new()
			shader.code = _shader(label)
			mat.shader = shader
			surface.material_override = mat
			_winds.append(mat)
	_orrery()
	_ilyra()
	_relics()
	_heart.light_color = Color("38ffc8")
	_heart.omni_range = 6.4
	_heart.position = Vector3(0.4,2,-3)
	add_child(_heart)
	_sun.light_color = Color("ffd29a")
	_sun.omni_range = 9.8
	_sun.position = Vector3(-2.7,4.5,1.4)
	_sun.light_energy = 1.48
	add_child(_sun)
	_pose(0.0)

func _piece(parent: Node3D, label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	parent.add_child(item)
	return item

func sync(s: State, reduced: bool) -> void:
	if not is_node_ready(): return
	# The visible relics are a projection of the signed choices. Looking at
	# the sanctuary neither advances the rite nor consumes its daily gift.
	var pact: Dictionary = s.flags.get(&"covenant",{})
	var branch: String = pact.get("branch","open")
	_threads.visible = branch=="bound"
	_glass.visible = branch=="freed"
	_fruit.visible = pact.get("prayer","")=="orchard" and s.day==pact.get("day",-1)
	_heart.light_color = Color("ff5179") if _threads.visible else Color("ffce51") if _fruit.visible else Color("38ffc8")
	var t := 0.0 if reduced else s.elapsed
	if _clock==t: return
	_clock = t
	_pose(t)

func _pose(t: float) -> void:
	for material: ShaderMaterial in _winds:
		material.set_shader_parameter("clock",t)
	_pose_ilyra(t)
	_halo.rotation.z = fmod(t*0.045,TAU)
	_young.rotation.z = sin(1.8*t)*0.044
	_orb.position.y = 0.79+sin(t*2.28)*0.093
	_orb.rotation.y = fmod(t*0.58,TAU)
	_heart.light_energy = 1.46+sin(t*1.6)*0.19

func _shader(label: String) -> String:
	var start := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock = 0.0;
"""
	var suffix := """
void fragment() { ALBEDO=COLOR.rgb; }
"""
	match label:
		"Mantle": return start+"""
void vertex(){
	float wind = sin(clock*1.43 + VERTEX.x*0.74 + VERTEX.z*1.16);
	float twig = cos(clock*2.34+VERTEX.y*2.23+VERTEX.z*1.98);
	VERTEX.x += 0.057*wind;
	VERTEX.y += 0.041*twig+0.032*wind;
	COLOR.rgb *= (0.98+0.047*wind+0.035*twig);
}"""+suffix
		"Pollen": return start+"""
void vertex(){
	float seed = COLOR.a*60.0;
	float p = fract(clock*(0.116+0.063*fract(seed))+COLOR.a);
	VERTEX.y += p*2.6;
	VERTEX.xz += vec2(sin(seed+clock),cos(2.14*seed+clock*0.6))*0.32;
	COLOR.rgb *= 0.62+0.63*sin(p*3.14159);
}"""+suffix
		"Falls": return start+"""
varying vec3 pos;
void vertex(){ pos=VERTEX; }
void fragment(){
	float w = fract(pos.y*0.32+clock*0.8+pos.x*0.72+pos.z*0.77);
	float spray = smoothstep(0.64,1.0,w)*smoothstep(-5.0,0.0,pos.y);
	ALBEDO=COLOR.rgb*mix(0.46,1.0,smoothstep(-6.0,0.0,pos.y))+spray*vec3(0.16,0.21,0.18);
}"""
		_: return """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float clock = 0.0;
void fragment(){
	ALBEDO=COLOR.rgb;
	ALPHA=COLOR.a*(0.97+0.03*cos(clock));
}"""

func _rad(a: float) -> Vector3:
	return X*cos(a)+Z*sin(a)

func _ring(g: Geo, c: Vector3, radius: float, width: float, tone: Color,
		u: Vector3 = X,v: Vector3 = Z,steps: int = 40) -> void:
	for n: int in steps:
		var a := TAU*n/steps
		var b := TAU*(n+1)/steps
		var r := u*cos(a)+v*sin(a)
		var q := u*cos(b)+v*sin(b)
		g.quad(c+r*radius,c+q*radius,c+q*(radius+width),c+r*(radius+width),tone)

func _star(g: Geo, c: Vector3, width: float, height: float, tint: Color, u: Vector3 = SIDE, v: Vector3 = RISE) -> void:
	g.quad(c+u*width,c+v*height,c-u*width,c-v*height,tint)

func _jewel(g: Geo,c: Vector3, size: float, tone: Color) -> void:
	for i: int in 6:
		var a := c+_rad(i*PI/3.0)*size*0.52
		var b := c+_rad((i+1)*PI/3.0)*size*0.52
		g.tri(a,b,c+UP*size,tone.lightened(float(i%3)*0.19))
		g.tri(b,a,c-UP*size*0.68,tone.darkened(float(i%3)*0.12))

func _cloud(p: Vector3, span: Vector3, bottom: Color, top: Color, volume: int) -> void:
	# Three irregular rising shelves, then folded clusters of smaller leaves.
	var behind := p-UP*span.y*0.42
	for i: int in 9:
		var a := TAU*i/9
		var b := TAU*(i+1)/9
		var e := p+_rad(a)*span
		var f := p+_rad(b)*span
		_leaves.tri(e,f,behind,bottom)
		_leaves.tri(e,f,p+UP*span.y,bottom.lerp(top,0.42+0.12*cos(a)))
	for i: int in volume:
		var d := _rad(i*TWIST)
		var r := sqrt(float(i)/volume)
		var node := p+d*span*r+UP*span.y*(0.9-r*0.78+_rng.randf_range(-0.23,0.35))
		var tint := bottom.lerp(top,clampf(0.84-0.45*r+_rng.randf_range(-0.26,0.32),0.0,1.0))
		var radius := _rng.randf_range(0.20,0.42)
		var peak := node+UP*span.y*radius
		for j: int in 5:
			var a := _rad(j*TAU/5.0+float(i))
			var b := _rad((j+1)*TAU/5.0+float(i))
			_leaves.tri(node+a*span*radius,node+b*span*radius,peak,tint.lightened(_rng.randf_range(0,0.12)))
		if i%2==0:
			_star(_leaves,peak,span.x*0.07,span.y*0.14,top)

func _sky() -> void:
	var g := _stone.lit
	# This gradient fills the gulf even on a very wide or folded display.
	# Two layers of distant spires sink towards the blue forest floor.
	for j: int in 32:
		var d := FRONT*(j-16)*3.8-UP*12.0
		var tint := Color("123344").lerp(Color("417a80"),smoothstep(8,16,j))
		g.quad(d-SIDE*50.0,d+SIDE*50.0,d+SIDE*50.0+FRONT*3.8,d-SIDE*50.0+FRONT*3.8,tint)
	for i: int in 54:
		var q := _rad(TWIST*i)
		var p := q*_rng.randf_range(10.5,24.0)
		p.y = _rng.randf_range(-6.0,2.3)-maxf(0,p.dot(FRONT)*0.68)
		var r := _rng.randf_range(0.85,2.3)
		var tint := Color("20465b").lerp(Color("528c8c"),_rng.randf_range(0.0,0.80))
		for j: int in 7:
			var a := p+_rad(j*TAU/7.0)*r
			var b := p+_rad((j+1)*TAU/7.0)*r
			g.quad(a,b,b-UP*13.0,a-UP*13.0,tint.darkened(0.12*(j%3)))
		_cloud(p,Vector3(r*1.25,1,r*1.25),tint,tint.lightened(0.23),7)
		if i%4==1:
			_fall(p+FRONT*r,SIDE,r*0.31)
	for i: int in 85:
		var p := Vector3(_rng.randf_range(-8.8,8.8),_rng.randf_range(-1.4,3.3),_rng.randf_range(-6.5,5.5))
		var hue := Color(SUN if i%3 else MOON,_rng.randf())
		var size := _rng.randf_range(0.01,0.047)
		_star(_sparks,p,size*0.70,size,hue)
		if i%7==0: _star(_sparks,p,size*1.8,size*0.24,hue)

func _fall(p:Vector3, across:Vector3,r:float) -> void:
	for i: int in 9:
		var a := p+across*r*(float(i)/4.5-1.0)
		var b := a+across*r*0.224
		var offset := FRONT*_rng.randf_range(0.0,0.18)-UP*_rng.randf_range(5,8)
		_spray.quad(a,b,b+offset,a+offset,Color("287488").lerp(Color("83edd4"),_rng.randf()))

func _court() -> void:
	var g := _stone.timber
	var l := _stone.lit
	_stone.box(Vector3(0,-0.38,0),Vector3(13.2,0.65,9.2),INK)
	for i: int in range(-6,7):
		for j: int in range(-4,5):
			var p := Vector3(i,-0.056,j)
			var worn := Color("59958a").lerp(Color("b6c8a2"),_rng.randf())
			if i==0 or j==-2:
				worn = Color("a5b19a").lerp(Color("c4c9a1"),_rng.randf())
			if absi(i)==6 or absi(j)==4:
				worn = Color("396469")
			_stone.box(p,Vector3(0.992,0.102,0.992),worn)
			var edge := 0.485
			for k: int in 4:
				var v := _rad(k*PI*0.5+PI*0.25)
				var tip := p+v*0.636+UP*0.052
				var e := UP.cross(v)
				g.tri(tip-v*0.051,tip+e*0.05,tip-e*0.05,GOLD)
			if absi(i)>=5 or absi(j)==4:
				for k: int in 5:
					var base := p+_rad(k*TWIST)*_rng.randf_range(0.1,edge)+UP*0.067
					g.tri(base-0.03*X,base+0.06*X,base+UP*_rng.randf_range(0.06,0.15)+Z*0.04,Color("66b46e"))
			for k: int in 3:
				var petal := p+_rad(_rng.randf()*TAU)*_rng.randf_range(0.05,0.47)+UP*0.065
				_star(g,petal,0.023,0.053,Color("f5cf89") if k==0 else Color("96cb68"),X,Z)
	# The four rim stones line up with the last navigable cell.
	for side: int in 4:
		var dir := _rad(side*PI*0.5)
		var lateral := UP.cross(dir)
		var end := 4 if side%2==0 else 6
		var foot := dir*(6.50 if side%2==0 else 4.50)
		for j in range(-end,end+1):
			var p := foot+lateral*j
			var h := _rng.randf_range(2.1,5.6)
			var tone := Color("21384a").lerp(Color("315a60"),_rng.randf())
			g.tube([p-UP*h-dir*0.4,p-UP*(h*0.53),p-UP*0.6,p-UP*0.20],[0.15,0.63,0.70,0.56],tone,6)
			g.tube([p-UP*0.47,p-UP*0.16,p-UP*0.02],[0.58,0.62,0.54],Color("476463"),6)
			if j%3==0:
				for n: int in 6:
					var base := p+dir*0.56+lateral*(0.12*n-0.33)
					var length := _rng.randf_range(0.4,2.2)
					var leaf := Color("2d7666").lerp(Color("6eaf7d"),_rng.randf())
					g.tube([base,base+dir*0.07-UP*(length*0.5),base-UP*length],[0.065,0.09,0.002],leaf,4)
			if j in [-2,3] and side in [0,1]:
				_fall(p+dir*0.64,lateral,0.42)
				_stone.glow(p+UP*0.017+dir*0.32,Vector3(0.75,0.02,0.75),Color("56c7c0"))
			if j%2==1:
				_cloud(p+dir*0.52,Vector3(0.86,0.41,0.66),Color("124844"),Color("66bf72"),12)
	for side: int in [-1,1]:
		for i: int in 7:
			var base := Vector3(side*(7.55+_rng.randf()*1.26),-2.7,-7.3+i*2.25)
			var h := maxf(0.48,-0.72*base.dot(FRONT)+_rng.randf_range(0.7,1.6))
			for k: int in 3:
				var point := base+_rad(k*TWIST)
				point.y = h-k*0.87 if side<0 else minf(h-k*0.87,-1.85)
				_cloud(point,Vector3(2.21,1.35,2.50),Color("113344"),Color("4da288"),17)
	# A knotted flower of gold inlaid into the centre of the paving.
	var hub := UP*0.017
	for r: float in [1.49,1.67,1.76]:
		_ring(g,hub,r,0.032,GOLD)
	for i in 12:
		var v := _rad(i*TAU/12)
		var e := v.cross(UP)
		_star(g,hub+v*0.88+UP*0.008,0.199,0.636,Color("295760"),e,v)
		_star(l,hub+v*0.88+UP*0.009,0.042,0.28,EMBER,e,v)
		_star(l,hub+v*1.63+UP*0.009,0.084,0.118,SUN,e,v)
	for side: int in [-1,1]:
		for offset: float in [0.0,0.20]:
			var start := Vector3(side*(1.45-offset),0.03,-0.80)
			var end := Vector3(side*(3.36-offset),0.03,-1.77)
			var dif := Vector3(0.03,0,0.025)
			l.quad(start-dif,start+dif,end+dif,end-dif,JADE)
	var gate := Vector3(0,0.055,4)
	_ring(l,gate,0.58,0.045,SUN)
	_ring(g,gate,0.50,0.026,INK)
	for i: int in [-1,1]:
		var a := gate+Z*0.28
		var b := gate+X*i*0.36-Z*0.14
		l.quad(a,b,b-Z*0.118,a-Z*0.118,MOON)

func _shrine() -> void:
	var g := _stone.timber
	var l := _stone.lit
	for x: int in [-4,4]:
		var p := Vector3(x,0,-2)
		g.tube([p,p+UP*0.12,p+UP*0.15,p+UP*0.28],[0.91,0.87,0.78,0.77],MARBLE,12)
		g.tube([p+UP*0.29,p+UP*0.34],[0.82,0.82],GOLD,12)
		g.tube([p+UP*0.342,p+UP*0.38],[0.76,0.76],INK,12)
		_ring(l,p+UP*0.39,0.68,0.025,SUN)
		for i: int in 8:
			var base := p+_rad(i*TAU/8)*0.73+UP*0.39
			_jewel(l,base,0.075,JADE)
	var path := Vector3(0,0.04,-3)
	_ring(l,path,0.81,0.052,SUN)
	for i: int in 16:
		var r := _rad(i*TAU/16)
		_star(l,path+0.91*r,0.059,0.104,JADE,UP.cross(r),r)
	for j: int in 3:
		var a := path+Z*(1.15+j*0.28)
		_star(g,a,0.21,0.13,GOLD,X,Z)

func _wellspring() -> void:
	var g := _stone.timber
	var l := _stone.lit
	var pond := Vector3(4,0.414,-2)
	l.tube([pond-UP*0.02,pond],[0.61,0.62],Color("1e969b"),20)
	for radius: float in [0.18,0.27,0.51]:
		_ring(l,pond+UP*0.011,radius,0.014,JADE)
	for i: int in 6:
		var b := pond+_rad(TWIST*i)*0.51
		for j: int in 4:
			g.ell(b+_rad(j*PI*0.5)*0.051,Vector3(0.077,0.033,0.048),Color("e49cbe"),Vector3.ZERO,4)
		_star(l,b+UP*0.035,0.036,0.049,SUN)
	var dirt := Vector3(-4,0.38,-2)
	g.ell(dirt,Vector3(0.61,0.13,0.61),OAK,Vector3.ZERO,12)
	for i: int in 14:
		var base := dirt+_rad(TWIST*i)*0.43+UP*0.09
		var leaf := _rad(TWIST*i)
		_star(g,base+leaf*0.088+UP*0.11,0.12,0.19,Color("6bc76f"),leaf.cross(UP),leaf*0.6+UP*0.8)

func _great_oak() -> void:
	var g := _stone.timber
	var l := _stone.lit
	var top := ROOT+UP*4.65-SIDE*1.15
	g.tube([ROOT-UP*5.0,ROOT-UP*1.0,ROOT+UP*0.4,ROOT+UP*2.08-SIDE*0.23,ROOT+UP*3.41-SIDE*1.07,top],
		[1.06,1.42,1.23,0.92,0.81,0.40],OAK,16)
	# The trunk twists into twelve living buttresses. Each one meets a vein of
	# sap that follows its crest, quite separate from the gold in the stones.
	for i: int in 12:
		var q := float(i)*TAU/12
		var arm := _rad(q)
		var root := ROOT+arm*1.35+UP*0.38
		var tip := ROOT+arm*2.75
		tip.y = -0.1 if arm.z>0 else -2.3
		tip.z = minf(-3.63,tip.z)
		var a := ROOT+_rad(q+0.38)*0.8+UP*1.84-SIDE*0.23
		var b := ROOT+_rad(q+1.12)*0.72+UP*3.28-SIDE*0.93
		var c := top+_rad(q+1.8)*0.34
		g.tube([tip,root,a,b,c],[0.05,0.37,0.26,0.16,0.07],OAK.lerp(RIDGE,_rng.randf_range(0.12,0.84)),7)
		if i%2==0:
			l.tube([tip+UP*0.09,root+arm*0.28+UP*0.18,a+_rad(q+0.38)*0.257,b+_rad(q+1.12)*0.17,c],[0.009,0.032,0.029,0.013,0.006],EMBER,4)
	for side: int in [-1,1]:
		for j: int in 5:
			var t := float(j)/4.0
			var shoulder := ROOT-SIDE*0.35+UP*(1.8+t*1.72)
			var bend := ROOT+SIDE*(-0.56+side*(1.28+t))+UP*(3.03+t*1.09)+FRONT*(t-0.5)*1.3
			var tip := ROOT+SIDE*(-1.19+side*(4.25-t*1.78))+UP*(3.7+t*1.58+(0.72 if side<0 else 0.0))+FRONT*_rng.randf_range(-0.9,0.15)
			var fork := bend.lerp(tip,0.68)-UP*0.24
			var crown := tip+UP*0.59
			g.tube([shoulder,bend,fork,tip,crown],[0.33,0.25,0.165,0.095,0.02],OAK.lerp(RIDGE,t),8)
			var branch := tip+SIDE*0.67*side-FRONT*0.47
			g.tube([fork,branch-UP*0.33,branch],[0.128,0.072,0.014],RIDGE,6)
			var hue := Color("2ae5b3").lerp(Color("fff393"),t*0.71)
			_cloud(crown,Vector3(1.35,0.81,1.23),Color("12655d"),hue,25)
			_cloud(branch,Vector3(1.05,0.68,0.99),Color("136c62"),hue,17)
			for k: int in 5:
				var n := crown+FRONT*0.77+SIDE*(k-2)*0.33
				var span := _rng.randf_range(0.72,2.02)
				var foot := n-UP*span
				g.tube([n,foot],[0.018,0.011],Color("56834d"),4)
				for step: int in 8:
					var bud := n.lerp(foot,float(step)/8)
					var across := SIDE*0.078*(-1 if step%2 else 1)
					_leaves.tri(bud,bud+across+UP*0.053,bud+across*1.32-UP*0.12,hue.darkened(0.24))
				if k%2==1: _jewel(l,foot,0.103,SUN)
	_cloud(top+UP*1.01,Vector3(2.4,0.96,1.77),Color("238880"),Color("ffffab"),44)
	var centre := ROOT+FRONT*1.04+UP*2.18-SIDE*0.29
	_jewel(l,centre,0.56,JADE)
	_jewel(l,centre+FRONT*0.214,0.28,MOON)
	_ring(l,centre,0.54,0.029,SUN,SIDE,RISE)

func _glow(p: Vector3, radii: Vector2, color: Color, alpha: float) -> void:
	var n := SIDE.cross(RISE)
	for i in 24:
		var a := TAU*i/24
		var b := TAU*(i+1)/24
		var index := _ray._verts.size()
		_ray._v(p,n,Color(color,alpha))
		_ray._v(p+SIDE*cos(a)*radii.x+RISE*sin(a)*radii.y,n,Color(color,0.0))
		_ray._v(p+SIDE*cos(b)*radii.x+RISE*sin(b)*radii.y,n,Color(color,0.0))
		_ray._face(index,index+1,index+2)

func _temple() -> void:
	var g := _stone.timber
	var l := _stone.lit
	var cross := ROOT+FRONT*1.04+UP*2.18-SIDE*0.29
	_glow(cross+FRONT*0.38,Vector2(1.52,1.44),JADE,0.25)
	_glow(cross+FRONT*0.39,Vector2(0.69,0.69),MOON,0.55)
	_glow(Vector3(4,1,-1.75),Vector2(0.95,1.23),JADE,0.20)
	_glow(Vector3(-4,1,-1.75),Vector2(0.95,1.23),SUN,0.23)
	for p: Vector3 in [Vector3(-6.95,0,2.55),Vector3(-6.82,0,-3.6),Vector3(-4.1,0,-5.34),Vector3(4.98,0,-5.53)]:
		var h := _rng.randf_range(2.63,4.38)
		var crest := p+UP*h
		g.tube([p-UP*1.59,p+UP*0.47,p+UP*0.65,crest-UP*0.42,crest],[0.54,0.46,0.33,0.24,0.36],MARBLE,8)
		for b: Vector3 in [p+UP*0.44,p+UP*0.60,crest-UP*0.38,crest]:
			g.tube([b,b+UP*0.087],[0.46,0.44],GOLD,8)
		for j: int in 8:
			var axis := _rad(j*PI/4.0)
			l.tube([crest+axis*0.26-UP*0.41,p+axis*0.328+UP*0.69],[0.021,0.012],JADE,4)
			if j%2==0:
				var k := crest+axis*0.33
				g.tube([k,k+axis*0.09+UP*0.45,k-axis*0.15+UP*0.87],[0.072,0.055,0.008],GOLD)
		_jewel(l,crest+UP*0.44,0.36,JADE)
		_glow(crest+UP*0.45+FRONT*0.24,Vector2(0.78,0.91),JADE,0.23)
	# Long translucent shafts are anchored at the crown and end at the floor.
	for i: int in 18:
		var origin := ROOT+UP*6.52+SIDE*_rng.randf_range(-5.22,3.4)
		var end := origin+FRONT*6.14-SIDE*2.5-UP*6.48
		var across := SIDE*_rng.randf_range(0.014,0.29)
		_ray.quad(origin-across,origin+across,end+across*1.88,end-across*1.88,Color("bfffe80c"))
	# Off-axis high boughs fill the horizon beyond the west wall.
	for i: int in 9:
		var c := Vector3(-7.44+i*1.46,0.35+_rng.randf()*1.15,-6.73)
		_cloud(c,Vector3(1.65,1.13,1.54),Color("0b4947"),Color("6bd996"),15)

func _orrery() -> void:
	var g := Batch.new()
	_halo = Node3D.new()
	_halo.name = "Dial"
	add_child(_halo)
	_halo.position = ROOT+FRONT*1.16+UP*2.17-SIDE*0.29
	_halo.basis = Basis(SIDE,RISE,SIDE.cross(RISE)).orthonormalized()
	for r: float in [0.665,0.745]:
		_ring(g.lit,Vector3.ZERO,r,0.016,SUN,X,UP)
	for i in 12:
		var axis := X*cos(TAU*i/12)+UP*sin(TAU*i/12)
		_star(g.lit,axis*0.73,0.049,0.15 if i%3==0 else 0.087,MOON,axis.cross(Z),axis)
	_piece(_halo,"Solar spokes",g.bake(true)[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g = Batch.new()
	_young = Node3D.new()
	_young.name = "Sapling"
	add_child(_young)
	_young.position = Vector3(-4,0.46,-2)
	g.tube(Vector3.ZERO,Vector3(0.04,1.16,0),0.095,0.021,RIDGE)
	for i in 10:
		var d := _rad(TWIST*i)
		var base := UP*(0.44+0.069*i)
		var point := base+d*0.39+UP*0.21
		g.tube(base,point,0.054,0.012,GOLD,5)
		g.lit.ell(point,Vector3(0.199,0.12,0.172),JADE.lerp(SUN,i*0.083),Vector3.ZERO,6)
		_jewel(g.lit,point+UP*0.13,0.089,MOON)
	var kit := g.bake(true)
	_piece(_young,"Growth",kit[0])
	_piece(_young,"Shoots",kit[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g = Batch.new()
	_jewel(g.lit,Vector3.ZERO,0.31,Color("67caff"))
	_ring(g.lit,Vector3.ZERO,0.237,0.028,MOON,X,(Z+UP).normalized(),24)
	_ring(g.lit,Vector3.ZERO,0.269,0.016,JADE,Z,(X+UP).normalized(),24)
	_orb = _piece(self,"Mirror",g.bake(true)[1])
	_orb.position = Vector3(4,0.79,-2)

func _relics() -> void:
	var b := Batch.new()
	for i: int in 3:
		var path := []
		var widths := []
		for j: int in 30:
			var t := j/29.0
			var d := _rad(t*TAU*1.4+TAU*i/3)
			var p := ROOT+d*(1.67-t*0.53)-SIDE*t*0.94+UP*(0.45+t*3.14)
			path.append(p)
			widths.append(0.025 if j%7!=0 else 0.041)
			if j%7==2:
				_jewel(b.lit,p+d*0.03,0.137,Color("fa5973"))
		b.lit.tube(path,widths,Color("df2f5e"),5)
	_threads = _piece(self,"Borrowed hours",b.bake(true)[1])
	_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_threads.hide()
	b = Batch.new()
	var at := Vector3(0.64,0.0,-3.12)
	b.lit.tube([at,at+UP*0.08,at+UP*0.36,at+UP*0.44],[0.254,0.218,0.136,0.167],Color("3f7175"),8)
	for y: float in [0.44,0.91]:
		b.lit.tube([at+UP*y,at+UP*(y+0.052)],[0.19,0.19],EMBER,8)
	for i in 4:
		var foot := at+_rad(i*PI*0.5)*0.143
		b.lit.tube([foot+UP*0.486,foot+UP*0.92],[0.019,0.019],SUN,4)
	b.lit.tube([at+UP*0.488,at+UP*0.689,at+UP*0.91],[0.135,0.023,0.135],Color("c1f3ea"),8)
	_glass = _piece(self,"Unborrowed hour",b.bake(true)[1])
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.hide()
	b = Batch.new()
	for i in 10:
		var fruit := UP*(0.57+i*0.069)+_rad(i*TWIST)*0.48
		b.lit.ell(fruit,Vector3(0.097,0.113,0.095),Color("ff8734"),Vector3.ZERO,6)
		_star(b.lit,fruit+FRONT*0.088+UP*0.026,0.032,0.041,SUN)
	_fruit = _piece(_young,"Prayer fruit",b.bake(true)[1])
	_fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fruit.hide()

func _ilyra() -> void:
	_guardian = Node3D.new()
	_guardian.name = "Ilyra"
	add_child(_guardian)
	_guardian.position = Vector3(0,0,-2.88)
	_guardian.rotation.y = 0.30
	var g := Geo.new()
	g.skin = Color("b9704b")
	g.hair = Color("f8f2d8")
	var silk := Color("a0ffe1")
	var green := Color("12625e")
	var gold := Color("ffca5e")
	var bark := Color("5e302c")
	var wrist := Vector3(-0.30,1.075,0.065)
	g.loft([[0.018,0.385,0.30,0,-0.04],[0.15,0.36,0.28,0,-0.04],[0.68,0.205,0.16,0,0],[0.98,0.135,0.11,0,0],[1.25,0.193,0.157,0,0.018],[1.35,0.214,0.118,0,0],[1.409,0.09,0.08,0,0]],green,12)
	g.loft([[0.05,0.389,0.307,0,-0.04],[0.088,0.382,0.302,0,-0.04]],gold,12)
	g.loft([[0.928,0.156,0.13,0,0],[0.992,0.15,0.121,0,0]],gold,10)
	g.tube([Vector3(0,1.35,0),Vector3(0,1.52,0)],[0.082,0.074],g.skin,8)
	for x: float in [-1.0,1.0]:
		g.quad(Vector3(0,0.928,0.135),Vector3(0.117*x,0.949,0.079),Vector3(0.294*x,0.14,0.152),Vector3(0,0.035,0.287),silk)
		g.tube([Vector3(0,1.12,0.179),Vector3(0.13*x,1.333,0.124),Vector3(0.228*x,1.345,0.026)],[0.018,0.031,0.013],gold,5)
		g.tube([Vector3(0.17*x,1.323,0),Vector3(0.268*x,1.21,0.018),Vector3(0.30*x,1.075,0.065)],[0.097,0.083,0.106],silk,8)
		g.ell(Vector3(0.216*x,1.328,0),Vector3(0.107,0.064,0.125),gold,Vector3(0,0,-x*0.38),6)
		g.tri(Vector3(0.235*x,1.318,0),Vector3(0.357*x,0.72,-0.145),Vector3(0.1*x,0.90,-0.1),silk)
		g.tube([Vector3(0.113*x,1.63,-0.07),Vector3(0.176*x,1.40,-0.17),Vector3(0.129*x,1.08,-0.208),Vector3(0.235*x,0.776,-0.28)],[0.076,0.094,0.074,0.001],g.hair,7)
	g.tube([Vector3(0.30,1.075,0.065),Vector3(0.226,1.06,0.18),Vector3(0.091,1.12,0.213)],[0.062,0.051,0.04],g.skin,7)
	g.ell(Vector3(0.062,1.12,0.211),Vector3(0.076,0.039,0.046),g.skin,Vector3.ZERO,6)
	g.ell(Vector3(0,1.143,0.186),Vector3(0.042,0.069,0.025),Color("38c9a1"),Vector3.ZERO,6)
	_piece(_guardian,"Mantle",g.finish())
	preload("res://pilgrimage3d/hero_face.gd").build(g,{"hood":1,"hair":0,"body":1},false)
	for x: float in [-1.0,1.0]:
		g.tube([Vector3(0.101*x,-0.036,0),Vector3(0.17*x,-0.006,-0.022),Vector3(0.255*x,0.065,-0.062)],[0.046,0.024,0.001],g.skin,5)
		g.ell(Vector3(0.163*x,-0.051,0.001),Vector3(0.012,0.032,0.013),gold,Vector3.ZERO,5)
		var fork := Vector3(0.204*x,0.175,-0.016)
		g.tube([Vector3(0,0.032,0.131),Vector3(0.113*x,0.068,0.075),fork,Vector3(0.205*x,0.277,-0.007),Vector3(0.148*x,0.355,-0.012)],[0.016,0.023,0.018,0.012,0.001],gold,6)
		g.tube([fork,Vector3(0.279*x,0.236,-0.032),Vector3(0.292*x,0.302,-0.034)],[0.015,0.011,0.001],gold,5)
		g.tube([fork,Vector3(0.146*x,0.206,-0.014),Vector3(0.132*x,0.245,0)],[0.012,0.008,0.001],gold,5)
	_jewel(g,Vector3(0,0.051,0.134),0.038,JADE)
	_ilyra_head = _piece(_guardian,"Crown",g.finish())
	_ilyra_head.position = Vector3(0,1.612,0.016)
	_ilyra_head.scale = Vector3.ONE*1.275
	var grip := Vector3(-0.182,0.155,0.145)
	g.tube([Vector3.ZERO,grip*0.76,grip],[0.066,0.05,0.042],g.skin,7)
	g.tube([grip*0.69,grip*0.82],[0.059,0.057],gold,7)
	g.ell(grip,Vector3(0.062,0.068,0.056),g.skin,Vector3.ZERO,6)
	g.tube([grip-UP*1.115,grip,grip+UP*0.424],[0.024,0.033,0.044],bark,7)
	for y: float in [-1.104,-0.09,0.09,0.411]:
		g.tube([grip+UP*y,grip+UP*(y+0.042)],[0.042,0.041],gold,7)
	for x: float in [-1.0,1.0]:
		g.tube([grip+UP*0.413,grip+Vector3(0.115*x,0.533,0),grip+Vector3(0.121*x,0.683,0),grip+Vector3(0.038*x,0.797,0)],[0.025,0.021,0.012,0.001],gold,6)
	_ilyra_arm = _piece(_guardian,"Bough",g.finish())
	_ilyra_arm.position = wrist
	var seed := Batch.new()
	_jewel(seed.lit,Vector3.ZERO,0.125,JADE)
	for i: int in 3:
		var a := i*TAU/3.0
		_jewel(seed.lit,_rad(a)*0.101+UP*(0.033*i-0.044),0.021,SUN)
	_ilyra_seed = _piece(_ilyra_arm,"FirstSeed",seed.bake(true)[1])

func _pose_ilyra(t: float) -> void:
	var rise := 0.5-0.5*cos(t*1.74)
	_guardian.scale.y = 1.0+0.006*rise
	_ilyra_head.rotation = Vector3(-0.088+0.033*sin(t*1.74),0.136*sin(t*0.74),0.019*sin(t))
	_ilyra_arm.rotation = Vector3(-0.12*rise,0,0.012-0.104*rise)
	_ilyra_seed.position = Vector3(-0.182,0.758+0.025*sin(t*2.1),0.145)
	_ilyra_seed.rotation.y = t*1.46
