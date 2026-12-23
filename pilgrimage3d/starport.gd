extends Node3D
## The star pier. One physical deck, three orbital stops. The far field rides
## the orthographic camera, while the pier and instruments stay in world space.
const State = preload("res://core/state.gd")
const Batch = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const NIGHT := Color("192536")
const BLUE := Color("315374")
const IRON := Color("638398")
const BRONZE := Color("995637")
const BRASS := Color("eab155")
const PEARL := Color("fff0c7")
const GLASS := Color("1381a4")
const ICE := Color("7affe9")
const FLAME := Color("ffbc61")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const VIOLET := Color("d5a8ff")
const AIR := [
	Color("43469c"),Color("197b91"),Color("ab4367")
]
const GIANTS := [
	Color("428dcc"),Color("ce7c40"),Color("35ba9d")
]
const MOONS := [
	Color("d4c3ba"),Color("9decdd"),Color("edd290")
]
const BEACONS := [
	Color("64f6ff"),Color("ff985b"),Color("bb89ff")
]
const NEBULA := """
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float clock=0.0;
uniform vec3 gas : source_color;
uniform vec2 stellar;
uniform vec2 lens;
uniform vec3 globe : source_color;
uniform vec2 lunette;
uniform sampler2D sky_noise : filter_linear_mipmap, repeat_enable;
varying vec2 sky;
void vertex(){sky=VERTEX.xy;}
float h(vec2 k) {
	vec3 a=fract(vec3(k.xyx)*vec3(0.1031,0.1030,0.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
void fragment(){
	vec2 uv=sky*vec2(0.46,0.86)+vec2(0.32,0.45);
	vec3 n=texture(sky_noise,uv).rgb;
	float y=sky.y-sky.x*0.34-0.13+0.15*(n.r-0.5);
	float cloud=1.0-smoothstep(0.0,0.52,abs(y));
	vec3 tone=vec3(0.012,0.027,0.078)+gas*(0.06+0.23*n.r);
	tone+=cloud*mix(gas,vec3(0.13,0.54,0.72),n.g)*(n.r*0.62+n.b*0.42);
	tone+=vec3(0.44,0.22,0.39)*exp(-abs(y+0.18)*15.0)*smoothstep(0.27,0.72,n.g);
	tone*=0.35+0.65*smoothstep(0.08,0.7,n.r+n.b*0.45);
	for (int i=0;i<2;i++) {
		vec2 grid=sky*(i==0?36.0:75.0);
		vec2 cell=floor(grid);
		float rnd=h(cell);
		vec2 d=fract(grid)-vec2(0.14+0.72*rnd,0.14+0.72*h(cell.yx+74.2));
		float intensity=step(i==0?0.795:0.805,rnd)*(0.79+0.21*sin(91.0*rnd+clock*1.6));
		float pin=1.0-smoothstep(0.008,0.068,length(d));
		tone+=mix(vec3(0.5,0.85,1.),vec3(1.,0.8,0.52),n.b)*intensity*pin;
		if(i==0 && rnd>0.955){
			float spike=exp(-min(abs(d.x),abs(d.y))*72.0-length(d)*9.0);
			tone+=vec3(0.5,0.94,1.0)*spike;
		}
	}
	vec2 sun=sky-stellar;
	float r=length(sun);
	float aureole=0.46*exp(-r*7.0)+exp(-r*25.0)+0.34*exp(-abs(r-0.051)*170.);
	aureole+=0.46*exp(-abs(sun.y)*160.0-abs(sun.x)*8.0);
	tone+=vec3(1.0,0.56,0.22)*aureole;
	tone+=globe*0.52*exp(-abs(length(sky-lens)-0.167)*38.0);
	tone+=vec3(0.13,0.17,0.22)*exp(-abs(length(sky-lunette)-0.053)*88.0);
	ALBEDO=tone;
}
"""
const WEATHER := """
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D sky_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 hue : source_color;
uniform int body=0;
uniform float clock;
uniform vec3 light_dir;
void fragment(){
	vec3 n=normalize(NORMAL);
	vec2 point=vec2(atan(n.z,n.x)/6.283185+clock*0.003,asin(clamp(dot(n,vec3(-0.22,0.975,0.0)),-1.0,1.0))/3.14159);
	vec3 texture_a=texture(sky_noise,point).rgb;
	vec3 texture_b=texture(sky_noise,point*vec2(2.,4.)+vec2(0.0,texture_a.g*0.08)).rgb;
	float terminator=dot(n,light_dir);
	float edge=pow(1.0-clamp(n.z,0.0,1.0),3.);
	if(body==0){
		float j=point.y+texture_a.r*0.022+texture_b.r*0.009;
		float current=0.5+0.5*sin(j*88.+1.9*sin(j*41.));
		float band=smoothstep(0.6,0.96,current);
		vec3 upper=hue*(0.46+texture_b.g*0.48+0.28*sin(j*23.));
		vec3 coat=mix(upper,vec3(0.89,0.8,0.7),0.12+band*0.41+texture_a.b*0.3);
		coat+=vec3(0.21,0.13,0.065)*smoothstep(0.51,0.73,texture_a.r+0.17*texture_b.r);
		float shade=smoothstep(-0.27,0.7,terminator);
		ALBEDO=coat*(0.16+shade*0.95)+vec3(0.02,0.035,0.09)+hue*edge*(0.28+shade*1.1);
	} else if(body==1) {
		float sea=smoothstep(0.47,0.56,texture_a.r+0.1*texture_b.g);
		vec2 c=fract(point*11.0+texture_a.b*0.07)-0.5;
		float rim=1.0-smoothstep(0.01,0.096,abs(length(c)-0.157));
		vec3 dust=hue*(0.49+0.24*sea+0.28*texture_b.b+0.19*rim*sea);
		ALBEDO=dust*(0.17+smoothstep(-0.13,0.24,terminator))+edge*vec3(0.14,0.19,0.21);
	} else {
		ALBEDO=mix(vec3(1.,0.61,0.2),vec3(1.0,0.985,0.84),0.42+texture_b.b*0.51+n.z*0.27);
	}
}
"""
static var _sky_tex: ImageTexture
static var _firmament: Shader
static var _weather: Shader
var _orbit := Node3D.new()
var _sky := ShaderMaterial.new()
var _bodies: Array[MeshInstance3D] = []
var _paints: Array[ShaderMaterial] = []
var _bands := Node3D.new()
var _visitor := Node3D.new()
var _lens := Node3D.new()
var _axis := Node3D.new()
var _dish := Node3D.new()
var _beacon := OmniLight3D.new()
var _dusk := OmniLight3D.new()
var _panels: Array[Node3D] = []
var _stop := -1
var _built := false
var _sky_width := -1.0

