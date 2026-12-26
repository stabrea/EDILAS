extends Node3D
## The Valehart faces local +Z. The saddle point and feet are in mount space.
class Valehart extends Node3D:
	const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
	const Shape = preload("res://pilgrimage3d/valehart_mesh.gd")
	const GOLD := "ffcc66"
	const BUD := "68ecff"
	const LEATHER := "593229"
	const LENGTH := 0.35
	const ANKLE := 0.087
	const HIP := 0.792
	const REST := [.019,-.021,-.044,-.009]
	static var _models := {}
	var seat := Vector3(0,1.15,0)
	var _coat := -1
	var _trunk: MeshInstance3D
	var _neck: MeshInstance3D
	var _face: MeshInstance3D
	var _ears: MeshInstance3D
	var _tail: MeshInstance3D
	var _saddle: MeshInstance3D
	var _upper: Array[MeshInstance3D] = []
	var _lower: Array[MeshInstance3D] = []
	var _feet: Array[MeshInstance3D] = []
	var _crown: MeshInstance3D
	var _browse := 0.0
	var _attention := 0.0
	var _tick := -1.0
	var _last_track:=Vector3.INF
	var _cycle:=0.
	var _last_gait:=""
	const TROT_REACH:=.405
	const WALK_REACH:=.316
	const TROT_SWING:=.49
	const WALK_SWING:=.39

	func _joint(parent: Node3D, label: String, at: Vector3, key: String) -> MeshInstance3D:
		var part := MeshInstance3D.new()
		part.mesh = _models[_coat][key]
		part.name = label
		part.position = at
		parent.add_child(part)
		return part

	func configure(coat: int) -> void:
		coat = clampi(coat,0,2)
		if coat==_coat: return
		_coat = coat
		if not _models.has(coat):
			_models[coat] = _build_model(coat)
		if is_instance_valid(_trunk): _trunk.free()
		_upper.clear()
		_lower.clear()
		_feet.clear()
		_trunk = _joint(self,"Barrel",Vector3.ZERO,"barrel")
		_neck = _joint(_trunk,"Neck",Vector3(0,0.92,0.399),"neck")
		_face = _joint(_neck,"Head",Vector3(0,0.522,0.354),"head")
		_crown = _joint(_face,"Crown",Vector3.ZERO,"crown")
		_ears = _joint(_face,"Ears",Vector3(0,0.08,-0.07),"ears")
		_tail = _joint(_trunk,"Tail",Vector3(0,0.96,-0.647),"tail")
		_saddle = _joint(_trunk,"Tack",Vector3.ZERO,"tack")
		for i: int in 4:
			var side := -1 if i%2==0 else 1
			var limb := _joint(_trunk,"Leg%d"%i,Vector3(0.15*side,HIP,0.419 if i<2 else -0.44),"fore" if i<2 else "haunch")
			_upper.append(limb)
			_lower.append(_joint(limb,"Pastern",Vector3(0,-0.365 if i<2 else -0.395,0),"shin"))
			_feet.append(_joint(_lower[i],"Hoof",Vector3.DOWN*LENGTH,"hoof"))
		pose(0,0,"idle")

	func pose(t: float,stride: float,action: String) -> void:
		if _coat<0: configure(0)
		var gait := clampf(stride,0,1) if action in ["walk","ride"] else 0.0
		var trot:=action=="ride"
		var delta:=maxf(0.0,t-_tick)
		# During support each hoof sweeps back exactly twice its reach.
		# Clock the leg cycle by travel, including slowed/analog movement.
		# Keep the same clock during pauses, and reset across discontinuities.
		var distance:=position.distance_to(_last_track) if _last_track.is_finite() else 0.
		if _last_gait!=action or t<_tick or distance>1.5:
			_cycle=.08
		elif gait>0. and delta>0.:
			var reach:=(TROT_REACH if trot else WALK_REACH)*gait*maxf(scale.z,.1)
			var support:=1.-(TROT_SWING if trot else WALK_SWING)
			# A stationary pose preview can request a gait without translating.
			var cycles:=distance*support/(2.*reach) if distance>0. else delta*(8.9 if trot else 5.65)/TAU
			_cycle=fposmod(_cycle+cycles,1.)
		_last_gait=action
		_last_track=position
		var beat:=_cycle*TAU
		var ease:=1.0 if _tick<0 or t<_tick or delta>0.45 else 1.0-exp(-delta*5.7)
		_tick=t
		_browse=lerpf(_browse,1.0 if action=="graze" else 0.0,ease)
		_attention=lerpf(_attention,1.0 if action=="greet" else 0.0,ease)
		var chew:=_browse
		var hello:=_attention
		var breath := sin(t*2.21)
		var bob := gait*(0.019*cos(2*beat)-0.01)+0.006*breath-0.024*chew
		_trunk.position.y = bob
		_saddle.visible = action=="ride"
		seat = Vector3(0,1.15+bob,0)
		var nod := (0.056-0.037*chew)*sin(t*1.62)+0.052*gait*sin(beat*2)
		_neck.rotation = Vector3(1.635*chew-0.125*hello+nod,0.12*sin(t*1.21)*(1.0-gait),0.022*breath)
		_face.rotation = Vector3(-0.803*chew+0.072*hello*sin(4.1*t)-nod*0.46+chew*0.047*sin(8.7*t),0.19*sin(t*1.82)*(1.0-gait),0.056*breath)
		_ears.rotation = Vector3(0.07*breath+0.36*hello-0.22*gait,0.17*pow(maxf(0.0,sin(t*4.87)),9),0.062*sin(t*2.9))
		_tail.rotation = Vector3(0.41*gait+0.08*breath,0.12*lerpf(sin(t*5.65),sin(beat),gait),0.25*sin(2.44*t)+0.15*sin(beat)*gait)
		# A four-beat walk shortens into a diagonal trot under the saddle.
		for i:int in 4:
			var offset:=PI if i in [1,2] else 0.0
			if i>=2 and action=="walk":offset+=PI*.5
			_step(i,fposmod(beat+offset,TAU)/TAU,gait,bob,action=="ride")

	func _step(i:int, phase:float, gait:float, bob:float, riding:bool) -> void:
		var fore:=i<2
		var swing:=TROT_SWING if riding else WALK_SWING
		var u:=minf(1.0,phase/swing)
		var support:=maxf(0.0,(phase-swing)/(1.0-swing))
		var travel:=(2.0*smoothstep(0,1,u)-1.0 if phase<swing else 1.0-2.0*support)
		var lift:=maxf(0.0, sin(u*PI))*gait
		var span:=travel*gait*(TROT_REACH if riding else WALK_REACH)
		var root:=_upper[i]
		var limb:float=-_lower[i].position.y
		var offset:float=REST[i]*(1.0-gait)
		var forward:=offset+span*.78
		var rise:=HIP+bob-ANKLE-lift*(.151 if riding else .104)
		var reach:=limb+LENGTH-.0005
		rise=minf(rise,sqrt(reach*reach-forward*forward))
		root.position.y=rise+ANKLE+lift*(.151 if riding else .104)-bob
		root.position.z=(.419 if fore else -.44)+span*.22
		var d2:=rise*rise+forward*forward
		var knee:=acos(clampf((d2-limb*limb-LENGTH*LENGTH)/(2*limb*LENGTH),-1,1))
		knee*=1.0 if fore else -1.0
		root.rotation.x=atan2(-forward,rise)-atan2(LENGTH*sin(knee),limb+LENGTH*cos(knee))
		_lower[i].rotation.x=knee
		_feet[i].rotation.x=-root.rotation.x-knee+.46*lift*cos(u*PI)

	static func _build_model(index: int) -> Dictionary:
		var kit:=Shape.new().build(index)
		var m:=Ink.new()
		_build_saddle(m)
		kit.tack=m.finish()
		return kit

	static func _build_saddle(m: Ink) -> void:
		# Contour the blanket around the rib cage. A double gold border,
		# a diamond and tassels are visible beyond either side of the rider.
		for s: float in [-1.0,1.0]:
			var path: Array[Vector3] = [Vector3(0,1.105,0),Vector3(0.17*s,1.069,0),Vector3(0.269*s,0.933,0),Vector3(0.281*s,0.714,0)]
			for i: int in 3:
				var a := path[i]
				var b := path[i+1]
				var d := Vector3.BACK*0.257
				if s>0:
					m.quad(a+d,b+d,b-d,a-d,Color("205968"))
				else:
					m.quad(a-d,b-d,b+d,a+d,Color("205968"))
			for z: float in [-0.249,0.249]:
				var d := Vector3.BACK*z
				m.tube([path[0]+d,path[1]+d,path[2]+d,path[3]+d],[0.012],Color(GOLD),4)
			m.box(Vector3(s*0.282,0.724,0),Vector3(0.017,0.034,0.52),GOLD)
			for z: float in [-0.187,0.187]:
				m.rod(Vector3(s*0.277,0.729,z),Vector3(s*0.291,0.649,z),0.011,0.026,"b53d33",5)
				m.box(Vector3(s*0.284,0.824,z),Vector3(0.017,0.067,0.067),BUD,Vector3(PI/4,0,0))
			m.box(Vector3(0.292*s,0.859,0),Vector3(0.022,0.344,0.043),LEATHER)
		m.oval(Vector3(0,1.081,0),Vector3(0.235,0.069,0.218),LEATHER,10,4)
		for z: float in [-0.17,0.181]:
			m.tube([Vector3(-0.205,1.028,z),Vector3(-0.104,1.134,z),Vector3(0.104,1.134,z),Vector3(0.205,1.028,z)],[0.039],Color("965135"),6)

