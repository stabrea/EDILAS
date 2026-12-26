extends Node3D
## Echo Basin and the ice fields of Lys. The local height datum follows
## the pilgrim so camera, close interaction and old records keep 2D coordinates.
const State = preload("res://core/state.gd")
const Relief = preload("res://pilgrimage3d/stellar_relief.gd")
const Walk = preload("res://world/moon_walk.gd")
const Kit = preload("res://pilgrimage3d/arena_grounds_batch.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const ACROSS := Vector3(.70710678,0,-.70710678)
const FRONT := Vector3(.70710678,0,.70710678)
const HIGH := Y*.8253356-FRONT*.5646425
const FAULT := Vector3(-4,0,-2)
const NEST := Vector3(0,0,-3)
const LENS := Vector3(4,0,-2)
const PAD := Vector3(0,0,4)
const SHALE := Color("233455")
const INDIGO := Color("454e8f")
const ICE := Color("9cd8ed")
const MILK := Color("e7faff")
const MINT := Color("69ffdd")
const AMBER := Color("ffb646")
const BRASS := Color("ca7950")
const VIOLET := Color("b686ff")
static var _cache: Dictionary = {}
static var _glacier:ShaderMaterial
var _heavens:=MeshInstance3D.new()
var _ice:=MeshInstance3D.new()
var sheet:=preload("res://pilgrimage3d/lys_surface.gd").new()
var _adult: Node3D
var _left: Node3D
var _right: Node3D
var _young: Node3D
var _chick_left: Array[Node3D] = []
var _chick_right: Array[Node3D] = []
var _lamps: Node3D
var _pulse: Node3D
var _reply: Node3D
var _lid: Node3D
var _lens: Node3D
var _phase := -1
var _rise := 0.0

func _part(parent: Node3D,key: String,draw: Callable) -> Node3D:
	if not _cache.has(key):
		var k := Kit.new()
		draw.call(k)
		_cache[key]=k.bake(true)
	var joint := Node3D.new()
	joint.name=key
	parent.add_child(joint)
	var layers: Array[ArrayMesh]=_cache[key]
	for i: int in 2:
		if layers[i].get_surface_count()==0: continue
		var surface := MeshInstance3D.new()
		surface.mesh=layers[i]
		surface.name="Stone" if i==0 else "Light"
		surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key=="Basin" and i==0:
			if not _glacier:
				_glacier=ShaderMaterial.new()
				_glacier.shader=preload("res://pilgrimage3d/ice_basin.gdshader")
				var snow:=preload("res://pilgrimage3d/terrain.gd")._material(true)
				_glacier.set_shader_parameter("fleck",snow.get_shader_parameter("fleck"))
			surface.material_override=_glacier
			surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		elif key in ["SurveyLens","Shell","Beacons"] and i==0:
			surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		joint.add_child(surface)
	return joint

func _init() -> void:
	name="EchoBasin"
	_part(self,"Basin",_terrain)
	_heavens.name="Haven"
	var plane:=QuadMesh.new()
	plane.size=Vector2(2.,2.)
	_heavens.mesh=plane
	_heavens.material_override=_paint(preload("res://pilgrimage3d/lys_sky.gdshader"))
	_heavens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_heavens)
	_ice.name="Highlands"
	_ice.material_override=_paint(preload("res://pilgrimage3d/lys_frost.gdshader"))
	_ice.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(_ice)
	_surface(0,Vector2.ZERO)
	_lens=_part(self,"SurveyLens",_optics)
	_lens.position=LENS
	_lid=_part(self,"Shell",_shell)
	_lid.position=NEST
	_pulse=_part(self,"Pulse",_signal)
	_pulse.position=FAULT
	_reply=_part(self,"Reply",_flash)
	_reply.hide()
	_lamps=_part(self,"Beacons",_beacons)
	_adult=_part(self,"Veilwing",_thorax)
	_left=_part(_adult,"Left",_wing.bind(-1))
	_right=_part(_adult,"Right",_wing.bind(1))
	_young=Node3D.new()
	_young.name="Fledglings"
	add_child(_young)
	for i: int in 2:
		var chick := _adult.duplicate() as Node3D
		chick.name="Chick%d"%i
		chick.scale=Vector3.ONE*(.32+.06*i)
		_young.add_child(chick)
		_chick_left.append(chick.get_node("Left") as Node3D)
		_chick_right.append(chick.get_node("Right") as Node3D)
	_adult.hide()
	_young.hide()
	_lamps.hide()