func _init() -> void:
	name = "AstralPier"

func _ready() -> void:
	_construct()

func _construct() -> void:
	if _built: return
	_built = true
	var deck := Batch.new()
	_floor(deck)
	_instruments()
	_lander()
	deck.commit(self)
	_orbit.name = "Constellation"
	add_child(_orbit)
	_heavens()
	_ship()
	_tern.name="Tern"
	_tern.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orbit.add_child(_tern)
	for lamp: OmniLight3D in [_beacon,_dusk]:
		lamp.shadow_enabled = false
		lamp.omni_range = 5.5
		add_child(lamp)
	_beacon.position = Vector3(-3.35,1.96,-1.65)
	_dusk.position = Vector3(3.26,2.8,-1.84)
	_dusk.light_color = Color("ffbd6e")
	_dusk.light_energy = 1.28

# All astronomy textures derive from a small, seeded, mirrored tile. No picture
# of a sky or a planet is projected onto the player or the architecture.
static func _noise() -> ImageTexture:
	if _sky_tex: return _sky_tex
	var cloud := FastNoiseLite.new()
	cloud.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cloud.fractal_octaves = 5
	const SIDE := 160
	var pixels := PackedByteArray()
	pixels.resize(SIDE*SIDE*3)
	for i: int in 3:
		cloud.seed = 7801+977*i
		cloud.frequency = [0.0592,0.1104,0.2544][i]
		var tile := cloud.get_seamless_image(SIDE,SIDE,false,false,0.25)
		tile.convert(Image.FORMAT_L8)
		var bytes := tile.get_data()
		for ix: int in bytes.size():
			pixels[ix*3+i] = bytes[ix]
	var image := Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RGB8,pixels)
	image.generate_mipmaps()
	_sky_tex = ImageTexture.create_from_image(image)
	return _sky_tex