const Stable = preload("res://community/stable.gd")
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const BERTHS := [Vector2(-0.16,5.17),Vector2(1.23,4.69),Vector2(-1.41,5.52)]
var _herd: Dictionary[int,Valehart] = {}
var _shadow: QuadMesh
var _run := 0
var _trail := Vector2.INF
var _following := -1
var _mounted := false
var _travel := 0.0
var _menu_clock := 0.0
var _event := -1
var _age := 0.0
var _food := MeshInstance3D.new()
var _heart := MeshInstance3D.new()
var _rewards := {}
var _reins: Array[MeshInstance3D] = []

func _ready() -> void:
	for item: MeshInstance3D in [_food,_heart]:
		item.hide()
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)

func reset() -> void:
	_run=0
	_trail=Vector2.INF
	_following=-1
	_travel=0.0
	_menu_clock=0.0
	_event=-1
	_mounted=false
	for cord: MeshInstance3D in _reins: cord.hide()
	for animal: Valehart in _herd.values(): animal.hide()
	hide()

func _animal(i: int) -> Valehart:
	if not _herd.has(i):
		var hart := Valehart.new()
		hart.name=Stable.NAMES[i]
		hart.configure(i)
		add_child(hart)
		if _shadow==null:
			_shadow=QuadMesh.new()
			_shadow.orientation=PlaneMesh.FACE_Y
			var g := GradientTexture2D.new()
			g.fill=GradientTexture2D.FILL_RADIAL
			g.fill_from=Vector2(0.5,0.5)
			g.fill_to=Vector2(1.0,0.5)
			g.gradient=Gradient.new()
			g.gradient.colors=PackedColorArray([Color("17102b9c"),Color("15122300")])
			var m := StandardMaterial3D.new()
			m.albedo_texture=g
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			_shadow.material=m
		var shadow := MeshInstance3D.new()
		shadow.mesh=_shadow
		shadow.position.y=0.051
		shadow.scale=Vector3(1.28,1,2.07)
		shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hart.add_child(shadow)
		_herd[i]=hart
	return _herd[i]

