extends Node3D
## The Palace of Borrowed Hours. All dimensions are in world tiles.
## One drawn surface per rigid part. Every clock reads the same borrowed
## time so its hands agree across frame rates and a return to the palace.
const State = preload("res://core/state.gd")
const Cast = preload("res://pilgrimage3d/dungeon_fittings.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRONZE := Color("ad603b")
const GOLD := Color("edb558")
const GILT := Color("ffdf8f")
const BLOOD := Color("7b1432")
const SILK := Color("c22e45")
const ASH := Color("454059")
const BASALT := Color("292638")
const EBONY := Color("191527")
const INK := Color("0c101c")
const IVORY := Color("efe4b9")
const SAND := Color("ffb445")
const SPIRIT := Color("66f0df")
const HELL := Color("ff4628")
const DIADEM := Color("b672e3")
const KING := Vector3(0,0,-3)
const DIAL := Vector3(-4,0,-2)
const BOOK := Vector3(4,0,-2)
const TILT := 0.785398
const SKY := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
varying vec2 p;
void vertex() {p = VERTEX.xz;}
float grain(vec2 uv) {
	vec3 q = fract(uv.xyx * vec3(.1031,.1029,.1082));
	q += dot(q,q.yzx + 31.32);
	return fract((q.x+q.y)*q.z);
}
float haze(vec2 uv) {
	vec2 u = floor(uv);
	vec2 a = smoothstep(vec2(0.),vec2(1.),fract(uv));
	return mix(mix(grain(u),grain(u+vec2(1,0)),a.x),mix(grain(u+vec2(0,1)),grain(u+vec2(1,1)),a.x),a.y);
}
void fragment() {
	float veil = haze(p*.34)*.56+haze(p*.65)*.32+haze(p*1.76)*.12;
	float depth = smoothstep(-22.,6.,p.x+p.y);
	vec3 hue = mix(vec3(.44,.19,.39),vec3(.11,.16,.28),depth);
	vec3 paint = mix(vec3(.026,.02,.073),hue,veil*veil*1.63);
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
"""
const MARBLE := """
shader_type spatial;
render_mode cull_disabled;
varying vec2 p;
void vertex() {p = VERTEX.xz;}
void fragment() {
	vec2 q = p+floor(p+.5)*.177;
	float wave = sin(q.x*4.+q.y*1.4)+sin(q.x*12.-q.y*7.)*.29+sin(q.y*36.)*.07;
	float vein = 1.-smoothstep(0.,.125,abs(sin(q.x*1.7+q.y*.9+wave)));
	ALBEDO = COLOR.rgb*(.99+.067*wave+vein*.18);
	ROUGHNESS = .58-vein*.24;
	METALLIC = .1;
}
"""
var _m := Cast.new()
var _lit := Cast.new()
var _king: Node3D
var _face: Node3D
var _open: Node3D
var _cup: MeshInstance3D
var _chain: MeshInstance3D
var _dial: Node3D
var _branch := ""
var _hour: MeshInstance3D
var _minute: MeshInstance3D
var _pendulum: MeshInstance3D
var _orbit: Node3D
var _shades: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _sand: MeshInstance3D
var _flip: MeshInstance3D
var _last := -INF
var _still := false

func _ready() -> void:
	_ground()
	_vault()
	_lit.put(self,"Candlelight",Vector3.ZERO,true)
	_throne()
	_clock()
	_book()
	_light = _lamp(KING+Vector3(1.1,3.5,1.9),Color("ffc072"),2.5,5.65)
	_lamp(BOOK+Vector3(.24,1.92,.3),SPIRIT,1.97,3.86)
	_lamp(DIAL+Vector3(.46,1.58,.52),Color("ffa654"),1.84,3.98)
	_m = null
	_lit = null

func _lamp(at: Vector3, tone: Color, energy: float, span: float) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.position = at
	glow.light_color = tone
	glow.light_energy = energy
	glow.omni_range = span
	glow.shadow_enabled = false
	add_child(glow)
	return glow

func _pivot(parent: Node3D, id: String, at: Vector3, yaw := 0.0) -> Node3D:
	var body := Node3D.new()
	body.name = id
	body.position = at
	body.rotation.y = yaw
	parent.add_child(body)
	return body

func _finish(model: MeshInstance3D, source: String) -> void:
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = source
	mat.shader = shader
	model.material_override = mat
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _band(m: Cast, center: Vector3, radius: float, width: float, color: Color, count: int, upright := false) -> void:
	var axis := Y if upright else -Z
	for i in count:
		var a := i*TAU/count
		var b := (i+1)*TAU/count
		var u := X*cos(a)+axis*sin(a)
		var v := X*cos(b)+axis*sin(b)
		m.quad(center+u*radius,center+u*(radius+width),center+v*(radius+width),center+v*radius,color)

func _ground() -> void:
	_m.beam(-Y*.41,Vector3(13,.76,9),INK)
	for z: int in range(-4,5):
		for x: int in range(-6,7):
			var color := Color("433c50") if (x+z)%2==0 else Color("363344")
			_m.beam(Vector3(x,-.046,z),Vector3(.986,.092,.986),color)
	_finish(_m.put(self,"Floor"),MARBLE)
	# A broken hourglass in the floor connects three places of judgment.
	for side: int in [-1,1]:
		_m.beam(Vector3(6.452*side,-.075,0),Vector3(.11,.18,9),BRONZE)
		_m.beam(Vector3(0,-.075,4.46*side),Vector3(13,.18,.11),BRONZE)
		_m.beam(Vector3(6.25*side,.008,0),Vector3(.037,.016,8.64),GOLD)
		_m.beam(Vector3(0,.008,4.26*side),Vector3(12.54,.016,.037),GOLD)
		for j in range(-5,6):
			var p := Vector3(j,.022,side*4.28)
			_m.beam(p,Vector3(.14,.014,.14),GOLD,Vector3(0,TILT,0))
		for end: int in [-1,1]:
			_m.beam(Vector3(side*6.04,.018,end*4.01),Vector3(.52,.02,.52),GOLD,Vector3(0,TILT,0))
			_m.beam(Vector3(side*6.04,.029,end*4.01),Vector3(.375,.012,.375),BLOOD,Vector3(0,TILT,0))
	# The runner ends beneath the raised exit glyph.
	_m.beam(Vector3(0,.008,.77),Vector3(1.87,.015,7.23),BLOOD)
	for side: int in [-1,1]:
		_m.beam(Vector3(side*.825,.021,.77),Vector3(.065,.012,7.2),GOLD)
		_m.beam(Vector3(side*.746,.021,.77),Vector3(.017,.012,7.2),SAND)
		for j in range(17):
			_m.beam(Vector3(side*.811,.032,-2.66+j*.416),Vector3(.12,.011,.12),GILT,Vector3(0,TILT,0))
	var c := Vector3(0,.032,.33)
	_m.disc(0,.018,c.z,2.32,.019,EBONY,60)
	_m.disc(0,.036,c.z,1.84,.005,Color("35223d"),60)
	for r: float in [1.0,1.71,1.78,2.20,2.275]:
		_band(_m,c+Y*.012,r,.027,GOLD,60)
	for i in 60:
		var d := X.rotated(Y,TAU*i/60)
		var mark := i%5==0
		_m.beam(c+d*(2.015 if mark else 2.088)+Y*.017,Vector3(.294 if mark else .098,.013,.053 if mark else .022),GILT if mark else BRONZE,Vector3(0,TAU*i/60,0))
		if mark:
			var mid := c+Y*.021+d*1.385
			var edge := d.cross(Y)*.098
			_m.quad(mid+d*.28,mid-edge,mid-d*.31,mid+edge,GOLD)
			_m.tri(mid+Y*.002+d*.255,mid+Y*.002-edge,mid+Y*.002-d*.29,BRONZE)
	for side: int in [-1,1]:
		var p := c+Y*.024
		_m.tri(p,p+Vector3(-.525,0,.67*side),p+Vector3(.525,0,.67*side),BLOOD.lightened(.071))
		_m.beam(p+Z*.707*side,Vector3(1.19,.02,.058),SAND)
		for d: int in [-1,1]:
			_m.tube([p,p+Vector3(.532*d,0,.685*side)],[.028],GOLD,5)
		_m.jewel(p+Z*.463*side,.129,.017,GILT)
	_m.put(self,"Meridian")
	_band(_lit,Y*.061,.47,.045,SPIRIT,24)
	for offset: float in [-.07,.11]:
		_lit.tube([Vector3(-.257,0,offset-.119),Vector3(0,0,offset+.044),Vector3(.257,0,offset-.119)],[.041],IVORY,5)
	_lit.put(self,"Gate",Vector3(0,.053,4),true)

func _vault() -> void:
	# The hall is a bridge across a chasm, with an abandoned watch city
	# below. The far side rises into arcades while the near side stays low.
	_m.beam(Vector3(0,-9,0),Vector3(75,.06,75),INK)
	_finish(_m.put(self,"Twilight"),SKY)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301
	for n in 49:
		var a := TAU*n/49
		var reach := rng.randf_range(8.9,16.45)
		var p := Vector3(cos(a),0,sin(a))*reach
		var height := rng.randf_range(-5.13,-2.67)
		if p.x+p.z< -4.6:
			height = rng.randf_range(-.89,3.68)
		var r := rng.randf_range(.365,.874)
		var tone := BASALT.lerp(Color("4e344b"),rng.randf())
		_m.loft([[-8.88,r,r,p.x,p.z],[height,r*.76,r*.76,p.x,p.z],[height+.21,r,r,p.x,p.z],[height+.34,r,r,p.x,p.z],[height+2.29*r,.01,.01,p.x,p.z]],tone,6)
		for j in 3:
			var h := height-j*.61
			for dir: Vector3 in [X,Z]:
				_lit.beam(p+dir*r*.765+Y*(h-.38),Vector3(.081,.268,.081),Color("ffad67").darkened(rng.randf_range(.28,.82)))
		_lit.jewel(p+Y*(height+2.35*r),.053,.202,Color("ce9055"))
	_m.put(self,"SunkenCity").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for d: int in [-1,1]:
		for j in range(-6,7,2):
			_m.beam(Vector3(j,-2.62,4.30*d),Vector3(.587,4.95,.39),BASALT)
			_m.beam(Vector3(j,-.526,4.34*d),Vector3(.789,.318,.529),BRONZE)
			_lit.jewel(Vector3(j,-.984,4.572*d),.116,.385,DIADEM.darkened(.27))
		for j in range(-3,4,2):
			_m.beam(Vector3(6.3*d,-2.62,j),Vector3(.39,4.95,.587),BASALT)
			_m.beam(Vector3(6.34*d,-.526,j),Vector3(.529,.318,.789),BRONZE)
			_lit.jewel(Vector3(6.572*d,-.984,j),.116,.385,DIADEM.darkened(.27))
	for i in 6:
		_pillar(Vector3(-6.69,0,-4.77+i*1.86))
	for i in 7:
		_pillar(Vector3(-4.80+i*1.88,0,-4.77))
	for side: Vector3 in [X,Z]:
		for i in (7 if side==X else 5):
			var width := 1.88 if side==X else 1.86
			var p := Vector3(-6.69,0,-4.77)+side*width*(i+.5)
			var inward := Z if side==X else X
			for sign_x: int in [-1,1]:
				var end := p+side*width*sign_x*.5
				var w := side*sign_x
				var curve := [end+Y*2.63,p+Y*3.27+w*.78,p+Y*3.72+w*.464,p+Y*4.072]
				_m.tube(curve,[.164,.157,.135,.126],ASH,6)
				_m.tube([curve[0]+inward*.153,curve[1]+inward*.153,curve[2]+inward*.153,curve[3]+inward*.153],[.034],GOLD,5)
				_m.tube([end+Y*.66,p+w*.651+Y*.30,p+Y*.22],[.032],BRONZE,4)
			_m.tube([p+Y*3.98,p+Y*3.04],[.014],BRONZE,4)
			if i%2==0:
				_lit.jewel(p+Y*2.85,.092,.222,Color("fd9662"))
			else:
				_stopped_clock(p+Y*2.71,side,inward,1.41*i+side.z)
			var lamp := p+Y*.636
			_m.disc(lamp.x,.121,lamp.z,.124,.493,BRONZE,6)
			_lit.jewel(lamp+Y*.16,.088,.205,SAND)
	# Bronze chains on the open sides leave the approach and exit unobscured.
	for i in 6:
		var post := Vector3(6.31,0,-4.20+i*1.68)
		_rail(post,Z,i<5,1.68)
	for i in 7:
		var post := Vector3(-6.33+i*1.84,0,4.29)
		_rail(post,X,i<6 and i!=3,1.84)
	_m.put(self,"Balustrade")

func _stopped_clock(p: Vector3, right: Vector3, outward: Vector3, last_hour: float) -> void:
	# Each pendulum over the chasm stopped at a different death.
	_m.tube([p-.077*outward,p],[.329],BRONZE,16)
	_m.tube([p,p+.036*outward],[.266],INK,16)
	var face := p+outward*.047
	for i in 12:
		var a := i*TAU/12
		var axis := right*cos(a)+Y*sin(a)
		_lit.tube([face+axis*.208,face+axis*.239],[.011],GOLD,4)
	for i in 2:
		var a := last_hour+i*2.372
		_lit.tube([face,face+(Y*sin(a)+right*cos(a))*(.128+i*.065)],[.018],GILT,4)
	_lit.jewel(face,.039,.069,HELL)
	_m.tube([p-.308*Y,p-.641*Y],[.012],GOLD,4)
	_m.jewel(p-.697*Y,.084,.132,GOLD)

func _pillar(p: Vector3) -> void:
	_m.loft([[-3,.31,.31,p.x,p.z],[.18,.34,.34,p.x,p.z],[.394,.23,.23,p.x,p.z],
		[2.51,.173,.173,p.x,p.z],[2.69,.31,.31,p.x,p.z],[2.97,.22,.22,p.x,p.z],
		[3.65,.066,.066,p.x,p.z]],ASH,8)
	for height: float in [.35,2.53,2.87]:
		_m.disc(p.x,height,p.z,.27,.087,BRONZE,8)
	for axis: Vector3 in [X,Z]:
		_m.beam(p+axis*.214+Y*1.406,Vector3(.041,1.744,.041),GOLD)
		_lit.jewel(p+axis*.249+Y*1.79,.084,.276,Color("#ec8b60"))
	_m.jewel(p+Y*3.885,.114,.396,GOLD)

func _rail(p: Vector3, axis: Vector3, join: bool, length: float) -> void:
	_m.disc(p.x,.0,p.z,.115,.409,BASALT,6)
	_m.disc(p.x,.35,p.z,.137,.087,BRONZE,6)
	_lit.jewel(p+Y*.499,.079,.112,SAND)
	if join:
		_m.tube([p+Y*.308,p+axis*(.5*length)+Y*.136,p+axis*length+Y*.308],[.022],GOLD,5)

func _dais(p: Vector3, radius: float) -> void:
	_m.disc(p.x,.022,p.z,radius,.043,INK,20)
	_m.disc(p.x,.065,p.z,radius*.89,.063,ASH,20)
	_band(_m,p+.132*Y,radius*.81,.05,BRONZE,24)
	_band(_lit,p+.073*Y,radius*.914,.018,GILT,24)

func _clock() -> void:
	var post := _pivot(self,"Keeper",DIAL,TILT)
	_dais(Vector3.ZERO,.872)
	# Open escapement case, onyx base and suspended weight.
	_m.loft([[.1,.513,.342,0,0],[.325,.514,.353,0,0],[.421,.393,.275,0,0]],BRONZE,8)
	_m.beam(Vector3(0,1,-.184),Vector3(.739,1.28,.089),INK)
	for side: int in [-1,1]:
		_m.disc(side*.372,.381,0,.081,1.218,GOLD,8)
		_m.disc(side*.372,.472,0,.093,.78,BASALT,8)
		_m.tube([Vector3(side*.277,1.31,0),Vector3(side*.277,.79,0)],[.017],BRONZE,4)
		_m.jewel(Vector3(side*.277,.75,0),.065,.159,GOLD)
	_m.put(post,"Escapement")
	_lit.put(post,"GoldLeaf",Vector3.ZERO,true)
	_m.tube([Vector3.ZERO,Vector3(0,-.898,0)],[.03],GOLD)
	_m.ell(-Y*.898,Vector3(.149,.149,.048),GILT)
	_pendulum = _m.put(post,"Pendulum",Vector3(0,1.504,.04))
	var dial := _pivot(post,"Dial",Vector3(0,1.94,.045))
	_dial = dial
	dial.rotation.x = -.35
	_m.tube([-Z*.201,Z*.029],[.754],BRONZE,36)
	_m.tube([Z*.029,Z*.057],[.671],EBONY,36)
	_band(_lit,Z*.064,.669,.021,GILT,36,true)
	_band(_lit,Z*.067,.503,.009,BRONZE,36,true)
	for j in 12:
		var a := j*TAU/12
		var dir := Y.rotated(Z,a)
		_lit.beam(dir*.585+Z*.078,Vector3(.055 if j%3==0 else .028,.112,.022),GILT,Vector3(0,0,a))
		if j%3==0:
			_m.jewel(dir*.834,.114,.121,GOLD)
	# After release the clock faces the wall, revealing the running works.
	_m.tube([-Z*.208,-Z*.233],[.661],INK,32)
	_band(_lit,-Z*.243,.587,.041,SPIRIT,24,true)
	_m.put(dial,"Bezel")
	_lit.put(dial,"Ticks",Vector3.ZERO,true)
	for h in 2:
		var length := .364 if h==0 else .536
		_m.beam(Y*length*.44,Vector3(.053 if h==0 else .038,length,.02),IVORY)
		_m.jewel(Y*length,.055,.09,SAND)
		if h==0:
			_hour = _m.put(dial,"HourHand",Z*.103,true)
		else:
			_m.jewel(Vector3.ZERO,.081,.077,GILT)
			_band(_m,-Z*.423,.326,.051,BRONZE,24,true)
			for i in 6:
				var spoke := Y.rotated(Z,TAU*i/6)
				_m.tube([-Z*.426+spoke*.129,-Z*.426+spoke*.35],[.028],GOLD,5)
				_m.jewel(-Z*.426+spoke*.36,.062,.063,SPIRIT if i==0 else SAND)
			_m.tube([-Z*.455,-Z*.37],[.087],BRONZE,8)
			_minute = _m.put(dial,"MinuteHand",Z*.156,true)

func _book() -> void:
	var desk := _pivot(self,"Vellum",BOOK,TILT)
	_dais(Vector3.ZERO,.87)
	_m.loft([[.113,.444,.381,0,0],[.284,.297,.282,0,0],[.853,.212,.204,0,0],[1.032,.543,.414,0,0]],BASALT,8)
	_m.disc(0,1.028,0,.601,.055,BRONZE,8)
	for i in 8:
		var axis := X.rotated(Y,i*TAU/8)
		_m.tube([axis*.357+Y*.235,axis*.26+Y*.74,axis*.426+Y*.985],[.021],GOLD,4)
		_lit.jewel(axis*.307+Y*.565,.048,.106,SPIRIT)
	for d: int in [-1,1]:
		var at := Vector3(d*.31,1.231,0)
		var lean := Vector3(.224,0,.163*d)
		_m.beam(at-Y*.083,Vector3(.62,.081,.893),BLOOD,lean)
		_m.beam(at,Vector3(.524,.104,.805),IVORY,lean)
		for j in 8:
			var v := (j-3.5)*.072
			_m.beam(at+Vector3(0,.06-.22*v,v),Vector3(.329-.04*(j%3),.011,.019),INK,lean)
		_m.beam(at+Vector3(-d*.164,.071,.334),Vector3(.071,.016,.368),SILK,lean)
	_m.put(desk,"Ledger")
	_lit.put(desk,"Oaths",Vector3.ZERO,true)
	_m.beam(Vector3(.274,0,0),Vector3(.539,.013,.793),GILT)
	_flip = _m.put(desk,"Page",Vector3(0,1.276,0))
	# The dead orbit the ledger, their tails unwinding into the gold ink.
	for i in 3:
		var angle := i*TAU/3
		var radial := X.rotated(Y,angle)
		var p := radial*.49+Y*(.27*i)
		_m.ell(p,Vector3(.132,.168,.118),SPIRIT,Vector3.ZERO,8)
		_m.tube([p-Y*.055,p-Y*.34-radial*.097,p-Y*.55-radial*.228+radial.cross(Y)*.167],[.128,.064,.006],Color("#32a8b7"))
		for d: int in [-1,1]:
			_m.ell(p+Vector3(d*.054,.025,.101),Vector3(.022,.049,.022),INK,Vector3.ZERO,6)
	_shades = _m.put(desk,"Souls",Y*1.988,true)

func _throne() -> void:
	# Behind the king a ring of stilled suns eclipses the distant city.
	var throne := _pivot(self,"Court",KING,.522)
	_dais(Vector3.ZERO,1.19)
	_m.beam(Vector3(0,.573,-.183),Vector3(1.588,.863,1.164),BASALT)
	_m.beam(Vector3(0,.982,-.12),Vector3(1.706,.198,1.25),BLOOD)
	_m.beam(Vector3(0,1.79,-.67),Vector3(1.642,2.958,.32),EBONY)
	_m.beam(Vector3(0,1.96,-.465),Vector3(1.398,2.34,.194),BLOOD)
	for side: int in [-1,1]:
		for i in 3:
			var x := side*(.706+.228*i)
			var cap := 3.485-.282*i
			_m.loft([[.182,.117,.169,x,-.69],[cap,.132,.154,x,-.69],[cap+.413,.004,.004,x,-.689]],BRONZE.darkened(.116*i),6)
			_m.jewel(Vector3(x,cap,-.518),.124,.183,GOLD)
		var rest := Vector3(side*.805,1.239,.019)
		_m.beam(rest,Vector3(.31,.409,1.35),BASALT)
		_m.beam(rest+Y*.181,Vector3(.337,.095,1.425),BRONZE)
		_m.beam(rest+Vector3(0,-.438,.469),Vector3(.221,1.151,.248),ASH)
		_m.jewel(rest+Vector3(0,-.209,.729),.154,.287,GOLD)
		# A heavy trailing mantle hangs from the seat over the plinth.
		var mantle := Vector3(side*.733,.999,.356)
		for j in 5:
			var bias := Vector3(.082*side*j,.0,-.083*j)
			_m.tube([mantle+bias,mantle+bias+Vector3(.27*side,-.464,.105),mantle+bias+Vector3(.49*side,-.864,.21)],[.109,.116,.127],BLOOD.lightened(.057*(j%3)),5)
		# Folded knees and pointed sabatons are fixed to the seated pose.
		var knee := Vector3(.399*side,.979,.854)
		_m.tube([Vector3(side*.239,1.165,.056),knee,knee+Vector3(.078*side,-.671,.094)],[.288,.204,.114],INK,8)
		_m.ell(knee,Vector3(.216,.243,.169),BRONZE)
		_m.jewel(knee+Z*.151,.111,.178,GOLD)
		_m.loft([[.16,.111,.122,side*.467,.91],[.588,.148,.146,side*.481,.93],[.696,.183,.175,side*.461,.91]],BASALT,8)
		_m.disc(.461*side,.599,.921,.173,.054,GOLD,8)
		_m.tube([Vector3(side*.47,.27,.909),Vector3(side*.51,.245,1.139),Vector3(side*.581,.173,1.408)],[.155,.137,.044],INK,7)
		_m.jewel(Vector3(side*.509,.364,1.142),.084,.047,GOLD)
	# The left claw leans on the staff. The right hand offers time.
	for y: float in [.41,.619,1.517,2.294,2.415]:
		_m.disc(-.968,y,.82,.086,.07,BRONZE,8)
	_m.disc(-.968,.132,.82,.044,2.356,GOLD,8)
	_m.rim(Vector3(-.968,2.695,.82),.232,.03,GOLD)
	_lit.jewel(Vector3(-.968,2.695,.82),.092,.153,SAND)
	var crown := Vector3(0,2.884,-.86)
	_m.tube([crown-Z*.129,crown],[1.329],INK,48)
	_band(_m,crown+Z*.014,1.309,.135,BRONZE,48,true)
	_band(_lit,crown+Z*.018,1.265,.059,SAND,48,true)
	_band(_lit,crown+Z*.023,1.435,.019,GILT,48,true)
	# A single place stays set for the pilgrim. On refusal the goblet
	# remains upside down, as described in the oathkeeper's dialogue.
	var tray := Vector3(1.171,.772,.707)
	_m.disc(tray.x,.025,tray.z,.127,.666,BASALT,8)
	_m.disc(tray.x,.102,tray.z,.259,.099,BRONZE,8)
	_m.disc(tray.x,.666,tray.z,.302,.106,GOLD,12)
	_m.put(throne,"Throne")
	_lit.put(throne,"Eclipse",Vector3.ZERO,true)
	_m.loft([[-.194,.117,.117,0,0],[-.152,.096,.096,0,0],[-.125,.029,.029,0,0],
		[-.039,.029,.029,0,0],[.046,.127,.127,0,0],[.194,.149,.149,0,0]],GILT,10)
	_m.disc(0,.193,0,.124,.005,BLOOD,10)
	_m.rim(Y*.089,.132,.018,BRONZE,true)
	_cup = _m.put(throne,"Cup",tray+Y*.197)
	for n in 48:
		var a := n*TAU/48
		var ray := Y.rotated(Z,a)
		var tangent := X.rotated(Z,a)
		var length := 1.97 if n%4==0 else 1.56
		_m.tri(ray*1.444-tangent*.049,ray*1.444+tangent*.049,ray*length,GILT if n%4==0 else BRONZE)
		if n%4==0:
			_m.beam(ray*1.697,Vector3(.119,.119,.077),SAND,Vector3(0,0,a+TILT))
	_orbit = _m.put(throne,"Orbit",crown+Z*.041,true)
	_king = _pivot(throne,"Nerez",Y*1.013)
	_body()
	_mask()
	_offer()
	for side: int in [-1,1]:
		_wing(side)

func _body() -> void:
	_m.loft([[.006,.63,.426,0,.125],[.279,.518,.33,0,.118],
		[.562,.442,.279,0,.107],[1.011,.704,.372,0,.063],
		[1.214,.61,.303,0,.07],[1.297,.275,.232,0,.081]],BLOOD,12)
	_m.loft([[1.18,.273,.233,0,.081],[1.517,.217,.206,0,.119]],Color("6f2639"),9)
	_m.disc(0,.409,.127,.472,.102,INK,12)
	for side: int in [-1,1]:
		for j in 3:
			var y := .641+.185*j
			var p := Vector3(0,y,.422)
			var q := p+Vector3(side*(.454+j*.089),.221,-.122)
			_m.quad(p,p+Y*.169,q+Y*.191,q,ASH.darkened(.09*j))
			_m.tube([p,p*.5+q*.5+Z*.051,q],[.036,.024,.019],GOLD,5)
		var shoulder := Vector3(.709*side,1.129,.085)
		for j in 3:
			var h := shoulder+Vector3(j*.085*side,-.106*j,.04*j)
			_m.ell(h,Vector3(.36,.184,.389),BASALT.lightened(.096*(2-j)),Vector3(0,0,-.238*side),8)
			_m.tube([h+Vector3(-.24*side,.064,.261),h+Vector3(.113*side,-.074,.369),h+Vector3(.344*side,-.052,.172)],[.034],GOLD,5)
		_m.tube([shoulder,shoulder+Vector3(.208*side,.205,0),shoulder+Vector3(.347*side,.457,-.142)],[.127,.078,.008],BRONZE,6)
		_m.tube([Vector3(.207*side,1.35,-.187),Vector3(.407*side,1.505,-.254),Vector3(.56*side,1.848,-.359)],[.177,.112,.008],BLOOD,7)
		_m.tube([Vector3(side*.764,1.05,.118),Vector3(side*.895,.594,.281)],[.156,.144],BASALT,8)
	_m.tube([Vector3(-.895,.594,.281),Vector3(-.963,.773,.766)],[.173,.117],BRONZE,8)
	for i in 4:
		_m.tube([Vector3(-1.078,.714+i*.058,.774),Vector3(-1.058,.703+i*.056,.899),Vector3(-.926,.695+i*.052,.918)],[.042,.036,.021],IVORY,5)
	_m.jewel(Vector3(0,.924,.487),.142,.269,GOLD)
	_m.jewel(Vector3(0,.924,.563),.088,.157,SILK)
	_m.put(_king,"Regalia")

func _mask() -> void:
	_face = _pivot(_king,"Face",Vector3(0,1.663,.207))
	# A long, lacquered death mask, broken by a fissure of sunset light.
	_m.loft([[-.414,.064,.116,0,.106],[-.236,.244,.266,0,.051],
		[.023,.354,.301,0,.01],[.247,.301,.26,0,0],[.338,.152,.193,0,-.011]],Color("#451c2e"),10)
	for side: int in [-1,1]:
		var eye := Vector3(.148*side,.012,.294)
		_m.ell(eye,Vector3(.164,.106,.051),INK,Vector3(0,.193*side,.25*side),8)
		_lit.ell(eye+Z*.051,Vector3(.109,.036,.024),SAND,Vector3(0,.193*side,.313*side),7)
		_lit.ell(eye+Z*.074,Vector3(.031,.052,.014),IVORY,Vector3.ZERO,6)
		_m.tube([Vector3(0,.016,.359),Vector3(.219*side,.144,.331),Vector3(.431*side,.203,.117)],[.063,.072,.008],GOLD,5)
		_m.tube([Vector3(.318*side,.004,.144),Vector3(.237*side,-.176,.261),Vector3(.056*side,-.323,.316)],[.078,.071,.021],BRONZE,5)
		_m.tube([Vector3(.163*side,-.143,.292),Vector3(.127*side,-.285,.349)],[.035,.004],IVORY,6)
		_m.tube([Vector3(.304*side,.04,-.016),Vector3(.523*side,.143,-.073),Vector3(.745*side,.37,-.162)],[.127,.091,.006],SILK,6)
		# Ivory horns sweep out, curl back, then taper into gold-tipped hooks.
		var horn := [Vector3(.228*side,.219,.032),Vector3(.449*side,.329,.021),Vector3(.586*side,.547,-.036),
			Vector3(.643*side,.78,-.192),Vector3(.549*side,.946,-.291),Vector3(.355*side,1.063,-.314)]
		_m.tube(horn,[.165,.136,.119,.087,.042,.004],IVORY,8)
		for j in 4:
			var start:Vector3 = horn[j]
			var end:Vector3 = horn[j+1]
			_m.tube([start.lerp(end,.25),start.lerp(end,.53)],[.166-j*.026,.161-j*.027],BRONZE,8)
		_m.tube([Vector3(.173*side,.203,.193),Vector3(.265*side,.707,.012)],[.077,.002],GOLD)
	_m.tube([Vector3(0,.396,.097),Vector3(0,.058,.316),Vector3(0,-.149,.396)],[.082,.066,.023],GOLD,6)
	_m.jewel(Vector3(0,.294,.274),.116,.243,BRONZE)
	_lit.jewel(Vector3(0,.297,.327),.064,.148,HELL)
	_m.jewel(Vector3(0,-.344,.237),.117,.207,INK)
	_m.put(_face,"Horns")
	_lit.put(_face,"Gaze",Vector3.ZERO,true)

func _offer() -> void:
	_open = _pivot(_king,"OpenHand",Vector3(.895,.594,.281))
	_m.tube([Vector3.ZERO,Vector3(.134,.103,.387),Vector3(.141,.147,.522)],[.153,.152,.099],BRONZE,8)
	for j in 3:
		var a := Vector3(.119,.096,.333+j*.069)
		_m.tube([a,a+Z*.031],[.172-j*.018],GOLD,8)
	_m.ell(Vector3(.15,.184,.619),Vector3(.151,.067,.193),Color("75273d"),Vector3.ZERO,8)
	for i in 5:
		var grip := Vector3(.15+(i-2)*.069,.203,.626)
		var mid := grip+Vector3((i-2)*.026,.073,.126-.021*absf(i-2))
		_m.tube([grip,mid,mid+Vector3(-.026,.115,.038),mid+Vector3(-.041,.164,.014)],[.041,.034,.022,.004],IVORY,5)
	_m.put(_open,"Fingers")
	_m.jewel(Vector3.ZERO,.139,.232,GILT)
	_m.rim(Vector3.ZERO,.187,.018,HELL,true,14)
	_sand = _m.put(_open,"LastSecond",Vector3(.123,.554,.647),true)

	for i in 12:
		var a := i*TAU/12
		var dir := Y.rotated(Z,a)
		var midpoint := dir*.205
		_m.rim(midpoint,.063,.012,GOLD,i%2==0,8)
		_m.beam(dir*.293,Vector3(.021,.106,.026),GILT,Vector3(0,0,a))
		_m.jewel(dir*.349,.026,.033,SAND)
	_chain = _m.put(_open,"MinuteChain",Vector3(.122,.611,.663),true)
	_chain.hide()

func _wing(side: int) -> void:
	# Three separate folded panels meet at a copper spar. The spine tips
	# fan outward past the throne without reaching the clock or the ledger.
	var apex := Vector3(1.016*side,1.122,-.403)
	var origin := Vector3.ZERO
	var spurs := [Vector3(.317*side,.067,-.04),Vector3(.811*side,-.454,-.071),
		Vector3(1.237*side,-.761,.093),Vector3(1.832*side,-.649,.28),Vector3(1.663*side,.288,.127)]
	for i in range(1,spurs.size()):
		var a: Vector3=spurs[i-1]
		var b: Vector3=spurs[i]
		var fold := apex.lerp(a.lerp(b,.512),.758)-Z*.222
		_m.tri(apex,a,fold,BLOOD)
		_m.tri(apex,fold,b,Color("#ac2943"))
		_m.tube([a,fold+Z*.026,b],[.017],BRONZE,4)
	for tip: Vector3 in spurs:
		_m.tube([apex,tip],[.058,.019],BASALT,5)
		_m.tube([tip,tip+(tip-apex).normalized()*.137],[.036,.002],GOLD,5)
	_m.tube([origin,Vector3(.483*side,.633,-.332),apex,Vector3(1.227*side,1.68,-.421)],[.138,.141,.109,.004],BRONZE,7)
	_m.tube([apex,Vector3(1.542*side,.824,-.076),spurs[-1]],[.121,.073,.019],ASH,6)
	_m.jewel(apex+Z*.1,.092,.146,SAND)
	_wings.append(_m.put(_king,"LeftWing" if side<0 else "RightWing",Vector3(.312*side,.964,-.345)))

func sync(s: State, reduced: bool) -> void:
	if not is_node_ready():
		return
	var t := 0.0 if reduced else s.elapsed
	var oath: Variant = s.flags.get(&"covenant")
	var branch := str(oath.get("branch","open")) if oath is Dictionary else "open"
	if t==_last and reduced==_still and branch==_branch:
		return
	if branch!=_branch:
		_branch = branch
		_sand.visible = branch=="open"
		_chain.visible = branch=="bound"
		_cup.rotation.x = PI if branch=="refused" else 0.0
		_dial.rotation.y = PI if branch=="freed" else 0.0
	_still = reduced
	_last = t
	var breath := sin(t*1.714)
	var offer := (sin(.946*t-.824)+1.0)*.5
	_king.position.y = 1.013+.025*breath
	_king.rotation = Vector3(-.067+.033*breath,.085*sin(t*.734),0)
	var attention := 0.0 if reduced else clampf(atan2(s.pos.x,s.pos.y-KING.z)-.522,-.43,.43)
	_face.rotation = Vector3(-.344+.077*cos(t*.913),attention+.086*sin(t*.866),.045*sin(.347*t))
	_open.rotation = Vector3(-.23*offer,.154*sin(t*.83),.118*offer)
	_sand.position.y = .601+.067*sin(t*2.794)
	_sand.rotation.y = t*1.53
	for i in 2:
		var sign_x := -1.0 if i==0 else 1.0
		_wings[i].rotation.y = sign_x*(.219+.143*sin(t*1.117))
		_wings[i].rotation.z = sign_x*.056*breath
	_orbit.rotation.z = t*.105
	var direction := 1.0 if branch=="freed" else -1.0
	_minute.rotation.z = direction*fmod(t*TAU/15.0,TAU)
	_hour.rotation.z = -PI*.667+direction*fmod(t*TAU/180.0,TAU)
	_chain.rotation.z = _minute.rotation.z
	_pendulum.rotation.z = .186*sin(t*3.142)
	_shades.position.y = 1.948+.087*sin(t*2.371)
	_shades.rotation.y = t*.873
	var leaf := fmod(t,5.83)
	_flip.rotation = Vector3(.224,0,.189+2.76*(smoothstep(.0,1.6,leaf)-smoothstep(3.9,5.4,leaf)))
	_light.light_energy = 2.44+.096*breath+.049*sin(t*7.913)