func _heavens() -> void:
	if _firmament==null:
		_firmament = Shader.new()
		_firmament.code = NEBULA
		_weather = Shader.new()
		_weather.code = WEATHER
	var clouds := _noise()
	_sky.shader = _firmament
	_sky.set_shader_parameter("sky_noise",clouds)
	var background := MeshInstance3D.new()
	background.name = "MilkyWay"
	background.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := QuadMesh.new()
	plane.size = Vector2(6.0,1.9)
	background.mesh = plane
	background.material_override = _sky
	background.position.z = -0.65
	_orbit.add_child(background)
	for i: int in 3:
		var globe := MeshInstance3D.new()
		globe.name = ["RingedWorld","Satellite","Daystar"][i]
		var shape := SphereMesh.new()
		shape.radial_segments = 48 if i==0 else 28
		shape.rings = 26 if i==0 else 16
		shape.radius = [0.167,0.053,0.042][i]
		shape.height = shape.radius*2.0
		var mat := ShaderMaterial.new()
		mat.shader = _weather
		mat.set_shader_parameter("sky_noise",clouds)
		mat.set_shader_parameter("body",i)
		globe.mesh = shape
		globe.material_override = mat
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbit.add_child(globe)
		_bodies.append(globe)
		_paints.append(mat)
	_bands.name = "IceRings"
	_orbit.add_child(_bands)
	var rings := Batch.new()
	for ribbon: Array in [[0.21,0.222,"84644b"],[0.226,0.234,"bd8b70"],[0.235,0.269,"c49b65"],[0.270,0.28,"fce1ab"],[0.282,0.288,"724f58"],[0.295,0.298,"ffd896"],[0.307,0.309,"c8b9bd"]]:
		for j: int in 80:
			var a := Vector3(cos(TAU*j/80),0,sin(TAU*j/80))
			var b := Vector3(cos(TAU*(j+1)/80),0,sin(TAU*(j+1)/80))
			var tint := Color(ribbon[2]).darkened(smoothstep(-0.18,0.47,a.x)*0.39+0.04*sin(j*13.0))
			rings.lit.quad(a*ribbon[0],b*ribbon[0],b*ribbon[1],a*ribbon[1],tint)
	rings.commit(_bands)