func _paint(shader:Shader)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("fleck",_glacier.get_shader_parameter("fleck"))
	return mat

func _surface(world_seed:int,p:Vector2)->void:
	if sheet.rebuild(world_seed,p):
		_ice.mesh=sheet.surface()
	# The sky stays camera-centred. Every other fixture, including the
	# two outlying sites, moves by the same amount as the surrounding ice.
	position.y=-sheet.ground(p)

# Sample the rendered triangles, including the crater lip behind the hero.
# Each tested point bounds the pitch needed to keep the whole boom above ice.
func clear_pitch(s:State,axis:Vector2,arm:float,height:float,angle:float)->float:
	_surface(s.seed_value,s.pos)
	var base:=sheet.ground(s.pos)
	var required:=angle
	for i in range(1,25):
		var distance:=arm*cos(angle)*i/24.
		var rise:=sheet.ground(s.pos+axis*distance)-base+.37-height
		if rise>0.:required=maxf(required,atan2(rise,distance))
	return minf(1.32,required)

func sync(s: State,reduced: bool) -> void:
	_surface(s.seed_value,s.pos)
	var t := 0.0 if reduced else s.elapsed
	var phase := Walk.stage(s)
	if phase!=_phase:
		# A loaded record starts in flight. Only a live answer opens the shell.
		_rise=t if _phase==Walk.Echo.HEARD and phase==Walk.Echo.ANSWERED else t-2.0
		_phase=phase
	var discovered := phase>=Walk.Echo.ANSWERED
	_adult.visible=discovered
	_lid.visible=not discovered
	_young.visible=phase==Walk.Echo.RESERVE
	_lamps.visible=phase==Walk.Echo.BEACON
	var beat := fposmod(t,2.4)
	var pulse := maxf(0.0,1.0-6.0*minf(absf(beat-.36),absf(beat-.87)))
	_pulse.scale=Vector3.ONE*(1.0 if reduced else .72+.34*pulse)
	var camera:=get_viewport().get_camera_3d() if is_inside_tree() else null as Camera3D
	_lens.visible=not Relief.shadowed(LENS,s.pos,camera)
	if is_instance_valid(camera):
		var span:=82.0*tan(deg_to_rad(camera.fov)*.5)
		var basis:=camera.global_basis.scaled_local(Vector3(3.4*span,1.05*span,1.))
		_heavens.global_transform=Transform3D(basis,camera.global_position-camera.global_basis.z*82.)
	var delay := t-_rise
	_reply.visible=not reduced and discovered and delay>=0.0 and delay<.92
	if _reply.visible:
		var progress := fposmod(delay,.46)/.46
		_reply.position=(LENS+Y*1.59).lerp(NEST+Y*.93,progress)
		_reply.scale=Vector3.ONE*(.17+.83*sin(progress*PI))
	if not discovered: return
	var free := 1.0 if reduced else smoothstep(.36,1.4,delay)
	var spread := lerpf(1.42,.37+.55*sin(4.1*t),free)
	_adult.position=NEST+Y*(.42+free*(1.33+.14*sin(2.05*t)))+free*(ACROSS*.42*sin(t*.96)-FRONT*.19*cos(1.18*t))
	_adult.rotation=Vector3(-.51+.13*cos(2.05*t),PI*.25+.27*sin(t*.96),.12*cos(t*.96))
	_left.rotation.y=spread
	_right.rotation.y=-spread
	if _young.visible:
		for i: int in 2:
			var chick := _young.get_child(i) as Node3D
			var side := 2*i-1
			var a := t*2.7+i*2.83
			chick.position=NEST+ACROSS*(1.09*side+.21*cos(a))+Y*(.95+.18*sin(a))+FRONT*.29*sin(a)
			chick.rotation=Vector3(-.46,PI*.25+.57*cos(a),.25*sin(a))
			_chick_left[i].rotation.y=.31+.68*sin(a*2.3)
			_chick_right[i].rotation.y=-_chick_left[i].rotation.y

