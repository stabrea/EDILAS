extends Node3D
## The cutaway reveals the well shaft during use. The household bucket,
## washstand, rope and fluid are each posed only while they are visible.
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const Props = preload("res://pilgrimage3d/props.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const Swimming = preload("res://journey/swimming.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const UP := Vector3.UP
const OAK := Color("#945531")
const WALNUT := Color("#523022")
const BRASS := Color("#e4a449")
const WHEAT := Color("#ffdb8d")
const IRON := Color("#36424b")
const BLUE := Color("#1d5480")
const SKY := Color("#88c9d8")
const CYAN := Color("#2aa8bf")
const FOAM := Color("#e2fffa")
const CLOTH := Color("#ffdfb5")
const DURATION := 1.68
const LEFT_GRIP := Vector3(.15,.171,0)
const RIGHT_GRIP := Vector3(-.148,.05,0)
var focus := Vector2.ZERO
var active := false
var at_well := false
var _head: MeshInstance3D
var _reel: MeshInstance3D
var _line: MeshInstance3D
var _bucket: MeshInstance3D
var _contents: MeshInstance3D
var _stand: MeshInstance3D
var _bowl: MeshInstance3D
var _rag: MeshInstance3D
var _spray := ImmediateMesh.new()
var _glint := StandardMaterial3D.new()
var _flow: MeshInstance3D
var _motion := ""
var _time := 0.0
var _owner := -1
var _elapsed := 0.0
var _unfolded := false

func _init() -> void:
	name = "Waterworks"
	hide()

func _piece(label: String,m: Batch) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = m.bake(true)[0]
	add_child(part)
	return part

func _build() -> void:
	_glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glint.vertex_color_use_as_albedo = true
	_glint.vertex_color_is_srgb = true
	_glint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flow = MeshInstance3D.new()
	_flow.mesh = _spray
	_flow.name = "Brook"
	_flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flow)
	var m := Batch.new()
	# Open stonework and brass tenons match the exterior prop.
	for level: int in 3:
		Props._ring(m,.09+.176*level,.506,.17,.199,12,PI/12 if level==1 else 0.)
	m.tube(UP*.015,UP*.207,.417,.417,Color("#143d4e"),16)
	m.tube(UP*.21,UP*.213,.4,.4,CYAN,16)
	for side: int in [-1,1]:
		var point := Vector3(side*.505,0,0)
		m.box(point+UP*.97,Vector3(.116,1.07,.128),OAK)
		for level: float in [.57,1.09,1.41]:
			m.box(point+UP*level,Vector3(.145,.064,.152),IRON)
			m.pot(point+UP*level+Vector3.BACK*.078,Vector3.ONE*.022,BRASS,5)
		m.box(point+UP*1.53,Vector3(.15,.092,.55),WALNUT)
		m.pot(point+UP*1.61,Vector3.ONE*.067,BRASS,7)
	_head = _piece("OpenShaft",m)
	m = Batch.new()
	m.tube(Vector3(-.62,0,0),Vector3(.728,0,0),.047,.047,WALNUT,8)
	for i: int in 8:
		var p := Vector3(i*.03-.124,0,0)
		m.tube(p,p+Vector3.RIGHT*.029,.075,.075,BRASS,8)
	m.tube(Vector3(.71,0,0),Vector3(.71,-.19,0),.027,.027,IRON,7)
	m.tube(Vector3(.696,-.19,0),Vector3(.89,-.19,0),.039,.038,BRASS,8)
	_reel = _piece("WindingDrum",m)
	m = Batch.new()
	m.tube(Vector3.ZERO,Vector3.DOWN,.014,.014,WHEAT,6)
	_line = _piece("Hemp",m)
	m = Batch.new()
	for i: int in 10:
		var a := TAU*i/10.0
		var p := Vector3(sin(a),0,cos(a))*.14
		m.box(p+UP*.119,Vector3(.088,.231,.018),OAK.lightened(float(i%3)*.085),Vector3(0,a,0))
		for h in [.035,.196]:
			m.box(p*1.062+UP*h,Vector3(.097,.033,.019),BRASS,Vector3(0,a,0))
	m.tube(Vector3.ZERO,UP*.022,.138,.138,WALNUT,10)
	var prev := Vector3(.154,.205,0)
	for i: int in range(1,9):
		var p := Vector3(.154*cos(PI*i/8),.205+.152*sin(PI*i/8),0)
		m.tube(prev,p,.012,.012,IRON,5)
		prev = p
	_bucket = _piece("Pail",m)
	m = Batch.new()
	m.tube(Vector3.ZERO,UP*.008,.133,.133,SKY,10)
	_contents = _piece("PailWater",m)
	_contents.reparent(_bucket,false)
	_build_stand()

