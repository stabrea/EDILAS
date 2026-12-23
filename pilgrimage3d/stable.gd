extends Node3D
## The Valehart faces local +Z. The saddle point and feet are in mount space.
class Valehart extends Node3D:
	const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
	const COATS := [["af512e","632d2a","f9dda9"],["e7e7dc","667497","fff4d6"],["d68b31","793d29","ffeab7"]]
	const HORN := "59404a"
	const GOLD := "ffcc66"
	const BUD := "68ecff"
	const LEATHER := "593229"
	const HOOF := "322638"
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
		_trunk = _joint(self,"Barrel",Vector3.ZERO,"barrel")
		_neck = _joint(_trunk,"Neck",Vector3(0,0.92,0.399),"neck")
		_face = _joint(_neck,"Head",Vector3(0,0.522,0.354),"head")
		_ears = _joint(_face,"Ears",Vector3(0,0.08,-0.07),"ears")
		_tail = _joint(_trunk,"Tail",Vector3(0,0.96,-0.647),"tail")
		_saddle = _joint(_trunk,"Tack",Vector3.ZERO,"tack")
		for i: int in 4:
			var side := -1 if i%2==0 else 1
			var limb := _joint(_trunk,"Leg%d"%i,Vector3(0.161*side,0.79,0.408 if i<2 else -0.43),"fore" if i<2 else "haunch")
			_upper.append(limb)
			_lower.append(_joint(limb,"Pastern",Vector3(0,-0.395,0),"shin"))
		pose(0,0,"idle")

	func pose(t: float,stride: float,action: String) -> void:
		if _coat<0: configure(0)
		var gait := clampf(stride,0,1) if action in ["walk","ride"] else 0.0
		var beat := t*(8.9 if action=="ride" else 5.65)
		var chew := 1.0 if action=="graze" else 0.0
		var hello := 1.0 if action=="greet" else 0.0
		var breath := sin(t*2.21)
		var bob := gait*(0.019*cos(2*beat)-0.01)+0.006*breath-0.024*chew
		_trunk.position.y = bob
		_saddle.visible = action=="ride"
		seat = Vector3(0,1.15+bob,0)
		var nod := 0.056*sin(t*1.62)+0.095*gait*sin(beat*2)
		_neck.rotation = Vector3(1.68*chew-0.125*hello+nod,0.12*sin(t*1.21)*(1.0-gait),0.022*breath)
		_face.rotation = Vector3(-0.84*chew+0.173*hello*sin(4.1*t)-nod*0.46+chew*0.047*sin(8.7*t),0.19*sin(t*1.82)*(1.0-gait),0.056*breath)
		_ears.rotation = Vector3(0.07*breath+0.36*hello-0.22*gait,0.38*pow(maxf(0.0,sin(t*4.87)),9),0.062*sin(t*2.9))
		_tail.rotation = Vector3(0.41*gait+0.08*breath,0.12*sin(beat),0.25*sin(2.44*t)+0.15*sin(beat)*gait)
		# Each diagonal pair shares its ground beat. A planted foot sweeps
		# back while the opposite leg lifts and folds through the knee.
		for i: int in 4:
			var phase := beat+(PI if i in [1,2] else 0.0)
			if action=="walk" and i>=2: phase += 1.2
			var lift := maxf(0.0,sin(phase))*gait
			var forward := -cos(phase)*gait*0.245+(0.067 if i<2 else -0.066)
			var rise := (0.696 if i<2 else 0.709)+bob-lift*0.149
			var length := clampf(Vector2(rise,forward).length(),0.44,0.7649)
			var knee := acos(clampf((length*length-0.395*0.395-0.37*0.37)/(2*0.395*0.37),-1,1))
			var swing := atan2(-forward,rise)
			knee *= 1 if i<2 else -1
			_upper[i].rotation.x = swing-atan2(0.37*sin(knee),0.395+0.37*cos(knee))
			_lower[i].rotation.x = knee

	static func _build_model(index: int) -> Dictionary:
		var shade: String = COATS[index][0]
		var dark: String = COATS[index][1]
		var light: String = COATS[index][2]
		var m := Ink.new()
		var kit := {}
		m.oval(Vector3(0,0.84,-0.009),Vector3(0.263,0.256,0.681),shade,10,5)
		m.oval(Vector3(0,0.815,-0.435),Vector3(0.297,0.265,0.298),shade,10,5)
		m.oval(Vector3(0,0.826,0.405),Vector3(0.251,0.284,0.268),shade,10,5)
		m.oval(Vector3(0,0.81,0.533),Vector3(0.161,0.213,0.154),light,8,4)
		for s: float in [-1.0,1.0]:
			for i: int in 10:
				var angle := (0.13 if i>=5 else 0.54)+0.08*(i%5)
				var z := -0.571+0.074*(i%5)+0.037*floori(i/5.0)
				var r := sqrt(1.0-pow((z+0.435)/0.298,2))
				var p := Vector3(s*r*0.297*cos(angle),0.815+r*0.265*sin(angle),z)
				var normal := (p-Vector3(0,0.815,-0.435)).normalized()
				var peak := p+normal*0.016
				var wide := normal.cross(Vector3.UP).normalized()
				var tall := normal.cross(wide)
				var radius := 0.043 if index==2 else 0.028
				for k: int in 6:
					var a := Vector2.from_angle(k*TAU/6)
					var b := Vector2.from_angle((k+1)*TAU/6)
					m.tri(peak,p+(wide*a.x+tall*a.y)*radius,p+(wide*b.x+tall*b.y)*radius,Color(light))
		kit.barrel = m.finish()
		m.tube([Vector3.ZERO,Vector3(0,0.194,0.152),Vector3(0,0.45,0.282),Vector3(0,0.538,0.352)],[0.228,0.205,0.123,0.104],Color(shade),10)
		m.tube([Vector3(0,-0.08,0.197),Vector3(0,0.116,0.321),Vector3(0,0.423,0.395)],[0.111,0.092,0.052],Color(light),8)
		for i: int in 7:
			var root := Vector3(0,0.592-i*0.071,0.218-i*0.064)
			m.rod(root,root+Vector3(0.043*sin(i*2),-0.107,-0.139),0.083,0.006,dark,4)
		m.tube([Vector3(-0.17,0.315,0.214),Vector3(-0.139,0.252,0.336),Vector3(0,0.166,0.433),Vector3(0.139,0.252,0.336),Vector3(0.17,0.315,0.214)],[0.022],Color(LEATHER),5)
		m.box(Vector3(0,0.15,0.446),Vector3(0.081,0.081,0.028),GOLD,Vector3(0,0,PI/4))
		m.box(Vector3(0,0.15,0.465),Vector3(0.049,0.049,0.015),BUD,Vector3(0,0,PI/4))
		kit.neck = m.finish()
		_build_face(m,shade,dark,light)
		var head := m.finish()
		# Blue light reflects most strongly off the cool antler tips.
		var tip_light := head.surface_get_material(0).duplicate() as StandardMaterial3D
		tip_light.emission_enabled = true
		tip_light.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		tip_light.emission = Color("2078ff")
		tip_light.emission_energy_multiplier = 0.26
		head.surface_set_material(0,tip_light)
		kit.head = head
		for side: float in [-1.0,1.0]:
			var base := Vector3(0.102*side,0,0)
			var tip := Vector3(0.279*side,0.167,-0.058)
			m.tube([base,base.lerp(tip,0.55),tip],[0.033,0.061,0.005],Color(dark),6)
			m.rod(base.lerp(tip,0.35)+Vector3.BACK*0.045,tip+Vector3.BACK*0.007,0.026,0.004,"edb293",5)
		kit.ears = m.finish()
		m.tube([Vector3.ZERO,Vector3(0,-0.089,-0.158),Vector3(0,-0.339,-0.217),Vector3(0,-0.538,-0.23),Vector3(0,-0.637,-0.321)],[0.051,0.064,0.092,0.055,0.004],Color(dark),8)
		m.rod(Vector3(0,-0.298,-0.277),Vector3(0,-0.613,-0.34),0.041,0.005,light)
		kit.tail = m.finish()
		for fore: bool in [true,false]:
			m.tube([Vector3.UP*0.11,Vector3.DOWN*0.052,Vector3.DOWN*0.259,Vector3.DOWN*0.399],[0.074,0.1 if fore else 0.129,0.073,0.048],Color(shade),7)
			m.oval(Vector3(0,-0.383,0),Vector3(0.057,0.077,0.058),dark,6,3)
			kit["fore" if fore else "haunch"] = m.finish()
		m.rod(Vector3.ZERO,Vector3.DOWN*0.286,0.047,0.034,dark,6)
		m.rod(Vector3.DOWN*0.234,Vector3.DOWN*0.345,0.039,0.05,light,6)
		m.loft([[-0.448,0.069,0.086,0,0.027],[-0.423,0.066,0.084,0,0.024],[-0.349,0.052,0.057,0,0]],Color(HOOF),7)
		kit.shin = m.finish()
		_build_saddle(m)
		kit.tack = m.finish()
		return kit

	static func _build_face(m: Ink,shade: String,dark: String,light: String) -> void:
		m.oval(Vector3(0,0.008,0.038),Vector3(0.163,0.183,0.221),shade,10,6)
		m.tube([Vector3(0,-0.02,0.107),Vector3(0,-0.107,0.24),Vector3(0,-0.155,0.331)],[0.14,0.102,0.094],Color(shade),8)
		m.oval(Vector3(0,-0.156,0.342),Vector3(0.113,0.085,0.098),dark,8,5)
		m.oval(Vector3(0,-0.197,0.299),Vector3(0.091,0.058,0.098),light,7,3)
		m.tube([Vector3(0,0.157,0.137),Vector3(0,0.051,0.253),Vector3(0,-0.081,0.36)],[0.054,0.035,0.015],Color(light),6)
		for s: float in [-1.0,1.0]:
			m.oval(Vector3(0.062*s,-0.135,0.419),Vector3(0.025,0.016,0.015),HOOF,5,2)
			var eye := Vector3(0.119*s,0.021,0.168)
			var gaze := Vector3(0.79*s,0.0,0.61)
			m.oval(eye,Vector3(0.055,0.051,0.055),"342032",7,4)
			m.oval(eye+gaze*0.026,Vector3.ONE*0.037,"e69243",7,3)
			m.oval(eye+gaze*0.043,Vector3.ONE*0.028,"2a1c2b",6,3)
			m.oval(eye+gaze*0.067+Vector3.UP*0.012,Vector3.ONE*0.012,"fffde7",5,2)
			m.rod(eye+Vector3(0.045*s,0.058,-0.012),eye+Vector3(-0.042*s,0.071,0.035),0.018,0.008,light,5)
			var foot := Vector3(s*0.106,0.142,-0.006)
			var fork := Vector3(s*0.206,0.313,-0.127)
			var reach := Vector3(s*0.339,0.427,-0.202)
			var point := Vector3(s*0.391,0.61,-0.162)
			m.tube([foot,fork,reach,point],[0.046,0.034,0.024,0.012],Color(HORN),7)
			m.rod(foot,foot.lerp(fork,0.19),0.048,0.046,GOLD,7)
			for tip: Vector3 in [Vector3(s*0.201,0.478,0.032),Vector3(s*0.471,0.532,-0.322),point]:
				if tip!=point:
					m.rod(fork if absf(tip.x)<0.3 else reach,tip,0.026,0.007,HORN,6)
				m.oval(tip,Vector3(0.026,0.043,0.026),BUD,4,2)
				m.rod(tip,tip+Vector3.UP*0.057,0.02,0.003,"e4ffff",4)
		for i: int in range(-1,2):
			m.rod(Vector3(0.044*i,0.159,0.069),Vector3(0.063*i,0.092,0.224),0.053,0.005,dark,5)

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
		if act=="ride": _seat(hero,hart,move,t)
		elif tending and i==h.get("chosen",-1) and care[1] in ["groom","feed","adopt"]:
			_react(hart,hero,care[3])

# The shadow stays at the hero's world origin. Only the skeleton moves up.
# Each normal hero.pose() reconstructs these transforms on dismount.
func _seat(hero: Hero, hart: Valehart, motion: float, t: float) -> void:
	hero._weapon.hide()
	hero._root.position=hart.seat+Vector3(0,0.088,-0.034)
	hero._root.rotation=Vector3.ZERO
	hero._body.rotation=Vector3(0.07+0.13*motion,0.0,0.015*motion*sin(t*8.9))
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