# The receiver is a shallow parabolic dish on a splayed tripod. The ice
# arch has a walkable opening and a matching pair of navigation lights.
func _survey(k:Kit)->void:
	var base:=Vector3(Walk.SITES[0].x,-2.35,Walk.SITES[0].y)
	var post:=base+Y*2.65
	var normal:=(Y*.65+Z*.69+X*.28).normalized()
	var arm:=Y.cross(normal).normalized()
	var up:=normal.cross(arm)
	for j:int in 24:
		var a:=j*TAU/24
		var b:=(j+1)*TAU/24
		var u:=arm*cos(a)+up*sin(a)
		var v:=arm*cos(b)+up*sin(b)
		var p:=post+u*1.62+normal*.6
		var q:=post+v*1.62+normal*.6
		var c:=post+u*.89+normal*.17
		var d:=post+v*.89+normal*.17
		k.tri(post,c,d,INDIGO)
		k.quad(c,p,q,d,ICE if j%3 else SHALE)
		k.lit.quad(p,q,q-v*.05,p-u*.05,AMBER)
		if j%8==0:
			k.beam(p,post+normal*1.3,.036,MILK)
			var leg:=X.rotated(Y,a)*1.11
			k.beam(base+leg-Y*.54,post,.103,BRASS)
	k.lit.ell(post+normal*1.3,Vector3.ONE*.16,MINT,Vector3.ZERO,7)
	var arch:=Vector3(Walk.SITES[1].x,2.15,Walk.SITES[1].y)
	for j:int in 16:
		var u:=Vector3(2.9*cos(j*PI/16),4.46*sin(j*PI/16)-.64,.43*sin(j*.7))
		var v:=Vector3(2.9*cos((j+1)*PI/16),4.46*sin((j+1)*PI/16)-.64,.43*sin((j+1)*.7))
		k.tube(arch+u,arch+v,.57+.15*cos(j*3.),.69,INDIGO.lerp(ICE,.52+.32*sin(j)),7)
		if j%2==0:
			_spire(k,arch+u,.39,1.17+.65*cos(j*.73),.25)
	for sign_x:int in [-1,1]:
		var p:=arch+X*sign_x*1.21
		k.tube(p-Y*.7,p+Y*.91,.21,.12,BRASS,7)
		k.lit.ell(p+Y*1.07,Vector3(.151,.28,.151),MINT,Vector3.ZERO,7)
	k.tube(arch-Y*.18,arch+Y*.13,.54,.44,SHALE,9)
	k.lit.ell(arch+Y*.13,Vector3(.25,.07,.25),AMBER,Vector3.ZERO,7)