# Find a walkable gap around the player without writing a position into their
# record. A closed building or a bridge dismantled underfoot cannot trap a pet.
func _near(s: State, p: Vector2, start: Vector2, gap: float) -> Vector2:
	for turn: float in [0.0,0.92,-0.92,1.66,-1.66,2.47,-2.47,PI]:
		var end := p+start.rotated(turn)*gap
		if Space.fits(s,end) and Space.visible(s,p,end):
			return end
	return Vector2.INF

func _follow(s: State,dt: float,slot: int) -> Vector2:
	var direction := -s.facing.normalized().rotated(0.46)
	if direction.is_zero_approx(): direction = Vector2.LEFT
	if not _trail.is_finite() or _trail.distance_squared_to(s.pos)>25 or not Space.fits(s,_trail) or _following!=slot:
		_trail=_near(s,s.pos,direction,1.49)
		_following=slot
		if not _trail.is_finite(): return _trail
	var d := _trail.distance_to(s.pos)
	if d>1.64 or d<0.91:
		var target := _near(s,s.pos,direction,1.37)
		if target.is_finite():
			var delta := (target-_trail).limit_length(5.15*dt)
			_trail=Space.move_safe(s,_trail,delta)
	return _trail

func sync(s: State,dt: float,quiet: bool,hero: Hero,menu_dt: float = 0.0) -> void:
	if s.get_instance_id()!=_run or s.mode!="field":
		if _run!=0: reset()
		if s.mode!="field": return
		_run=s.get_instance_id()
	var nearby := s.pos.distance_squared_to(Vector2(Stable.YARD))<12.5*12.5
	var h := Stable.herd(s)
	var active := int(h.chosen) if not h.is_empty() and h.out else -1
	var safe := active>=0 and Stable.calm(s)
	var riding := safe and Stable.riding(s,h) and not hero._meal.visible and hero._weapon.visible
	var count := int(h.get("count",1))
	if not nearby and not safe:
		hide()
		_following=-1
		return
	show()
	_menu_clock += menu_dt
	var t := s.elapsed+_menu_clock if not quiet else 0.0
	var care: Array = s.get_meta(&"valehart_care",[])
	_heart.hide()
	_food.hide()
	if not riding:
		for cord: MeshInstance3D in _reins: cord.hide()
	if not care.is_empty() and care[2]!=_event:
		_event=care[2]
		_age=s.elapsed-care[0]
	else:
		_age+=maxf(dt,menu_dt)
	var tending: bool = not quiet and not care.is_empty() and _age<1.4
	# Reset the follower when stepping down. Its next position must be on dry ground.
	if _mounted!=riding or not safe:
		_following=-1
		_trail=Vector2.INF
	_mounted=riding
	for i: int in 3:
		if i>=count or (i!=active and not nearby) or (i==active and not safe):
			if _herd.has(i): _herd[i].hide()
			continue
		var hart := _animal(i)
		var calf: bool = i==2 and not Stable.adult(h,i)
		hart._crown.visible=not calf
		hart.scale=Vector3.ONE*(0.48+0.14*h.growth if calf else 1.0)
		var p: Vector2 = BERTHS[i]
		var move := 0.0
		var look := Vector2.from_angle(1.17+i*0.72)
		var act := "idle"
		if i==active and riding:
			p=s.pos
			act="ride"
			hart.rotation.y=hero.rotation.y
			_travel=move_toward(_travel,1.0 if s.battle.get("moving",false) else 0.0,dt*9.0)
			move=_travel
		elif i==active:
			var old := _trail
			if _following!=i and hart.is_visible_in_tree():
				var current := Vector2(hart.position.x,hart.position.z)
				if current.distance_to(s.pos)>0.91 and current.distance_to(s.pos)<2.12 and Space.fits(s,current):
					_trail=current
					_following=i
			p=_follow(s,maxf(dt,menu_dt),i)
			if old.is_finite() and p.is_finite() and dt>0.0:
				move=clampf(p.distance_to(old)/(dt*3.15),0.0,1.0)
				if move>0.01:
					look=old.direction_to(p)
					act="walk"
		elif not Space.fits(s,p) or p.distance_squared_to(s.pos)<0.74:
			p=_near(s,Vector2(Stable.YARD),Vector2.from_angle(i*2.1),1.18)
		if not p.is_finite():
			hart.hide()
			continue
		if act=="idle":
			if tending and i==h.get("chosen",-1) and care[1] in ["groom","feed"]:
				act="greet"
			elif p.distance_squared_to(s.pos)<7.5: act="greet"
			elif not quiet and sin(t*0.92+i*2.19)>0.47: act="graze"
			if act=="greet" or i==active: look=p.direction_to(s.pos)
		if act!="ride":
			var angle := atan2(look.x,look.y)
			hart.rotation.y=angle if quiet or not hart.visible else lerp_angle(hart.rotation.y,angle,1.0-exp(-8*maxf(dt,menu_dt)))
		hart.position=Vector3(p.x,0,p.y)
		hart.show()
		hart.pose(t+0.85*i,move,act)
		var offer:bool=tending and i==h.get("chosen",-1) and care[1] in ["groom","feed","adopt"]
		if act=="ride":
			# Bend the neck toward the rider's free hand before fitting reins.
			var reach:=sin(PI*clampf(_age/1.02,0.,1.)) if offer else 0.
			hart._neck.rotation.y+=reach*.54
			hart._face.rotation.y+=reach*.95
			hart._face.rotation.x+=reach*.23
			_seat(hero,hart,move,t,reach)
		if offer:
			_react(hart,hero,care[3])