func _build_stand() -> void:
	var m := Batch.new()
	for x in [-.395,.395]:
		for z in [-.24,.24]:
			m.tube(Vector3(x,0,z),Vector3(x,.562,z),.039,.051,WALNUT,7)
			m.tube(Vector3(x,.08,z),Vector3(x,.119,z),.046,.047,BRASS,7)
	for i: int in 4:
		m.box(Vector3(0,.525,(i-1.5)*.159),Vector3(.977,.072,.157),OAK.lightened(.045*i))
	m.box(Vector3(0,.447,.245),Vector3(.82,.096,.053),WALNUT)
	m.box(Vector3(0,.449,.276),Vector3(.715,.016,.009),WHEAT)
	m.box(Vector3(0,.233,0),Vector3(.88,.042,.51),OAK)
	for i: int in 2:
		m.box(Vector3(.16,.28+.069*i,0),Vector3(.369,.068,.24),SKY if i else CLOTH)
	for i: int in 16:
		var a := TAU*i/16.0
		var p := Vector3(sin(a),0,cos(a))
		m.box(p*.226+UP*.66,Vector3(.097,.201,.024),BLUE if i%2 else Color("#276f9a"),Vector3(.35,a,0))
		m.box(p*.259+UP*.748,Vector3(.106,.026,.029),WHEAT,Vector3(0,a,0))
		m.box(p*.246+UP*.683,Vector3(.037,.047,.009),SKY,Vector3(.35,a,PI*.25))
	m.tube(UP*.566,UP*.598,.18,.20,BLUE,16)
	m.tube(Vector3(.36,.56,-.19),Vector3(.36,.697,-.19),.069,.055,Color("#559876"),8)
	m.tube(Vector3(.36,.697,-.19),Vector3(.36,.724,-.19),.035,.036,BRASS,7)
	_stand = _piece("Basin",m)
	m = Batch.new()
	m.tube(Vector3.ZERO,UP*.006,.234,.234,CYAN,16)
	_bowl = _piece("BasinWater",m)
	m = Batch.new()
	for i: int in 3:
		m.box(UP*(.018*i),Vector3(.155,.019,.216),CLOTH.darkened(.05*i),Vector3(0,.075*i,0))
	m.box(Vector3(0,.036,.073),Vector3(.157,.021,.023),BLUE)
	_rag = _piece("Cloth",m)

var _steering := Vector2.DOWN
var _still := false
var _carry := false
var _use := 1.0

func pose(hero: Node3D,s: State) -> void:
	if not visible or not _head: return
	if _carry:
		var palm: Vector3 = hero._hands[1].global_transform*Vector3(0,-.076,0)
		_bucket.global_position = palm-UP*.357
	elif active and not at_well:
		hero.rotation.y = atan2(_steering.x,_steering.y)
		hero._weapon.hide()
		if _motion=="wash" and _use<1.0:
			var reach := smoothstep(.09,.34,_use)*(1.0-smoothstep(.70,.95,_use))
			var face: Vector3 = hero._head.transform*Vector3(.055,.038*cos(_use*32.0)-.018,.189)
			var pos := Vector3(.24,.09,.32).lerp(face,reach)
			var orientation := Basis(Vector3.RIGHT,-.88)
			var offset: Vector3 = hero._reach_food(1,pos,orientation,1.0)
			_rag.global_position = hero._body.global_transform*(pos+offset)
			_rag.rotation = Vector3(1.25,0,0)
		if _bucket.visible:
			# The lower hand supports the base while the other tips the rim.
			var local: Transform3D = hero._body.global_transform.affine_inverse()*_bucket.global_transform
			hero._reach_food(1,local*LEFT_GRIP,Basis(Vector3.RIGHT,-.88),1.0)
			hero._reach_food(0,local*RIGHT_GRIP,Basis(Vector3.RIGHT,-.51),1.0)