func _ship() -> void:
	_visitor.name = "Wayfarer"
	_orbit.add_child(_visitor)
	var skiff := Batch.new()
	skiff.pot(Vector3.ZERO,Vector3(0.78,0.17,0.29),BRONZE)
	skiff.lit.ell(Vector3(.15,.09,0),Vector3(.42,.15,.18),ICE)
	for side: float in [-1.0,1.0]:
		for rank: int in 3:
			var root := Vector3(.55-rank*.29,.04,0)
			var tip := Vector3(-.39-rank*.28,.11-rank*.04,side*(.92-rank*.16))
			var heel := Vector3(-.42-rank*.18,-.02,side*.2)
			skiff.lit.tri(root,tip,heel,Color("c598df").darkened(0.18*rank))
			skiff.lit.tube([root,tip],[.05,.016],PEARL)
		skiff.lit.tube([Vector3(-.45,0,.24*side),Vector3(-1.36,0,.24*side),Vector3(-2.64,.15,.25*side)],[.055,.028,.001],ICE)
	skiff.commit(_visitor)
	for child: MeshInstance3D in _visitor.get_children():
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _floor(b: Batch) -> void:
	b.box(Vector3(0,-.46,0),Vector3(13.04,.82,9.04),NIGHT)
	for x: int in range(-6,7):
		for z: int in range(-4,5):
			var seam := Vector3(x,0,z)
			var ink := Color("354765").lerp(Color("51778a"),0.25+0.23*cos(x*15.0+z*7.0))
			if absi(x)==6 or absi(z)==4: ink = BLUE
			if x==0: ink = Color("5c556a")
			b.box(seam-Y*.025,Vector3(.985,.05,.985),ink)
			if (x+z)%2==0:
				var u := seam+Vector3(.38,.009,.38)
				b.panel(u.x,u.z,.065,.065,u.y,BRASS)
	for side: float in [-1.0,1.0]:
		for lateral: bool in [true,false]:
			var outward := (X if lateral else Z)*side
			var along := Z if lateral else X
			var span := (4 if lateral else 6)
			var pos := outward*(6.46 if lateral else 4.46)
			for height: float in [-.67,-.19,0.04]:
				b.beam(pos+Y*height-along*(span+.5),pos+Y*height+along*(span+.5),.06,BRASS if height>=-.2 else BRONZE)
			for k: int in range(-span,span+1):
				if k==0 and side>0 and not lateral: continue
				var start := pos+along*k
				b.box(start-Y*.35,Vector3(.14,.95,.14),IRON)
				b.box(start+Y*.1,Vector3(.20,.08,.20),BRASS)
				if k%2==0:
					b.glow(start+Y*.172,Vector3(.12,.085,.12),ICE)
					if side < 0:
						b.beam(start,start+Y*.53,.038,BRASS)
						b.lit.ell(start+Y*.535,Vector3(.053,.09,.053),FLAME,Vector3.ZERO,6)
					var shoe := start-outward*.23
					b.beam(shoe-Y*.82,start+outward*.14-Y*.32,.075,BRONZE)
				elif side < 0:
					b.beam(start-along+Y*.37,start+along+Y*.37,.019,IRON)
			for k: int in range(-span,span):
				var edge := pos+along*k-Y*.29
				b.lit.tube([edge+along*.12,edge+along*.88],[.021,.021],ICE,4)
			# Three suspended light wells under each near face of the pier.
			if side>0:
				for port: int in [-1,0,1]:
					var p: Vector3 = pos+along*port*(span-1.2)-outward*.29
					b.tube(p-Y*1.27,p-Y*.76,.32,.57,BLUE,10)
					b.tube(p-Y*1.32,p-Y*1.23,.36,.36,BRASS,10)
					b.lit.tube([p-Y*1.38,p-Y*1.30],[.25,.32],ICE,10)
					for flank: int in [-1,1]:
						b.beam(p-Y*1.11+outward*.21,p-Y*.37+outward*.37+along*.73*flank,.064,BRONZE)
	# This inset brass rose echoes the Mark hanging over Haven.
	b.tube(Vector3.ZERO,Y*.013,2.08,2.06,NIGHT,64)
	for r: float in [.48,.62,1.19,1.74,1.83,2.11]:
		b.ring(Y*.023,r,.045 if r>2 else .018,BRASS if r!=1.19 else IRON)
	for i: int in 64:
		var d := X.rotated(Y,TAU*i/64.0)
		var off := Y.cross(d)
		var offset := Y*.029
		var tail := offset+d*1.89
		if i%4==0:
			b.lit.tube([tail,tail+d*.12],[.025,.025],FLAME,5)
		else:
			b.beam(tail,tail+d*.07,.013,BRASS)
		if i%8!=0: continue
		var tip := offset+d*(1.56 if i%16==0 else 1.06)
		var root := offset+d*.21
		var shoulder := offset+d*.58
		b.tri(root,tip,shoulder+off*.16,BRONZE)
		b.tri(root,shoulder-off*.16,tip,BRASS)
	for side: float in [-1,1]:
		b.lit.tri(Y*.05+Z*.36,Y*.05-Z*.36,X*.18*side+Y*.05,ICE if side>0 else GLASS)
		b.beam(Vector3(.49*side,.017,2.04),Vector3(.49*side,.017,4.38),.023,BRASS)
		for k in 2:
			b.lit.tube([Vector3(.29*side,.048,3.78+.28*k),Vector3(0,.048,3.98+.28*k)],[.038,.038],FLAME,6)
	for p: Vector3 in [Vector3(-4,0,-2),Vector3(0,0,-3),Vector3(4,0,-2)]:
		var radial := p.normalized()
		for sign_x: float in [-1,1]:
			var skew := Y.cross(radial)*.093*sign_x
			b.beam(radial*2.09+skew+Y*.013,p-radial*.6+skew+Y*.013,.018,BRONZE)
		for j in 6:
			var socket := radial.lerp(p,float(j+1)/7.0)
			if socket.length()>2.19 and socket.length()<p.length()-.78:
				b.glow(socket+Y*.017,Vector3(.066,.021,.066),FLAME)
		b.tube(p,p+Y*.06,.76,.7,BRONZE,24)
		b.tube(p+Y*.05,p+Y*.107,.7,.68,NIGHT,24)
		b.ring(p+Y*.111,.66,.035,BRASS)
		for i in 12:
			var v := X.rotated(Y,TAU*i/12.0)
			b.glow(p+Y*.112+v*.56,Vector3(.055,.015,.055),ICE)