# The shadow stays at the hero's world origin. Only the skeleton moves up.
# Each normal hero.pose() reconstructs these transforms on dismount.
func _seat(hero: Hero, hart: Valehart, motion: float, t: float, offer:float=0.) -> void:
	hero._weapon.hide()
	hero._root.position=hart.seat+Vector3(0,0.088,-0.034)
	hero._root.rotation=Vector3.ZERO
	hero._body.rotation=Vector3(0.07+0.13*motion+.15*offer,.16*offer,.015*motion*sin(t*8.9))
	hero._head.rotation=Vector3(-0.08*motion,0.0,0.0)
	hero._cape.rotation.x=0.78+0.36*motion
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		hero._thighs[i].rotation=Vector3(-0.891,0.31*side,0.73*side)
		hero._knees[i].rotation=Vector3(1.19,0.0,-0.60*side)
		hero._feet[i].rotation=Vector3(-0.26,0.075*side,-0.07*side)
		hero._shoulders[i].rotation=Vector3(-0.53,0,0.07*side)
		hero._elbows[i].rotation=Vector3(-1.1,-0.16*side,0)
		hero._hands[i].rotation=Vector3.ZERO
		if i==1:
			hero._shoulders[i].rotation.x-=offer*.56
			hero._elbows[i].rotation.x+=offer*.45
			hero._hands[i].rotation.z+=offer*.45
		_rein(i,hero._hands[i].global_transform*Vector3(0,-0.076,0),hart._face.global_transform*Vector3(side*0.141,-0.08,0.182))

