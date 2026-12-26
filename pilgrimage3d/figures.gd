extends Node3D
## Shared rigid-part rigs for locals and wildlife. The calling world owns
## facing, movement and damage; offsets here never move the collision anchor.
const Citizens = preload("res://pilgrimage3d/figure_citizen.gd")
const Monsters = preload("res://pilgrimage3d/figure_monsters.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const Stride = preload("res://pilgrimage3d/resident_stride.gd")
const Steps = preload("res://pilgrimage3d/resident_steps.gd")
var steps: Steps
const CACHE_LIMIT := 48
const GRIP := Vector3(0,-0.286,0.027)
const SPOON_POINT := Vector3(0,-0.17,0.186)
const CUP_LIP := Vector3(0,-0.17,0.017)
static var _cache: Dictionary = {}
var _key := ""
var _kind := ""
var _enemy := false
var _patron := false
var _body: MeshInstance3D
var _head: MeshInstance3D
var _tail: MeshInstance3D
var _origin := Vector3.ZERO
var _joints: Dictionary[String,MeshInstance3D] = {}
var _offset := 0.0
var _armed := false
var face_target := Vector3.INF
var face_still := false
var work: Jobs
var walk_weight := 0.0
var _cycle := 0.0

func configure(id: String, enemy: bool, species: String = "", mobile := false) -> void:
	var key := (id+":"+species if enemy else id+":walking" if mobile else id)
	if _key == key and is_instance_valid(_body):
		return
	if is_instance_valid(_body):
		if _joints.has("foot_l"):
			_joints.leg_l.free()
			_joints.leg_r.free()
		_body.free()
	if is_instance_valid(work):
		work.free()
		work = null
	_joints.clear()
	_key = key
	steps = null
	_enemy = enemy
	_patron = not enemy and id.begins_with("patron")
	_armed = id in ["marcus","grimm","steel","wanderer"]
	_kind = id
	if enemy:
		var variant: Array = Monsters.FORMS.get(species,Monsters.FORMS.get(id,[]))
		if not variant.is_empty():
			_kind = variant[0]
	if not _cache.has(_key):
		if _cache.size() >= CACHE_LIMIT:
			_cache.erase(_cache.keys()[0])
		_cache[_key] = Monsters.build(id,species) if enemy else Citizens.build(id,mobile)
	var kit: Dictionary = _cache[_key]
	_offset = float(absi(key.hash())%173)*0.169
	_origin = kit.body[0]
	_body = _joint(self,"body",kit.body)
	for label: String in kit:
		if label == "body":
			continue
		var joint: Node3D = _body
		# Work can bend the spine independently of the planted legs.
		if label.begins_with("leg") and kit.has("foot_l"):
			joint = self
		elif label.begins_with("foot") and kit.has("foot_l"):
			joint = _joints["shin"+label.right(2)]
		elif label.begins_with("wrist"):
			joint = _joints["arm"+label.right(2)]
		elif label.begins_with("shin"):
			joint = _joints["leg"+label.right(2)]
		_joint(joint,label,kit[label])
	_head = _joints.get("head")
	_tail = _joints.get("tail")
	pose(0.0,0.0,"idle",0.0)

func _joint(parent: Node3D, label: String, spec: Array) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = spec[1]
	node.position = spec[0]
	parent.add_child(node)
	_joints[label] = node
	return node

func pose(time: float, speed: float, action: String, phase: float, travel := -1.0) -> void:
	if not is_instance_valid(_body):
		return
	var t := time+_offset
	var u := clampf(phase,0.0,1.0)
	var stride := clampf(speed,0.0,1.0)
	var recoil := sin(u*PI) if action in ["hit","hurt"] else 0.0
	var windup := smoothstep(0.0,0.92,u) if action=="windup" else 0.0
	var strike := 0.0
	if action in ["attack","cast"]:
		var snap := smoothstep(0.0,0.3,u)
		strike = snap*(1.0-smoothstep(0.36,1.0,u))
		windup = 1.0-snap
	if action == "guard":
		windup = 0.65
	var seated := _joints.has("spoon") and (action in ["eat","drink","sit","settle"] or (_patron and action=="idle"))
	if _enemy:
		_monster(t,stride,windup,strike,recoil,action=="guard",travel)
	elif seated and action=="settle":
		_settle(t,u)
	elif seated:
		_dine(t,action,u)
	else:
		_person(t,stride,windup,strike,recoil,action=="guard",travel)
	if not _enemy:
		Citizens.Anatomy.Motion.pose(_head,t,action,u,face_still,face_target)
	if seated and _joints.has("foot_l"):
		walk_weight = 0.
		Stride.sit(_joints,_body.position,smoothstep(0.,1.,u) if action=="settle" else 1.)
	if action == "death" and _enemy:
		var collapse := smoothstep(0.0,0.8,u)
		_body.position.y *= 1.0-0.77*collapse
		_body.rotation.z = collapse*1.32
		_body.scale *= 1.0-0.91*smoothstep(0.65,1.0,u)

func _person(t: float, speed: float, draw: float, slash: float, hurt: float, defend: bool, travel: float) -> void:
	if _joints.has("spoon"):
		_joints.spoon.visible = false
		_joints.cup.visible = false
	var mobile := _joints.has("foot_l")
	var cycle := travel/Stride.CYCLE if travel>=0. else t
	var clock := TAU*(cycle+.235) if mobile else t*8.4
	var rhythm := sin(clock)*speed
	var bob := 0.009*sin(t*2.26) - 0.038*speed*absf(sin(clock))
	var brace := 1.0 if defend else 0.0
	_body.scale = Vector3.ONE
	_body.position = _origin+Vector3(0,bob-draw*0.057,0.13*slash-0.075*hurt)
	_body.rotation = Vector3(0.067*speed+0.11*draw+0.18*slash-0.21*hurt,0.105*rhythm+0.46*draw-0.52*slash,-hurt*0.1)
	if mobile:
		var shift := sin(TAU*(cycle-.04))
		var transfer := .5+.5*cos(2.*TAU*(cycle-.048))
		_body.position.x = lerpf(.012*sin(.88*t),.028*shift,speed)
		_body.position.y = _origin.y+lerpf(.003*sin(t*2.26),-.012-.043*transfer,speed)-draw*.057
		_body.rotation.z += lerpf(.012*sin(.88*t),.035*shift,speed)
		walk_weight = speed
		_cycle = cycle
		plant_feet()
	_head.rotation = Vector3(-0.08+0.03*sin(t*2.1)-hurt*0.2,0.14*sin(t*1.37)-0.17*draw,0.04*sin(t*1.0))
	for side: float in [-1.0,1.0]:
		var suffix := "_l" if side<0 else "_r"
		if not mobile:
			var lift := maxf(0.0,cos(clock)*side)*speed
			var knee := 0.042+lift*0.57+draw*0.28
			var upper := -rhythm*side*0.41-knee*0.55-0.067*speed-draw*0.27
			_joints["leg"+suffix].rotation = Vector3(upper,side*0.057,side*0.018)
			_joints["shin"+suffix].rotation.x = knee
		var arm := rhythm*side*0.36+0.041+0.03*sin(2.3*t)
		var elbow := -0.36 if _armed else -0.21
		var splay := 0.114
		if side>0:
			arm -= 1.84*draw+1.0*slash+0.7*brace
			elbow -= 0.62*draw+0.4*brace
			splay += 0.36*draw
		else:
			arm -= 0.39*draw+0.59*brace
			elbow -= 0.34*draw+0.42*brace
			splay += 0.32*slash
		_joints["arm"+suffix].rotation = Vector3(arm-0.78*hurt,side*0.09,side*(splay+0.32*hurt))
		_joints["wrist"+suffix].rotation = Vector3(elbow,0,0)

func plant_feet() -> void:
	if steps:
		steps.plant(self,_body,_joints,walk_weight)
	else:
		Stride.plant(_joints,_body.position,_cycle,walk_weight)

func _monster(t: float, speed: float, draw: float, slash: float, hurt: float, defend: bool, travel: float) -> void:
	if _joints.has("jaw"):
		Monsters.Mammal.pose(_kind,_body,_head,_tail,_joints,t,speed,draw,slash,hurt,travel)
		return
	var furry := _kind in ["wyrm","crawler"]
	var wing := _kind in ["imp","sprite","siren","spore","clock","bird"]
	var airborne := wing or _kind in ["jelly","wraith"]
	var gelatin := _kind in ["slime","toad","jelly"]
	var stride := t*(12.6 if furry else 7.65)
	var breath := sin(t*3.0)
	var hop := maxf(0.0,sin(t*8.8))*speed
	var lift := (0.123*breath if airborne else (0.24*hop if gelatin else absf(sin(stride))*speed*0.027))
	var posture := draw*0.146+hurt*0.113
	var squash := posture+(0.072*breath-0.135*hop if gelatin else 0.012*breath)
	_body.scale = Vector3(1.0+squash*0.45,1.0-squash,1.0+squash*0.36)
	_body.position = _origin+Vector3(0,lift-_origin.y*squash+0.055*slash,0.22*slash-0.111*draw-0.197*hurt)
	_body.rotation = Vector3((0.10 if furry else -0.09)*draw+0.19*slash-0.21*hurt,0.047*breath+0.17*draw-0.21*slash,0.22*hurt)
	if _head:
		_head.rotation = Vector3(-0.024+sin(t*2.18)*0.045-draw*0.24+slash*0.22-hurt*0.52,0.129*sin(t*1.67)*(1.0-speed),hurt*0.21)
	if _tail:
		_tail.rotation = Vector3(0.16+0.19*breath-0.22*draw,0.35*sin(t*4.5),0)
	for side: float in [-1.0,1.0]:
		var suffix := "_l" if side<0 else "_r"
		var arm: MeshInstance3D = _joints.get("arm"+suffix)
		var leg: MeshInstance3D = _joints.get("leg"+suffix)
		var swing := side*speed*sin(stride)
		if leg:
			leg.rotation = Vector3(-swing*0.4+draw*0.2-0.31*slash,0,side*0.036)
		if arm:
			if furry:
				arm.rotation = Vector3(swing*0.44+draw*0.25-slash*0.64,0,0)
			elif wing:
				arm.rotation = Vector3(0.18*sin(t*12.4),side*0.28*cos(t*13.1),side*(0.47*sin(t*13.1)+draw*0.53))
			else:
				var forward := draw*1.73+0.71*slash if side>0 else draw*0.41
				if defend:
					forward = 0.62 if side<0 else 1.01
				arm.rotation = Vector3(swing*0.37-forward-0.67*hurt,-0.21*slash,side*(0.03+0.25*draw+0.31*hurt))

func _settle(t: float, phase: float) -> void:
	var lower := smoothstep(0.0,1.0,phase)
	_body.position = _origin.lerp(Vector3(0,0.559,0),lower)
	_body.rotation = Vector3(0.093*lower+0.24*sin(lower*PI),0.02*lower,0)
	_head.rotation = Vector3(0.118*lower,0,0)
	_joints.spoon.visible = false
	_joints.cup.visible = false
	for side: float in [-1.,1.]:
		var suffix := "_l" if side<0 else "_r"
		_joints["leg"+suffix].rotation = Vector3(-1.67*lower,0,0)
		_joints["shin"+suffix].rotation = Vector3(1.63*lower,0,0)
		_joints["arm"+suffix].rotation = Vector3(-0.52*lower,side*0.17,side*0.12)
		_joints["wrist"+suffix].rotation = Vector3(-0.21-1.38*lower,0,0)
	if phase>=1.0: _dine(t,"sit",0)

func _dine(t: float, action: String, phase: float) -> void:
	# The table and bowl positions match prop_interiors. Keep the scoop in the
	# bowl as the diner leans, then bring the utensil up to the moving mouth.
	var eating := action=="eat"
	var drinking := action=="drink"
	var lift := 0.0
	if eating or drinking:
		lift = smoothstep(0.09,0.39,phase)*(1.0-smoothstep(0.66,0.96,phase))
	# Look up to a neighbour between bites. Tip the head further back to
	# drink and swallow in two short beats, keeping the rim on the mouth.
	var glance := smoothstep(0.1,0.92,sin(t*1.37)) if action=="sit" else 0.0
	var sip := lift if drinking else 0.0
	var swallow := sin(phase*PI*12.0)*lift
	_body.position = Vector3(0,0.559+0.005*sin(t*2.2),0)
	_body.rotation = Vector3(0.093-0.086*lift-0.06*sip,0.02+0.12*glance,0)
	_body.scale = Vector3.ONE
	_head.rotation = Vector3(0.118-0.15*lift-0.23*sip+0.032*swallow-0.16*glance,
			0.04*sin(t*1.7)+0.54*glance*cos(t*0.64),0.032*sin(t*2.2)-0.08*glance)
	for s: String in ["_l","_r"]:
		_joints["leg"+s].rotation = Vector3(-1.67,0,0)
		_joints["shin"+s].rotation = Vector3(1.63,0,0)
	_joints.arm_l.rotation = Vector3(-0.52-0.27*glance,-0.17,-0.12-0.24*glance)
	_joints.wrist_l.rotation = Vector3(-1.59-0.56*glance,0,0)
	var lip: Vector3 = _head.transform*Vector3(0,-0.077,0.208)
	var bowl: Vector3 = _body.transform.affine_inverse()*Vector3(-0.015,0.926,0.527)
	var cup_at: Vector3 = _body.transform.affine_inverse()*Vector3(0.294,0.785,0.514)
	var cup: MeshInstance3D = _joints.cup
	var spoon: MeshInstance3D = _joints.spoon
	cup.visible = true
	spoon.visible = eating
	cup.rotation = -_body.rotation+Vector3(sip*(0.87+0.045*swallow),0,0)
	cup.position = (cup_at-cup.basis*Vector3(0,-0.318,0.095)).lerp(lip-cup.basis*CUP_LIP,sip)
	cup.position.y += 0.073*sin(sip*PI)
	var hand := Vector3(0.256,0.348,0.315)
	if drinking:
		hand = cup.transform*GRIP
	elif eating:
		var tip := bowl.lerp(lip,lift)+Vector3(0,0.066*sin(lift*PI),0)
		var direction := Vector3(-0.655,-0.4,0.699).lerp(Vector3(-0.8,0.51,-0.32),lift).normalized()
		spoon.quaternion = Quaternion((SPOON_POINT-GRIP).normalized(),direction)
		spoon.position = tip-spoon.basis*SPOON_POINT
		hand = spoon.transform*GRIP
	_reach(hand)

func occupation(role: String, t: float, still: bool) -> void:
	if role.is_empty():
		if is_instance_valid(work): work.hide()
		return
	if not is_instance_valid(work):
		work = Jobs.new()
		work.name = "Occupation"
		add_child(work)
	work.show()
	work.act(self,role,t,still)

func _reach(point: Vector3, side: int = 1) -> void:
	var arm: MeshInstance3D = _joints.arm_r if side>0 else _joints.arm_l
	var wrist: MeshInstance3D = _joints.wrist_r if side>0 else _joints.wrist_l
	var axis := point-arm.position
	var distance := clampf(axis.length(),0.045,0.294+GRIP.length()-0.001)
	axis = axis.normalized()
	var along := (0.294*0.294-GRIP.length_squared()+distance*distance)/(2.0*distance)
	var elbow := axis*along+Vector3(0.31*side,-0.98,-0.47).slide(axis).normalized()*sqrt(maxf(0,0.294*0.294-along*along))
	arm.quaternion = Quaternion(Vector3.DOWN,elbow.normalized())
	wrist.quaternion = Quaternion(GRIP.normalized(),arm.quaternion.inverse()*(axis*distance-elbow).normalized())