func _terrain(k: Kit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=86234
	_survey(k)
	# Pairs of lights point north to the saddle, leaving the approach clear.
	for i:int in 4:
		var p:=Vector3(-1.3-i*.54,0,-6.1-i*1.25)
		k.tube(p-Y*.09,p+Y*.42,.065,.04,BRASS,6)
		k.lit.ell(p+Y*.51,Vector3(.061,.13,.061),AMBER,Vector3.ZERO,5)
	for c: Vector3 in [Vector3(-4.3,0,2.15),Vector3(4.73,0,2.48),Vector3(-1.53,0,-.36),Vector3(2.03,0,-3.4)]:
		_crater(k,c,.62+.12*absf(c.x))
	for i: int in 590:
		var p := Vector3(rng.randf_range(-7.1,7.1),-.028,rng.randf_range(-5.1,5.1))
		var v := X.rotated(Y,rng.randf()*TAU)*rng.randf_range(.022,.137)
		k.tri(p-v,p+v,p+v.cross(Y)*.42,ICE if i%4 else INDIGO)
	for i: int in 47:
		var p := Vector3(rng.randf_range(-6.42,6.42),-.038,rng.randf_range(-4.56,4.44))
		var scale := rng.randf_range(.042,.168)
		k.stone(p,Vector3(1,.67,.83)*scale,INDIGO.lerp(ICE,rng.randf()),i)
	# Deep-water impact rings and the scar of a glancing strike. These are
	# shallow depressions, so every tile on the shelf is still traversable.
	for crater: Vector3 in [Vector3(-8.6,0,2),Vector3(7.78,0,3.48),Vector3(-1.13,0,-7.62),Vector3(2.02,0,7.24)]:
		_crater(k,crater,1.3+.47*sin(crater.z))
		for i:int in 10:
			var a:=Vector3.RIGHT.rotated(Y,i*2.35+crater.x)
			var r:=rng.randf_range(.061,.20)
			k.stone(crater+a*(1.62+.46*sin(i*2.26))-Y*.049,Vector3(r,.75*r,r),SHALE.lerp(ICE,rng.randf()),crater.x*1.36+i)
	_seam(k,Vector3(-5.76,0,3.22),Vector3(-8.1,0,2.3),7)
	_seam(k,Vector3(-6.37,0,-4.12),Vector3(-8.14,0,-5.52),8)
	_seam(k,FAULT,NEST,9)
	_seam(k,FAULT,Vector3(-5.76,0,3.22),7)
	_seam(k,FAULT,Vector3(-6.37,0,-4.12),11)
	for pos: Vector3 in [NEST,FAULT,LENS]:
		for j: int in 16:
			var p := pos-Y*.009
			var a := X.rotated(Y,TAU*j/16)
			var b := X.rotated(Y,TAU*(j+1)/16)
			k.tri(p,p+a*.55,p+b*.55,SHALE)
			k.quad(p+a*.55,p+a*.72-Y*.041,p+b*.72-Y*.041,p+b*.55,INDIGO)
	for i: int in 7:
		var a := i*TAU/7.0
		_spire(k,FAULT+X.rotated(Y,a)*.31-Y*.05,.18,.63+.32*sin(a),.14*cos(a))
	for i: int in 11:
		var a := X.rotated(Y,i*TAU/11)
		var p := NEST+a*.43
		k.tube(p-Y*.09,p+a*.23+Y*(.31+.12*sin(i*4)),.158,.043,INDIGO.lerp(VIOLET,.58),5)
	k.lit.ell(NEST+Y*.16,Vector3(.43,.16,.43),MINT,Vector3.ZERO,9)
	_landing(k)

func _spire(k: Kit,p: Vector3,r: float,h: float,lean: float) -> void:
	var top := p+Y*maxf(.16,h)+ACROSS*lean
	for i: int in 5:
		var a := X.rotated(Y,i*TAU/5)*r
		var b := X.rotated(Y,(i+1)*TAU/5)*r
		var u := top.lerp(p,.23+.12*sin(p.x*5.1+i*TAU/5))+a*.68
		var v := top.lerp(p,.23+.12*sin(p.x*5.1+(i+1)*TAU/5))+b*.68
		k.quad(p+a,p+b,v,u,INDIGO.lerp(ICE,.43+.31*sin(i*3.73)))
		k.lit.tri(u,v,top,ICE.lerp(MILK,.48+.42*cos(i*1.28)))

func _crater(k: Kit,c: Vector3,r: float) -> void:
	for i: int in 19:
		var a := X.rotated(Y,i*TAU/19)*r*(.92+.075*sin(6.8*i))
		var b := X.rotated(Y,(i+1)*TAU/19)*r*(.92+.075*sin(6.8*((i+1)%19)))
		var p := c+a*.79+Y*.056
		var q := c+b*.79+Y*.056
		k.quad(c+a-Y*.045,c+b-Y*.045,q,p,ICE)
		k.quad(p,q,c+b*.63,c+a*.63,INDIGO)
		# The lenses in the ice are shallow frozen pools. Layered bands
		# and bubbles make the walkable surface read separately from a pit.
		k.quad(c+a*.63,c+b*.63,c+b*.49+Y*.004,c+a*.49+Y*.004,Color("337388"))
		k.tri(c+Y*.004,c+a*.49+Y*.004,c+b*.49+Y*.004,Color("265b78"))
		if i%3==0:
			var mark:=c+a*(.15+.027*(i%9))+Y*.012
			k.lit.tri(mark-X*.027,mark+Z*.016,mark+X*.033,Color("91ccdd"))

func _seam(k: Kit,a: Vector3,b: Vector3,steps: int) -> void:
	var normal := (b-a).normalized().cross(Y)
	var p := a
	for i: int in steps:
		var q := a.lerp(b,float(i+1)/steps)+normal*(.17*sin(3.77*i))
		var w := normal*.102
		k.quad(p-w,p+w,q+w,q-w,SHALE)
		p.y=.014
		q.y=.014
		k.lit.quad(p-w*.29,p+w*.29,q+w*.29,q-w*.29,MINT)
		p=q
		p.y=0.0

func _signal(k: Kit) -> void:
	for i: int in 24:
		var a := X.rotated(Y,i*TAU/24)
		var b := X.rotated(Y,(i+1)*TAU/24)
		for r: float in [.73,.92]:
			k.lit.quad(a*r,a*(r+.035),b*(r+.035),b*r,MINT)
	k.lit.ell(Y*1.17,Vector3(.127,.19,.127),MINT,Vector3.ZERO,7)

func _flash(k: Kit) -> void:
	var tail := (LENS-NEST+Y*.66).normalized()
	k.lit.tube([tail*.62,Vector3.ZERO,-tail*.11],[.013,.086,.028],AMBER,7)
	k.lit.ell(-tail*.06,Vector3.ONE*.112,MILK,Vector3.ZERO,7)
	k.lit.quad(-ACROSS*.046,-HIGH*.29,ACROSS*.046,HIGH*.29,MINT)

func _landing(k: Kit) -> void:
	# Brass return seal set into the ice, two mirrored chevrons towards orbit.
	k.tube(PAD-Y*.09,PAD,.88,.84,SHALE,24)
	k.ring(PAD+Y*.009,.81,.09,BRASS)
	for i: int in 32:
		var a := X.rotated(Y,i*TAU/32)
		var b := X.rotated(Y,(i+.81)*TAU/32)
		var center := PAD+Y*.012
		k.lit.quad(center+a*.69,center+b*.69,center+b*.63,center+a*.63,AMBER)
	for side: int in [-1,1]:
		for j: int in 2:
			var p := PAD+Z*(.13+.27*j)+Y*.023
			var q := p+X*side*.39-Z*.29
			k.lit.quad(p,q,q-Z*.13,p-Z*.13,MILK)
		for j: int in 5:
			k.glow(PAD+X*side*.69-Z*(1.01+j*.49),Vector3(.063,.029,.19),AMBER)

func _beacons(k: Kit) -> void:
	for side: int in [-1,1]:
		var foot := PAD+X*side*1.85+Z*.96
		k.tube(foot-Y*.09,foot+Y*.45,.34,.17,BRASS,8)
		k.tube(foot+Y*.38,foot+Y*1.77,.094,.061,SHALE,8)
		for h: float in [1.34,1.75]:
			k.tube(foot+Y*h,foot+Y*(h+.079),.191,.217,BRASS,8)
		k.lit.tube([foot+Y*1.41,foot+Y*1.75],[.152],AMBER,8)
		k.lit.ell(foot+Y*1.91,Vector3(.13,.11,.13),MILK,Vector3.ZERO,7)

func _optics(k: Kit) -> void:
	for i: int in 3:
		var d := X.rotated(Y,TAU*i/3)*.42
		k.tube(d-Y*.065,Y*1.02,.062,.042,BRASS,6)
		k.tube(d-Y*.036,d+Y*.068,.119,.097,SHALE,6)
	k.tube(Y*.87,Y*1.24,.215,.097,SHALE,9)
	var p := Y*1.59
	# Three concentric, inclined gimbals with a suspended faceted emitter.
	for i: int in 3:
		var axis := ACROSS.rotated(Y,.75*i)+Y*.37*i
		var u := axis.normalized()
		var v := FRONT.rotated(Y,.75*i).cross(u).normalized()
		var r := .57-.13*i
		for j: int in 20:
			var a := TAU*j/20
			var b := TAU*(j+1)/20
			var start := p+(u*cos(a)+v*sin(a))*r
			var end := p+(u*cos(b)+v*sin(b))*r
			k.beam(start,end,.035,BRASS if i!=1 else MILK)
	k.lit.ell(p,Vector3(.131,.215,.131),AMBER,Vector3.ZERO,8)
	for side: int in [-1,1]:
		k.lit.ell(Y*1.08+ACROSS*.071*side+FRONT*.15,Vector3.ONE*.043,MINT,Vector3.ZERO,6)

func _shell(k: Kit) -> void:
	for i: int in 10:
		var a := X.rotated(Y,TAU*i/10)
		var w := a.cross(Y)*.104
		var p := a*.34+Y*.39
		var top := Y*.94+a*.077
		k.tri(a*.27+Y*.12,p+w,p-w,INDIGO)
		k.tri(p-w,p+w,top,VIOLET.lightened(.12*(i%3)))
		k.tri(p-w*.18,p+w*.18,top,MINT)

func _thorax(k: Kit) -> void:
	# Local Z points towards the eye. The wings pivot about the body axis.
	k.lit.ell(Vector3.ZERO,Vector3(.123,.39,.127),MILK,Vector3.ZERO,9)
	k.lit.ell(Y*.299,Vector3(.154,.149,.132),AMBER,Vector3.ZERO,8)
	for side: int in [-1,1]:
		k.lit.ell(Vector3(side*.081,.334,.105),Vector3(.054,.058,.042),SHALE,Vector3.ZERO,6)
		k.lit.tube([Y*.37,X*side*.103+Y*.56,X*side*.275+Y*.67],[.021,.016,.009],MILK,5)
		k.lit.ell(X*side*.275+Y*.67,Vector3.ONE*.033,AMBER,Vector3.ZERO,5)
		k.lit.tube([-Y*.26,X*side*.092-Y*.51,X*side*.235-Y*.68-Z*.11],[.048,.032,.008],MINT,5)

func _wing(k: Kit,side: int) -> void:
	# Ribbed crescent sails, cambered along two spars. Inlaid ocelli follow
	# the outer spar; the trailing edge scallops between the ribs.
	for j: int in 14:
		var a := float(j)/14
		var b := float(j+1)/14
		var outer := Color("3976c8").lerp(VIOLET,a)
		var shade := MINT.lerp(Color("6957bc"),a)
		var rim := _point(a,side,1.0)
		var tip := _point(b,side,1.0)
		var u := _point(a,side,.48)
		var v := _point(b,side,.48)
		var p := _point(a,side,0)
		var q := _point(b,side,0)
		k.lit.quad(p,q,v,u,outer.lightened(.065*(j%2)))
		k.lit.quad(u,v,tip,rim,shade.lightened(.105*(j%2)))
		k.lit.quad(rim,tip,tip-Y*.047,rim-Y*.047,MILK)
		k.lit.quad(p,q,q+Y*.035,p+Y*.035,INDIGO)
		if j%2==0:
			k.lit.tri(p+Z*.01,p+Y*.043+Z*.01,u+Z*.019,INDIGO)
			k.lit.tri(u+Z*.019,u+Y*.021+Z*.019,rim+Z*.008,ICE)
	var spot := _point(.59,side,.61)+Z*.042
	k.lit.ell(spot,Vector3(.176,.189,.046),SHALE,Vector3.ZERO,10)
	k.lit.ell(spot+Z*.031,Vector3(.122,.135,.038),AMBER,Vector3.ZERO,9)
	k.lit.ell(spot+Z*.062,Vector3(.067,.084,.023),INDIGO,Vector3.ZERO,7)
	k.lit.ell(spot+Vector3(side*.048,.039,.083),Vector3.ONE*.03,MILK,Vector3.ZERO,5)

static func _point(t: float,side: int,f: float) -> Vector3:
	var height := .704*t*t+.046+sin(PI*t)*lerpf(-.624+.043*cos(14*PI*t),.489,f)
	return Vector3(side*(.048+1.27*t),height,.136*sin(PI*t)*sin(PI*f)-.216*t*t)