func _instrument(label: String, anchor: Vector3) -> Node3D:
	var station := Node3D.new()
	station.name = label
	station.position = anchor
	add_child(station)
	_panels.append(station)
	return station

func _instruments() -> void:
	var station := _instrument("Refractor",Vector3(0,0,-3))
	var b := Batch.new()
	for i: int in 3:
		var leg := X.rotated(Y,TAU*i/3.0)
		var heel := leg*.55+Y*.12
		b.tube(heel,Y*1.17,.075,.12,BRONZE)
		b.tube(heel,heel+Y*.16,.11,.083,BRASS)
		b.beam(leg*.375+Y*.445,Y*.46,.045,IRON)
	b.tube(Y*.97,Y*1.14,.27,.24,BRASS,14)
	b.tube(Y*1.14,Y*1.24,.24,.28,NIGHT,14)
	b.commit(station)
	_axis.name = "TrackingFork"
	station.add_child(_axis)
	_axis.position.y = 1.17
	for side: float in [-1,1]:
		var joint := Vector3(.36*side,.40,0)
		b.tube(Vector3(.16*side,0,0),joint,.094,.072,BRASS,8)
		b.tube(X*.16*side+Y*.4,joint+X*.105*side,.12,.16,BRONZE,12)
		b.tube(joint+X*.102*side,joint+X*.141*side,.13,.12,BRASS,12)
	b.commit(_axis)
	_axis.add_child(_lens)
	_lens.name = "Glass"
	_lens.position.y = .40
	b.tube(-Z*1.32,Z*.43,.29,.175,BLUE,22)
	b.tube(Z*.43,Z*.64,.14,.11,BRASS,16)
	b.tube(Z*.62,Z*.81,.088,.09,NIGHT)
	for p: Vector2 in [Vector2(-1.38,.34),Vector2(-1.18,.317),Vector2(-.62,.27),Vector2(-.12,.25),Vector2(.31,.215),Vector2(.43,.194),Vector2(.77,.115)]:
		b.tube(Z*p.x,Z*(p.x+.068),p.y,p.y,BRASS,18)
	b.tube(-Z*1.41,-Z*1.38,.294,.315,NIGHT,20)
	b.lit.ell(-Z*1.42,Vector3(.251,.251,.032),GLASS)
	b.lit.ell(-Z*1.445+Y*.07,Vector3(.125,.05,.016),ICE)
	for i in 6:
		var strip := Vector3(cos(TAU*i/6.0),sin(TAU*i/6.0),0)
		b.beam(-Z*1.12+strip*.278,Z*.31+strip*.184,.013,BRASS)
	b.tube(Y*.24+Z*.27,Y*.35+Z*.27,.045,.05,BRASS)
	b.tube(Y*.35+Z*.37,Y*.35-Z*.19,.061,.092,IRON)
	b.tube(Y*.35-Z*.13,Y*.35-Z*.22,.105,.105,BRASS)
	b.commit(_lens)

	var beacon := _instrument("SignalArray",Vector3(-4,0,-2))
	b.tube(Y*.12,Y*.28,.46,.32,IRON,12)
	b.tube(Y*.28,Y*.67,.29,.18,BLUE,12)
	b.tube(Y*.61,Y*.67,.23,.25,BRASS,12)
	b.lit.tube([Y*.66,Y*1.43],[.04,.013],ICE)
	b.lit.ell(Y*1.4,Vector3(.15,.18,.15),PEARL,Vector3.ZERO,8)
	b.commit(beacon)
	_dish.name = "Gyroscope"
	beacon.add_child(_dish)
	_dish.position.y = 1.4
	for i in 3:
		var radius := .48+i*.105
		var basis := Basis.from_euler(Vector3(.8+.17*i,TAU*i/3,0))
		var last := basis.x*radius
		for k in range(1,41):
			var radial := (basis.x*cos(TAU*k/40)+basis.z*sin(TAU*k/40))*radius
			b.tube(last,radial,.019,.019,BRASS if i!=1 else IRON,5)
			if k%10==0:
				b.lit.ell(radial,Vector3.ONE*.053,ICE if i<2 else FLAME,Vector3.ZERO,6)
			last = radial
	b.commit(_dish)