static func _can_carry(s: State) -> bool:
	if not s.flags.has(Water.LEDGER) or Water.stage(s)!=Water.CARRY: return false
	if s.mode not in ["room","field"] or s.hp<=0.0 or s.has_meta(&"timber_action"): return false
	if s.battle.get("aggro",false) or s.battle.get("guard",false): return false
	if s.battle.get("roll",0.0)>0.0 or s.battle.get("swing",0.0)>0.0: return false
	return Nutrition.eat_phase(s)<0 and not Swimming.active(s)

func sync(s: State,world: RefCounted,route: String,dt: float,reduced: bool) -> void:
	var was_active := active
	var was_well := at_well
	active = Water.active(s,route)
	at_well = active and route=="water:well"
	if _owner!=s.get_instance_id() or not active or not was_active or was_well!=at_well:
		_owner = s.get_instance_id()
		_motion = ""
		_elapsed = DURATION
	if s.has_meta(Water.EVENT):
		var event: Dictionary = s.get_meta(Water.EVENT)
		s.remove_meta(Water.EVENT)
		if active and event.mode==s.mode and event.place==s.place:
			_motion = event.action
			_elapsed = 0.0
	_still = reduced
	_carry = not active and route.is_empty() and _can_carry(s)
	visible = active or _carry
	if not visible: return
	if not _head: _build()
	_elapsed = DURATION if reduced else minf(DURATION,_elapsed+clampf(dt,0.0,.1))
	_time = 0.0 if reduced else _time+clampf(dt,0.0,.1)
	_use = _elapsed/DURATION
	_spray.clear_surfaces()
	_unfolded = false
	for node: MeshInstance3D in [_head,_reel,_line]:
		node.visible = at_well
	for node: MeshInstance3D in [_stand,_rag]:
		node.visible = active and not at_well
	_bowl.hide()
	_bucket.show()
	_contents.show()
	_bucket.rotation = Vector3.ZERO
	_bucket.scale = Vector3.ONE
	_contents.position.y = .211
	if _carry:
		position = _point(s.pos,0.0)
		rotation.y = 0
		_bucket.scale = Vector3.ONE*.83
		_bucket.position = Vector3(.28,.46,.1)
		return
	if at_well:
		focus = Vector2(world.lookup("well").p)
		position = _point(focus,0)
		rotation.y = 0
		_draw(Water.stage(s))
	else:
		_placement(s)
		_washstand(Water.stage(s))
	if _unfolded: _spray.surface_end()

