extends Node3D
## The cutaway reveals the well shaft during use. The household bucket,
## washstand, rope and fluid are each posed only while they are visible.
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const Props = preload("res://pilgrimage3d/props.gd")
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const Swimming = preload("res://journey/swimming.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Stable = preload("res://community/stable.gd")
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
var _cover: MeshInstance3D
var _stowed:=false
var _strap:=0.
var _strap_step:=1.
var _pendulum:=Vector2.ZERO
var _swing_speed:=Vector2.ZERO
var _last_foot:=Vector2.INF
var _last_velocity:=Vector2.ZERO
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
	m=Batch.new()
	m.tube(UP*.232,UP*.246,.149,.145,WALNUT,12)
	m.tube(UP*.233,UP*.239,.153,.151,BRASS,12)
	for x:float in [-.064,.064]:
		m.box(Vector3(x,.247,0),Vector3(.015,.007,.24),IRON)
	m.box(Vector3(0,.251,0),Vector3(.082,.014,.036),BRASS)
	_cover=_piece("TravelLid",m)
	_cover.reparent(_bucket,false)
	_build_stand()
	_build_hoist()

func _build_stand() -> void:
	var m := Batch.new()
	for x in [-.268,.268]:
		for z in [-.24,.24]:
			m.tube(Vector3(x,0,z),Vector3(x,.562,z),.039,.051,WALNUT,7)
			m.tube(Vector3(x,.08,z),Vector3(x,.119,z),.046,.047,BRASS,7)
	for i: int in 4:
		m.box(Vector3(0,.525,(i-1.5)*.159),Vector3(.65,.072,.157),OAK.lightened(.045*i))
	m.box(Vector3(0,.447,.245),Vector3(.54,.096,.053),WALNUT)
	m.box(Vector3(0,.449,.276),Vector3(.49,.016,.009),WHEAT)
	m.box(Vector3(0,.233,0),Vector3(.6,.042,.51),OAK)
	for i: int in 2:
		m.box(Vector3(-.152,.288+.069*i,0),Vector3(.21,.068,.23),SKY if i else CLOTH)
	for i: int in 16:
		var a := TAU*i/16.0
		var p := Vector3(sin(a),0,cos(a))
		m.box(p*.226+UP*.66,Vector3(.097,.201,.024),BLUE if i%2 else Color("#276f9a"),Vector3(.35,a,0))
		m.box(p*.259+UP*.748,Vector3(.106,.026,.029),WHEAT,Vector3(0,a,0))
		m.box(p*.246+UP*.683,Vector3(.037,.047,.009),SKY,Vector3(.35,a,PI*.25))
	m.tube(UP*.566,UP*.598,.18,.20,BLUE,16)
	m.tube(Vector3(.252,.56,-.237),Vector3(.252,.697,-.237),.069,.055,Color("#559876"),8)
	m.tube(Vector3(.252,.697,-.237),Vector3(.252,.724,-.237),.035,.036,BRASS,7)
	_stand = _piece("Basin",m)
	m = Batch.new()
	m.tube(Vector3.ZERO,UP*.006,.234,.234,CYAN,16)
	_bowl = _piece("BasinWater",m)
	m = Batch.new()
	for i: int in 3:
		m.box(UP*(.018*i),Vector3(.155,.019,.216),CLOTH.darkened(.05*i),Vector3(0,.075*i,0))
	m.box(Vector3(0,.036,.073),Vector3(.157,.021,.023),BLUE)
	_rag = _piece("Cloth",m)

var _still := false
var _carry := false
var _use := 1.0
var _level := 0.0
var _start_level := 0.0
var _arrival := 0.0
var _handoff := 0.0
var _take_from := Vector3.ZERO
var _take_pose := Transform3D.IDENTITY
var _entry := 1.0
const STAND := Water.STAND
const STANCE := Water.STANCE
const FOLDED := Vector3(-.19,.404,-.046)

# Keep the basin in the furnished house in walking view. The wash closeup
# owns animated copies with exactly the same local transforms and meshes.
# The shell owns these three instances, including streaming and occlusion.
func sync_home(s:State,room:Node3D)->void:
	if not _head:_build()
	var fixture:=room.get_node_or_null("BlueWashstand") as Node3D
	if not fixture:
		fixture=Node3D.new()
		fixture.name="BlueWashstand"
		room.add_child(fixture)
		fixture.position=_point(STAND,0.)
		fixture.rotation.y=PI
		for part:MeshInstance3D in [_stand,_bowl,_rag]:
			var mesh:=MeshInstance3D.new()
			mesh.name=part.name
			mesh.mesh=part.mesh
			fixture.add_child(mesh)
		fixture.get_node("Cloth").position=FOLDED
	fixture.visible=not (active and not at_well)
	if fixture.visible:
		_surface(fixture.get_node("BasinWater"),float(Water.amount(s))/Water.CAPACITY if Water.stage(s)==Water.BASIN else 0.)

static func _surface(water:MeshInstance3D,full:float)->void:
	water.visible=full>.02
	water.position.y=.602+.115*full
	water.scale=Vector3.ONE*(.82+.18*full)

func _feet(hero:Node3D,distance:float,progress:float)->void:
	if distance<.05 or progress>=1.:return
	var swing:=sin(progress*PI)
	var phase:=TAU*progress*ceilf(distance/1.15)
	for i in 2:
		var signum:=1. if i==0 else -1.
		hero._stance(i,.22*signum*sin(phase)*swing,.083*maxf(0.,cos(phase)*signum)*swing,0.,-signum)

# Menus pause the game. Only the visual rig takes these last steps. The
# simulation remains in the original cell, including on interrupted use.
func _approach(hero:Node3D,target:Transform3D)->void:
	var entry:Transform3D=hero.global_transform
	var distance:=entry.origin.distance_to(target.origin)
	var duration:=clampf(.17+distance*.29,.18,.96)
	_entry=1.0 if _still else smoothstep(0.,duration,_arrival)
	if _motion in ["draw","ward","pour","wash","sip"]:
		# An action can be chosen while walking up to the prop.
		_entry=maxf(_entry,smoothstep(0.,.19 if at_well else .34,_use))
	hero.global_transform=entry.interpolate_with(target,_entry)
	_feet(hero,distance,_entry)

func _carry_pail(hero:Node3D)->void:
	# Hold the weight beside the thigh. A walking elbow can still swing a
	# little, without pitching a full bucket through the knees at a sprint.
	hero._weapon.hide()
	hero._reach_food(1,Vector3(.375,-.115,.085),Basis(Vector3.RIGHT,-.18),.83)
	if _handoff>0.:
		var transfer:=smoothstep(0.,1.,1.-_handoff)
		var exit_pose:Transform3D=hero.global_transform
		hero.global_transform=_take_pose.interpolate_with(exit_pose,smoothstep(.24,1.,transfer))
		# Lean over the rim to unhook the bail before stepping away.
		var lean:=1.-smoothstep(.10,.6,transfer)
		hero._root.position=hero._root.position.lerp(Vector3(0,.842,.10),lean)
		hero._body.rotation=hero._body.rotation.lerp(Vector3(.755,0.,0.),lean)
		hero._head.rotation.x=lerpf(hero._head.rotation.x,-.28,lean)
		var body:Transform3D=hero._body.global_transform
		var natural:Vector3=hero._hands[1].global_transform*HANDLE
		var goal:=_take_from.lerp(natural,transfer)
		goal.y+=sin(PI*transfer)*.13
		hero._reach_food(1,body.affine_inverse()*goal,Basis(Vector3.RIGHT,-1.25),1.-smoothstep(.7,1.,transfer))
		_feet(hero,_take_pose.origin.distance_to(exit_pose.origin),transfer)
	var palm:Vector3=hero._hands[1].global_transform*HANDLE
	var tilt:=Basis.IDENTITY
	if _pendulum.length_squared()>.0000001:
		tilt=Basis(Vector3(_pendulum.y,0,-_pendulum.x).normalized(),_pendulum.length())
	var pivot:=palm.lerp(_hip(hero),smoothstep(0.,1.,_strap))
	# The iron bail runs across the soldier's fingers while the water stays
	# horizontal. Rotating around the bail rather than the foot of the pail
	# keeps metal and fingers touching across changes of direction.
	_bucket.global_transform=Transform3D(tilt*hero.global_basis*Basis(UP,PI*.5),pivot-tilt*UP*.357)
	_contents.global_basis=Basis.IDENTITY

func _hip(hero:Node3D)->Vector3:
	var belt:Vector3=hero._root.global_position+hero.global_basis*Vector3(.29,.019,-.223)
	belt.y=maxf(belt.y,hero.global_position.y+.407)
	return belt

func _swing(s:State,dt:float)->void:
	# A doorway changes local origins. Never treat that as acceleration.
	var step:=s.pos-_last_foot
	_last_foot=s.pos
	if _still or _handoff>0. or _strap>0. or not step.is_finite() or step.length_squared()>1.:
		_pendulum=Vector2.ZERO
		_swing_speed=Vector2.ZERO
		_last_velocity=Vector2.ZERO
		return
	if dt<=.0001:return
	var velocity:=(step/dt).limit_length(6.)
	_swing_speed+=(velocity-_last_velocity)*.35
	_last_velocity=velocity
	# Small-angle damped pendulum with a 23 cm effective drop. The full
	# pail is constrained so the free surface cannot pass through the rim.
	var n:=ceili(dt*120.)
	var h:=dt/n
	for i in n:
		_swing_speed-=(_pendulum*(9.81/.23)+_swing_speed*6.)*h
		_pendulum=(_pendulum+_swing_speed*h).limit_length(.085 if _level>=1. else .155)

func pose(hero: Node3D,s: State) -> void:
	# sync() precedes the current frame's weapon pose. Resolve explicit
	# Draw here as well as combat and riding, before touching either arm.
	if _carry and hero._threat:
		_carry=false
		_stowed=true
		_handoff=0.
		_last_foot=Vector2.INF
	if _carry or _stowed:
		_strap=move_toward(_strap,1. if _stowed else 0.,_strap_step)
		_cover.visible=_stowed or _strap>.5
	_hands(hero,visible and (_carry or at_well or (active and _bucket.visible)))
	if not visible or not _head: return
	if at_well:
		_haul(hero)
		_take_pose=hero.global_transform
	elif _carry:
		_carry_pail(hero)
	elif _stowed:
		# The sealed pail rides behind the belt. Do not commandeer either
		# hand while the player blocks, eats or uses both hands on a tool.
		var carry:Vector3=hero.global_transform*Vector3(.375,.80,.085)
		var pivot:=carry.lerp(_hip(hero),smoothstep(0.,1.,_strap))
		_bucket.global_transform=Transform3D(hero.global_basis*Basis(UP,PI*.5),pivot-UP*.357)
	elif active and not at_well:
		_approach(hero,Transform3D(Basis(UP,PI),_point(STANCE,0.)))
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
			# Settle the handle into both palms before the pour.
			if _entry<1.:
				var start:Vector3=hero._hands[1].global_transform*HANDLE-UP*.357
				_bucket.global_position=start.lerp(_bucket.global_position,_entry)
			# The lower hand supports the base while the other tips the rim.
			var local: Transform3D = hero._body.global_transform.affine_inverse()*_bucket.global_transform
			hero._reach_food(1,local*LEFT_GRIP,Basis(Vector3.RIGHT,-.88),_entry)
			hero._reach_food(0,local*RIGHT_GRIP,Basis(Vector3.RIGHT,-.51),_entry)

static func _can_carry(s: State) -> bool:
	if not s.flags.has(Water.LEDGER) or Water.stage(s)!=Water.CARRY: return false
	if s.mode not in ["room","field"] or s.hp<=0.0 or s.has_meta(&"timber_action"): return false
	if Stable.pace(s)>1.:return false
	if s.battle.get("aggro",false) or s.battle.get("guard",false): return false
	if s.battle.get("roll",0.0)>0.0 or s.battle.get("swing",0.0)>0.0: return false
	return Nutrition.eat_phase(s)<0 and not Swimming.active(s)

func sync(s: State,world: RefCounted,route: String,dt: float,reduced: bool) -> void:
	var was_active := active
	var was_well := at_well
	active = Water.active(s,route)
	at_well = active and route in ["water:well","story:water"]
	var new_owner:=_owner!=s.get_instance_id()
	var delta:=clampf(dt,0.0,.1)
	_level=float(Water.amount(s))/Water.CAPACITY
	if new_owner or not active or not was_active or was_well!=at_well:_arrival=0.
	_arrival+=delta
	if new_owner or not active or not was_active or was_well!=at_well or route!=_route:
		_owner = s.get_instance_id()
		_motion = "ward" if at_well and route=="story:water" else ""
		_duration = 3.1 if _motion=="ward" else DURATION
		_elapsed = 0.0 if _motion=="ward" else _duration
		_route = route
	if s.has_meta(Water.EVENT):
		var event: Dictionary = s.get_meta(Water.EVENT)
		s.remove_meta(Water.EVENT)
		if active and event.mode==s.mode and event.place==s.place:
			_start_level=float(event.get("before",0))/Water.CAPACITY
			_motion = event.action
			_duration = 2.4 if _motion=="sip" else DURATION
			_elapsed = 0.0
	_still = reduced
	var was_held:=_carry or _stowed
	_carry = not active and route.is_empty() and _can_carry(s)
	_stowed = not active and not _carry and s.hp>0. and s.mode in ["field","room","dungeon","shadow_field"] and Water.stage(s)==Water.CARRY
	_strap_step=1. if reduced or new_owner or not was_held else delta/.18
	if new_owner or not _carry:_last_foot=Vector2.INF
	if not _carry or reduced or new_owner or s.mode!="field":
		_handoff=0.
	elif was_well and visible and _bucket and _bucket.visible:
		_handoff=1.
		_take_from=_bucket.global_position+UP*.357
	else:
		_handoff=maxf(0.,_handoff-delta/.72)
	visible = active or _carry or _stowed
	if not visible: return
	if not _head: _build()
	_elapsed = _duration if reduced else minf(_duration,_elapsed+clampf(dt,0.0,.1))
	_time = 0.0 if reduced else _time+clampf(dt,0.0,.1)
	_use = _elapsed/_duration
	_spray.clear_surfaces()
	_unfolded = false
	_ladle.visible=at_well and _motion=="sip" and _use<1.0
	for node: MeshInstance3D in [_head,_reel,_line,_return,_knot]:
		node.visible = at_well
	for node: MeshInstance3D in [_stand,_rag]:
		node.visible = active and not at_well
	_bowl.hide()
	_bucket.show()
	_contents.show()
	_contents.rotation=Vector3.ZERO
	_cover.hide()
	_bucket.rotation = Vector3.ZERO
	_bucket.scale = Vector3.ONE
	_contents.position.y = .022+.189*_level
	if _carry or _stowed:
		_swing(s,delta)
		position = _point(s.pos,0.0)
		rotation.y = 0
		_bucket.scale = Vector3.ONE
		_bucket.position = Vector3(.28,.46,.1)
		return
	if at_well:
		focus = Vector2(world.lookup("well").p)
		position = _point(focus,0)
		var approach:=focus.direction_to(s.pos)
		var distance:=maxf(0.,s.pos.distance_to(focus)-.975)
		if not reduced:focus+=approach*.55*distance*(1.-smoothstep(0.,.48,_arrival))
		rotation.y = atan2(approach.x,approach.y)
		_draw(Water.CARRY if _motion=="ward" else Water.stage(s))
	else:
		_placement(s)
		_washstand(Water.stage(s))
	if _unfolded: _spray.surface_end()

static func _point(p: Vector2,y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func _placement(_s: State) -> void:
	# Both household menu entries lead to the same blue basin beside the
	# hearth. Its location no longer follows the player's position or gaze.
	position = _point(STAND,0.)
	focus = STAND.lerp(STANCE,.38)
	rotation.y = PI

func _draw(step: int) -> void:
	var moving := _motion in ["draw","ward"] and _use<1.0
	var lift := .5*(smoothstep(.298,.55,_use)+smoothstep(.568,.838,_use))
	var y := .54
	if moving:
		y = .54-.431*smoothstep(.04,.26,_use)+.652*lift
	elif step==Water.CARRY:
		y = .761
	_reel.position = Vector3(0,1.258,0)
	_reel.rotation.x = (y-.54)/.075
	_knot.position = Vector3(0,1.398-(y-.109),HAUL_Z)
	_bucket.position = Vector3(0,y,.068)
	_line.position = Vector3(0,1.258,.068)
	_line.scale.y = 1.258-y-.357
	var fraction:=1. if _motion=="ward" else _level
	if _motion=="sip": fraction=lerpf(_start_level,_level,smoothstep(.12,.24,_use))
	if moving:fraction*=smoothstep(.21,.31,_use)
	_contents.visible = step==Water.CARRY and fraction>.001
	_contents.position.y=.022+.189*fraction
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
		_contents.visible = amount<.999
		_contents.position.y = .022+.189*_start_level*(1.-amount)
	var full := _level if step==Water.BASIN else 0.
	if pour: full = _start_level*amount
	if scrub: full = _start_level*(1.-smoothstep(.02,.83,_use))
	_surface(_bowl,full)
	_rag.rotation = Vector3.ZERO
	_rag.position = FOLDED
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

# A fixed return wheel redirects the loaded line onto the near side of
# the shaft. The two hands take alternating bites on this vertical run.
const HAUL_Z := .594
const HANDLE := Vector3(0,-.076,0)
const LADLE_HANDLE := Vector3(.137,.072,.289)
const LADLE_LIP := Vector3(0,.05,.067)
var _return:MeshInstance3D
var _knot:MeshInstance3D
var _ladle:MeshInstance3D
var _swallow:MeshInstance3D
var _route := ""
var _duration := DURATION
var _palm_id := 0
var _open_left: Mesh
var _closed_left: Mesh
var _closed_right: Mesh
var _open_right: Mesh

func _build_hoist()->void:
	var m:=Batch.new()
	for side:int in [-1,1]:
		# Bronze guy wires from the posts support a pulley clear of the shaft.
		m.tube(Vector3(.505*side,1.47,0),Vector3(.066*side,1.46,.52),.019,.019,WALNUT,7)
		m.tube(Vector3(.505*side,1.12,0),Vector3(.066*side,1.46,.52),.014,.014,BRASS,6)
		m.tube(Vector3(.036*side,1.46,.52),Vector3(.047*side,1.46,.52),.084,.084,IRON,12)
	m.tube(Vector3(-.083,1.46,.52),Vector3(.083,1.46,.52),.026,.026,BRASS,9)
	m.tube(Vector3(-.036,1.46,.52),Vector3(.036,1.46,.52),.068,.068,OAK,12)
	m.tube(Vector3(0,1.324,-.043),Vector3(0,1.534,.505),.014,.014,WHEAT,7)
	var previous:=Vector3(0,1.534,.505)
	for i in range(1,7):
		var a:=i*PI/12.0
		var next:=Vector3(0,1.46+.074*cos(a),.52+.074*sin(a))
		m.tube(previous,next,.014,.014,WHEAT,7)
		previous=next
	m.tube(previous,Vector3(0,.525,HAUL_Z),.014,.014,WHEAT,8)
	m.tube(Vector3(0,.525,HAUL_Z),Vector3(.15,.045,.69),.014,.014,WHEAT,8)
	# The coil on the paving receives the slack as the pail comes up.
	previous=Vector3(.15,.045,.69)
	for i in range(1,38):
		var a:=i*TAU/12.0
		var v:=Vector3(.256-cos(a)*.106,.045+.0009*i,.69+.078*sin(a))
		m.tube(previous,v,.014,.014,WHEAT,5)
		previous=v
	_return=_piece("ReturnLine",m)
	m=Batch.new()
	for y:float in [-.011,0.0,.011]:
		m.tube(UP*y,UP*(y+.011),.019,.019,BRASS,8)
	_knot=_piece("Splice",m)
	m=Batch.new()
	m.tube(-UP*.044,-UP*.032,.048,.052,WALNUT,12)
	for i in 14:
		var a:=i*TAU/14.0
		var v:=Vector3(sin(a),0,cos(a))
		m.box(.06*v+UP*.006,Vector3(.029,.091,.01),OAK.lightened(.08*(i%3)),Vector3(0,a,0))
		m.box(.061*v+UP*.041,Vector3(.031,.013,.013),BRASS,Vector3(0,a,0))
	m.tube(Vector3(.049,.009,.021),LADLE_HANDLE,.017,.014,WALNUT,7)
	m.tube(LADLE_HANDLE-Vector3(.008,.008,.044),LADLE_HANDLE+Vector3(.009,.009,.047),.019,.019,BRASS,8)
	_ladle=_piece("DrinkingLadle",m)
	m=Batch.new()
	m.tube(Vector3.ZERO,UP*.005,.055,.055,SKY,12)
	_swallow=_piece("FreshWater",m)
	_swallow.reparent(_ladle,false)

static func _mirror(mesh:Mesh)->Mesh:
	var data:=mesh.surface_get_arrays(0)
	for channel:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
		var coords:PackedVector3Array=data[channel]
		for i in coords.size():coords[i].x=-coords[i].x
		data[channel]=coords
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var tmp:=indices[i]
		indices[i]=indices[i+1]
		indices[i+1]=tmp
	data[Mesh.ARRAY_INDEX]=indices
	var out:=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	out.surface_set_material(0,mesh.surface_get_material(0))
	return out

func _hands(hero:Node3D,engaged:bool)->void:
	var id:int=hero._hands[0].get_instance_id()
	if id!=_palm_id:
		if not engaged:return
		_palm_id=id
		_open_left=hero._hands[1].mesh
		_closed_right=hero._hands[0].mesh
		_closed_left=_mirror(_closed_right)
		_open_right=_mirror(_open_left)
	hero._hands[1].mesh=_closed_left if engaged else _open_left
	hero._hands[0].mesh=_closed_right

# Tension is derived from one motion curve, shared by both palms, the
# brass splice and the bucket. During handoff the other hand holds still.
func _haul(hero:Node3D)->void:
	var sipping:=_motion=="sip" and _use<1.0
	hero._weapon.hide()
	hero._meal.hide()
	_approach(hero,global_transform*Transform3D(Basis(UP,PI),Vector3(0,0,.975)))
	var f:=_use if _motion in ["draw","ward"] else 0.0
	var first:=smoothstep(.298,.55,f)
	var second:=smoothstep(.568,.838,f)
	var exert:=sin(first*PI)+sin(second*PI)
	var lift:=smoothstep(.215,.516,_use)*(1.-smoothstep(.705,.948,_use)) if sipping else 0.0
	var ready:=0.
	if _motion=="draw":
		ready=smoothstep(.84,1.,_use)
	elif _motion=="sip":
		ready=smoothstep(.962,1.,_use)
	hero._root.position=Vector3(0,.89-.056*exert,-.024*exert).lerp(Vector3(0,.842,.1),ready)
	hero._root.rotation=Vector3.ZERO
	hero._body.rotation=Vector3(.152-.211*exert-.195*lift,.099*(sin(first*PI)-sin(second*PI)),0)
	hero._body.rotation.x=lerpf(hero._body.rotation.x,.755,ready)
	hero._head.rotation=Vector3(lerpf(.25-.5*lift,-.28,ready),-.05+.092*exert,.012)
	for i in 2:
		var side:float=1. if i==0 else -1.
		if _entry>=1.:hero._stance(i,.125*side,0,0,-side)
		var y:float=1.36-first*.326 if i==0 else 1.155+.205*smoothstep(.418,.565,f)-second*.326
		if f<.298:
			y-=.202*(1.-smoothstep(.04,.26,f)) if i==0 else .134*(1.-smoothstep(.04,.26,f))
		var off:=smoothstep(.555,.666,f) if i==0 else sin(smoothstep(.37,.567,f)*PI)
		if i==0 and off>0.0:y+=off*.172
		if i==0 and off>.31:hero._hands[i].mesh=_open_right
		elif i==1 and off>.25:hero._hands[i].mesh=_open_left
		var hand:=Vector3(side*off*.179,y,HAUL_Z+off*.125)
		if i==1:
			hand=hand.lerp(_bucket.position+UP*.357,ready)
		var local:Transform3D=hero._body.global_transform.affine_inverse()*global_transform
		hero._reach_food(i,local*hand,Basis(Vector3.RIGHT,-PI/2),_entry)
	if sipping:
		hero._hands[0].mesh=_closed_right
		_sip(hero,lift)

func _sip(hero:Node3D,lift:float)->void:
	var mouth:Vector3=hero._head.global_transform*Vector3(0,-.09,.124)
	var dip:=smoothstep(.02,.145,_use)*(1.-smoothstep(.156,.257,_use))
	var tilt:=.63*lift
	_ladle.rotation=Vector3(tilt,0,0)
	var cup:=Vector3(0,1.142-.201*dip,.156)
	var target:Vector3=to_local(mouth)-_ladle.basis*LADLE_LIP
	_ladle.position=cup.lerp(target,lift)+Vector3(.056,.157,0)*sin(lift*PI)
	var local:Transform3D=hero._body.global_transform.affine_inverse()*_ladle.global_transform
	hero._reach_food(0,local*LADLE_HANDLE,Basis(Vector3.RIGHT,-1.18),1.)
	_swallow.visible=_use>.122 and _use<.709
	_swallow.position.y=.028-.065*smoothstep(.51,.712,_use)
	_swallow.rotation.x=-tilt
	_swallow.scale.x=1.-.4*lift
	_swallow.scale.z=1.-.4*lift