func _lander() -> void:
	var craft := _instrument("Lander",Vector3(4,0,-2))
	var b := Batch.new()
	b.timber.loft([[.33,.22,.22,0,0],[.55,.5,.55,0,0],[1.1,.45,.48,0,0],[1.43,.32,.34,0,0],[1.78,.08,.15,0,-.04]],PEARL,14)
	b.tube(Y*.26,Y*.43,.33,.26,NIGHT,14)
	b.tube(Y*.41,Y*.5,.39,.42,BRASS,14)
	b.pot(Y*1.19+Z*.29,Vector3(.39,.41,.24),BLUE)
	b.pot(Y*1.21+Z*.336,Vector3(.35,.34,.217),GLASS)
	b.lit.ell(Y*1.35+Z*.508,Vector3(.13,.03,.014),ICE)
	b.beam(Vector3(0,1.49,.47),Vector3(0,.91,.508),.024,BRASS)
	b.tube(Vector3(0,1.38,-.25),Vector3(0,2.02,-.42),.097,.024,BRASS)
	b.lit.ell(Vector3(0,2.03,-.42),Vector3.ONE*.062,FLAME)
	for side: float in [-1,1]:
		var outrigger := Vector3(.64*side,.38,-.11)
		b.tube(outrigger-Y*.22,outrigger+Y*.57,.166,.122,BRONZE)
		b.tube(outrigger+Y*.56,outrigger+Y*.78,.14,.026,BRASS)
		b.lit.tube([outrigger-Y*.18,outrigger-Y*.13],[.183,.183],ICE)
		var spar := Vector3(side*1.0,.59,-.47)
		b.tri(Vector3(0,.79,.41),spar,Vector3(0,.75,-.53),BLUE)
		b.beam(Vector3(0,.79,.41),spar,.047,BRASS)
		b.tri(Vector3(side*.34,.64,-.29),spar,Vector3(side*.73,1.35,-.57),Color("9b3438"))
		b.beam(Vector3(side*.73,1.35,-.57),spar,.024,BRASS)
		for side_z: float in [-1,1]:
			var toe := Vector3(.45*side,.14,.43*side_z)
			b.beam(toe,Vector3(.25*side,.7,.24*side_z),.044,IRON)
			b.box(toe,Vector3(.18,.06,.16),NIGHT)
	b.commit(craft)