# A single shared curved strip is stretched between the actual grip and jaw
# joints, retaining a little slack as the animal's head moves through a stride.
func _rein(index: int,start: Vector3,end: Vector3) -> void:
	if _reins.is_empty():
		var ink:=preload("res://pilgrimage3d/figure_mesh.gd").new()
		ink.tube([Vector3.ZERO,Vector3(0,-0.05,0.32),Vector3(0,-0.052,0.64),Vector3.BACK],[0.012],Color("783d29"),5)
		ink.rod(Vector3(0,0,0.96),Vector3.BACK,0.024,0.026,"efb25a",6)
		var strip := ink.finish()
		for n in 2:
			var piece := MeshInstance3D.new()
			piece.mesh=strip
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(piece)
			_reins.append(piece)
	var direction := end-start
	var cord := _reins[index]
	cord.show()
	cord.global_transform=Transform3D(Basis.looking_at(direction.normalized(),Vector3.UP,true).scaled_local(Vector3(1,1,direction.length())),start)

func _reaction_mesh(id: String) -> ArrayMesh:
	if not _rewards.has(id):
		var m:=preload("res://pilgrimage3d/figure_mesh.gd").new()
		match id:
			"carrot":
				m.rod(Vector3(-0.12,0,0),Vector3(0.103,0,0),0.009,0.066,"ff973e",7)
				m.rod(Vector3(0.102,0,0),Vector3(0.163,0.025,0),0.021,0.03,"6ec055",6)
			"heart":
				m.rod(Vector3(0,-0.137,0),Vector3(0,0.046,0),0.006,0.126,"f35067",8)
				for sign_x in [-1.0,1.0]:
					m.oval(Vector3(sign_x*0.071,0.062,0),Vector3(0.083,0.074,0.08),"fb5e71",7,4)
				m.oval(Vector3(-0.082,0.08,0.059),Vector3.ONE*0.02,"ffe7b6",6,3)
			_:
				m.oval(Vector3.ZERO,Vector3.ONE*0.093,"dd2140" if id=="apple" else "ce3865",8,5)
				m.rod(Vector3.UP*0.09,Vector3(0.066,0.143,0),0.019,0.026,"8abd4d",5)
		_rewards[id]=m.finish()
	return _rewards[id]

func _react(hart: Valehart, hero: Hero, food: String) -> void:
	if not food.is_empty() and _age<0.67:
		var a:=smoothstep(0.0,0.61,_age)
		var start: Vector3 = hero._hands[1].global_position
		var end: Vector3 = hart._face.global_transform*Vector3(0,-0.193,0.443)
		_food.mesh=_reaction_mesh(food)
		_food.global_position=start.lerp(end,a)+Vector3.UP*sin(PI*a)*0.39
		_food.rotation.z=0.35+2.3*a
		_food.scale=Vector3.ONE*(1.0-0.98*smoothstep(0.55,0.67,_age))
		_food.show()
	var phase:=_age-(0.57 if not food.is_empty() else 0.0)
	if phase>=0 and phase<0.8:
		_heart.mesh=_reaction_mesh("heart")
		_heart.global_position=hart._face.global_position+Vector3.UP*(0.38+phase*0.64)+Vector3(0.27,0.0,-0.28)
		_heart.rotation=Vector3(-0.69,PI/4,0.0)
		_heart.scale=Vector3.ONE*(0.04+sin(phase/0.8*PI))
		_heart.show()