static func _point(p: Vector2,y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func _placement(s: State) -> void:
	# In front of the pilgrim, on a walkable patch beside the bed or hearth.
	# Favor a diagonal that keeps both silhouettes visible from above.
	_steering = Vector2(-.707,.707)
	for offset: Vector2 in [Vector2(-1,1),Vector2(1,-1),Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2(1,1),Vector2.UP]:
		var u := offset.normalized()
		var clear := true
		for sample: float in [-.4,0.,.4]:
			var pos := s.pos+u*.785+u.orthogonal()*sample
			if s.blocked(Vector2i(pos.round())):
				clear = false
				break
		if clear:
			_steering = u
			break
	var basin := s.pos+_steering*.785
	position = _point(basin,0)
	focus = basin.lerp(s.pos,.38)
	rotation.y = atan2(_steering.x,_steering.y)

func _draw(step: int) -> void:
	var moving := _motion=="draw" and _use<1.0
	var lift := smoothstep(.30,.84,_use)
	var y := .54
	if moving:
		y = .54-.431*smoothstep(0,.23,_use)+.652*lift
	elif step==Water.CARRY:
		y = .761
	_reel.position = Vector3(0,1.258,0)
	_reel.rotation.x = 3.9*(y-.54)/.29
	_bucket.position = Vector3(0,y,.068)
	_line.position = Vector3(0,1.258,.068)
	_line.scale.y = 1.258-y-.357
	_contents.visible = step==Water.CARRY and (not moving or _use>.265)
	if moving and _use>.4 and _use<.88:
		for i: int in 6:
			var f := fposmod(float(i)*.181+_time*2.6,1.)
			_drop(Vector3(.12*cos(i*1.7),lerpf(y,.25,f*f),.068+.116*sin(i*1.7)),.014)
	if not _still:
		_ring(Vector3(0,.219,0),.30+.06*sin(_time*2.3),.008)

func _washstand(step: int) -> void:
	var pour := _motion=="pour" and _use<1.0
	var scrub := _motion=="wash" and _use<1.0
	var lifting := smoothstep(0,.25,_use)*(1.0-smoothstep(.77,1.,_use))
	var tilt := smoothstep(.16,.36,_use)*(1.0-smoothstep(.635,.87,_use))
	var amount := smoothstep(.27,.76,_use)
	_bucket.visible = pour or step==Water.CARRY
	_bucket.position = Vector3(.085,.958,-.426)
	if pour:
		_bucket.position += Vector3(-.085,.252,.018)*lifting
		_bucket.rotation.x = 1.58*tilt
		_contents.visible = amount<.92
		_contents.position.y = .211-.135*amount
	var full := float(step==Water.BASIN)
	if pour: full = amount
	if scrub: full = 1.0-smoothstep(.02,.83,_use)
	_bowl.visible = full>.02
	_bowl.position.y = .602+.115*full
	_bowl.scale = Vector3.ONE*(.82+.18*full)
	_rag.rotation = Vector3.ZERO
	_rag.position = Vector3(-.363,.584,-.063)
	if _still: return
	if pour and _use>.26 and _use<.76:
		var start := _bucket.transform*Vector3(0,.224,.136)
		var end := _bowl.position+Vector3(0,.009,-.017)
		var width := .02*minf(smoothstep(.26,.33,_use),1.-smoothstep(.7,.76,_use))
		var last := start
		for i: int in range(1,10):
			var t := i/9.
			var p := start.lerp(end,t)
			p.y += (.95*t*(1.-t))*(start.y-end.y)
			_trace(last,p,Vector3.RIGHT*width*(1.-.24*t),CYAN)
			_trace(last,p,Vector3.BACK*width*.57,FOAM)
			last = p
		for i: int in 9:
			var f := fposmod(_time*3.+i*.144,1.)
			_drop(end+Vector3(cos(i*1.75)*.20*f,.56*f*(1.-f),sin(i*1.75)*.16*f),.013)
	if full>.06:
		_ring(_bowl.position+UP*.009,.127+.038*sin(_time*5.),.008)
	if scrub:
		for i: int in 10:
			var f := fposmod(_time*1.65+i*.077,1.)
			var p := Vector3(.126*cos(i*2.4),1.5-.68*f*f,-.467+.14*f)
			if _use>.29 and _use<.75: _drop(p,.012)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	if not _unfolded:
		_spray.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_glint)
		_unfolded = true
	_spray.surface_set_color(col)
	for p: Vector3 in [a,b,c,a,c,d]:
		_spray.surface_add_vertex(p)

func _trace(a: Vector3,b: Vector3,side: Vector3,c: Color) -> void:
	_quad(a-side,a+side,b+side,b-side,c)

func _drop(center: Vector3,radius: float) -> void:
	for dir: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
		_quad(center+UP*radius*1.4,center+dir*radius,center-UP*radius*1.4,center-dir*radius,FOAM)

func _ring(center: Vector3,radius: float,width: float) -> void:
	for i: int in 16:
		var a := Vector3.RIGHT.rotated(UP,TAU*i/16.)
		var b := Vector3.RIGHT.rotated(UP,TAU*(i+1)/16.)
		_quad(center+a*radius,center+b*radius,center+b*(radius+width),center+a*(radius+width),SKY)