func sync(s: State,reduced: bool) -> void:
	_construct()
	var chosen: Variant = s.flags.get("sky_destination",0)
	var stop := clampi(chosen,0,2) if chosen is int else 0
	var t := 0.0 if reduced else s.elapsed
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null as Camera3D
	var aspect := 16.0/9.0
	if is_instance_valid(cam):
		var screen := cam.get_viewport().get_visible_rect().size
		aspect = clampf(screen.x/maxf(1,screen.y),.94,3.0)
		# The backdrop and objects sit behind the complete playfield even
		# when the camera follows a pilgrim to the far end of the pier.
		_orbit.global_transform = Transform3D(cam.global_basis.scaled(Vector3.ONE*cam.size),cam.global_position-cam.global_basis.z*56.0)
	var width := clampf(aspect/1.78,.55,1.36)
	var side := -1.0 if stop==1 else 1.0
	# Lys looks back towards the homeland. Orison has a low amber sun.
	var sun := Vector2(-.414*width*side,.312 if stop!=2 else .245)
	var giant := Vector2(.414*width*side,.307+(0.036 if stop==1 else 0.0))
	var moon := Vector2(.059*side,.374)
	if _stop!=stop or _sky_width!=width:
		_sky_width = width
		_stop = stop
		_sky.set_shader_parameter("gas",AIR[stop])
		_sky.set_shader_parameter("globe",GIANTS[stop])
		_paints[0].set_shader_parameter("hue",GIANTS[stop])
		_paints[1].set_shader_parameter("hue",MOONS[stop])
		_beacon.light_color = BEACONS[stop]
		_dusk.light_color = [Color("ffbd6e"),Color("ffe4b8"),Color("ff779a")][stop]
		_sky.set_shader_parameter("stellar",sun)
		_sky.set_shader_parameter("lens",giant)
		_sky.set_shader_parameter("lunette",moon)
		_bodies[0].position = Vector3(giant.x,giant.y,0)
		_bodies[1].position = Vector3(moon.x,moon.y,.1)
		_bodies[2].position = Vector3(sun.x,sun.y,-.32)
		_bands.position = _bodies[0].position
		_bands.basis = Basis(Vector3.BACK,.235*side)*Basis(X,.265)
		_paints[0].set_shader_parameter("light_dir",Vector3(-.9*side,.25,.18).normalized())
		_paints[1].set_shader_parameter("light_dir",Vector3(-.9*side,-.12,.13).normalized())
	_sky.set_shader_parameter("clock",t)
	for mat in _paints:
		mat.set_shader_parameter("clock",t)
	_axis.rotation.y = 0.32+0.69*sin(t*.49)
	_lens.rotation.x = .42+.182*cos(t*.66)
	_dish.rotation = Vector3(.27*sin(t*.55),t*.77,t*.29)
	_beacon.light_energy = 2.8+.19*cos(t*2.65)
	# Swept wings skim the night side of the orbits every ten seconds.
	var pass_time := 0.36 if reduced else fposmod(t*0.093+.19,1.0)
	var direction := -1.0 if stop==2 else 1.0
	var edge := aspect*.5+.22
	_visitor.position = Vector3((pass_time*2.0-1.0)*edge*direction,.297+.072*sin(1.75*PI*pass_time+1.0),.4)
	_visitor.basis = (Basis(Vector3.BACK,cos(pass_time*TAU)*.29)*Basis(X,.54+.18*cos(pass_time*TAU))*Basis(Y,PI if direction<0 else 0.0)).scaled(Vector3.ONE*.041)
	_rescue(s,t,reduced,width)
	# A low plinth remains visible where a tall instrument would mask the hero.
	for station in _panels:
		var offset := Vector2(station.position.x,station.position.z)-s.pos
		var front := (offset.x+offset.y)*.7071
		var crossing := absf(offset.x-offset.y)*.7071
		station.visible = not (front>0.16 and front<2.67 and crossing<.66)

# A winged postal cutter, one batch per view. The stern lights and the
# receiver agree even when movement is disabled. No timer gates the puzzle.
static var _cutters: Dictionary={}
var _tern:=MeshInstance3D.new()
var _tern_mark:=-1

static func _hull(mark:int)->ArrayMesh:
	if _cutters.has(mark):return _cutters[mark]
	var c:=Batch.new()
	var running_light:=FLAME if mark==7 else ICE if mark==1 else VIOLET if mark==2 else Color("e36262")
	c.lit.ell(Vector3.ZERO,Vector3(.65,.261,.188),NIGHT,Vector3.ZERO,8)
	c.lit.ell(Vector3(.15,.149,.04),Vector3(.35,.164,.176),IRON,Vector3.ZERO,7)
	c.lit.ell(Vector3(.24,.174,.119),Vector3(.21,.091,.134),PEARL,Vector3.ZERO,6)
	c.lit.tube([Vector3(-.49,0,.14),Vector3(.4,0,.14),Vector3(.659,.03,0)],[.059,.055,.009],BRASS,6)
	for sign_y:float in [-1,1]:
		var joint:=Vector3(-.15,.159*sign_y,0)
		var tip:=Vector3(-.85,.721*sign_y,.063)
		var edge:=Vector3(-.64,.302*sign_y,.107)
		c.lit.tri(joint,tip,edge,running_light.darkened(.28))
		c.lit.tri(joint,tip,Vector3(.21,.207*sign_y,0),BRONZE)
		c.lit.tube([tip,joint],[.013,.038],BRASS,5)
		c.lit.tube([tip,edge],[.014,.021],PEARL,5)
	var lamps:=2 if mark==1 else 3 if mark==2 else 5 if mark==7 else 1
	for i in lamps:
		var center:=Vector3(-.8-.276*i,0,.103)
		c.lit.ell(center,Vector3(.099,.083,.071),running_light,Vector3.ZERO,5)
	if mark==7:
		c.lit.tube([Vector3(-.45,-.08,0),Vector3(-1.55,-.13,0),Vector3(-2.08,-.073,0)],[.05,.026,.005],FLAME,5)
	var model:=c.bake(true)[1]
	_cutters[mark]=model
	return model

func _rescue(s:State,t:float,reduced:bool,width:float) -> void:
	var mission:Variant=s.flags.get("post_tern",0)
	var saved:bool=mission is int and mission==7
	var mark:=7 if saved else _stop
	if _tern_mark!=mark:
		_tern_mark=mark
		_tern.mesh=_hull(mark)
	_tern.visible=_stop>0 or saved or (mission is int and mission==3)
	if not _tern.visible:return
	var side:float=-1.0 if _stop==1 else 1.0
	var path:=t*.64
	var drift:=sin(path)*.072 if not saved else sin(path*.56)*.188
	var rate:=2.0 if mark==1 else 3.0 if mark==2 else 6.0
	var beat:=fposmod(t,rate)
	var pulse:=0.0 if reduced or saved else 1.0-smoothstep(0.0,.46,beat)
	_tern.position=Vector3((side*.231+drift)*width,.348+.036*cos(path),.317)
	_tern.rotation=Vector3(.41*sin(path),PI if side<0 else 0.0,.22*cos(path))
	_tern.scale=Vector3.ONE*(.046+.010*pulse)
	if not saved:_beacon.light_energy+=pulse*1.14
