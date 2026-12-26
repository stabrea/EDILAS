extends Node3D
## The same piece of steel travels from the rack to the finished-sword tray.
## Derive every pose from elapsed world time so culling, loading and pausing
## never award items or leave a tool halfway through a different stage.
const Tools = preload("res://pilgrimage3d/job_tools.gd")
const PERIOD := 30.
const BEAT := 1.32
const CONTACT := .515
const HAMMER_END := 12.
const RACK := Vector3(-.53,0,-.04)
const BATH := Vector3(-.57,0,.682)
const FIRE := Vector3(.402,0,.838)
const STOCK := RACK+Vector3(-.116,.835,.055)
const HOT := FIRE+Vector3(-.166,.830,-.054)
const DIP := BATH+Vector3(0,.737,-.28)
const EDGE := Vector3(-.204,.825,.494)
const HELD := Vector3(-.043,-.0175,0)
const DISPLAY := Vector3(-.246,.815,.482)
# Bed the steel bevel and swollen grip on the bench at y=.815 together.
const HAMMER := Vector3(.415,.8514,.035)
const REST_TILT := .155
const STONE := Vector3(.321,.845,.194)
const HANDLE := Vector3(-.434,.831,.069)
const TONG_REST := Vector3(-.319,.825,.229)
const JAW := Vector3(0,0,.32)
const IDLE := Vector3(.115,1.018,.302)
const SWEEP := Vector3(.12,.979,.278)
var glove: MeshInstance3D
var _wrist: MeshInstance3D
var _rest_mesh: Mesh
var phase := ""
var heat := 0.
var blows := 0
var blade: MeshInstance3D
var hilt: MeshInstance3D
var stone: MeshInstance3D
var spare: MeshInstance3D
var fitting: MeshInstance3D
var completed: MeshInstance3D
var steam: Array[MeshInstance3D] = []
var ripple: MeshInstance3D
var metal: StandardMaterial3D

static func time(t: float, still: bool) -> float:
	return BEAT*.22 if still else fposmod(t,PERIOD)

func _prop(id: String, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = Tools.steel(0) if id=="blade" else Tools.mesh(id)
	part.position = at
	add_child(part)
	return part

func _init() -> void:
	name = "Swordsmith"
	glove = _prop("gauntlet")
	glove.hide()
	visibility_changed.connect(_on_visibility_changed)
	_prop("rack",RACK)
	_prop("trough",BATH)
	_prop("coals",FIRE)
	_prop("cradle",Vector3(DISPLAY.x,0,.728))
	_prop("bench",Vector3(.362,0,.162))
	for i in 4:
		var puff := _prop("steam")
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		steam.append(puff)
	ripple = _prop("ripple")
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade = _prop("blade")
	metal = blade.mesh.surface_get_material(0).duplicate()
	metal.emission_enabled = true
	metal.roughness = .31
	metal.metallic = .32
	blade.material_override = metal
	hilt = _prop("hilt")
	stone = _prop("whetstone")
	spare = _prop("blade",STOCK)
	fitting = _prop("hilt",HANDLE)
	completed = _prop("blade",DISPLAY)
	completed.mesh = Tools.steel(9)
	completed.rotation.y = -PI/2
	var mounted := _prop("hilt")
	mounted.reparent(completed,false)
	mounted.position = HELD

static func _arc(a: Vector3, b: Vector3, u: float, height: float) -> Vector3:
	return a.lerp(b,u)+Vector3.UP*(sin(PI*u)*height)

func _steel(t: float, tip: Vector3) -> void:
	# Clip changes happen on the hammer's contact frame, never on its upswing.
	blows = clampi(floori(t/BEAT-CONTACT)+1,0,9) if t<24. else 0
	var next := Tools.steel(blows)
	if blade.mesh!=next: blade.mesh = next
	var yaw := -.101
	var raise := 0.
	var roll := 0.
	var at := tip
	heat = 1.-.33*minf(1.,t/HAMMER_END)
	if t<=HAMMER_END:
		phase = "hammer"
	elif t<16.3:
		phase = "quench"
		var sweep := smoothstep(12.,13.2,t)
		var dip := smoothstep(13.2,13.7,t)
		var lift := smoothstep(15.,15.44,t)
		var back := smoothstep(15.44,16.3,t)
		var above := DIP+Vector3.UP*.182
		at = _arc(tip,above,sweep,.174)
		at.y -= .182*(dip-lift)
		if t>15.44: at = _arc(above,EDGE,back,.168)
		yaw = lerpf(yaw,-PI/2,sweep)
		yaw = lerpf(yaw,-.055,back)
		heat *= 1.-smoothstep(13.49,14.24,t)
	elif t<24.:
		phase = "sharpen" if t<20. else "fit" if t<21.3 else "inspect"
		heat = 0.
		var lift := smoothstep(21.3,22.,t)
		var lower := smoothstep(23.1,24.,t)
		var level := lift-lower
		at = EDGE.lerp(Vector3(-.156,1.195,.359),lift)
		at = at.lerp(DISPLAY,lower)
		yaw = lerpf(-.055,-PI/2,lower)
		raise = level*(.97+.166*sin(4.8*t))
		roll = level*(1.08+.5*sin(6.*t))
	else:
		phase = "stock" if t<26. else "heat"
		var lift := smoothstep(24.9,26.15,t)
		var back := smoothstep(28.93,30.,t)
		at = _arc(STOCK,HOT,lift,.264)
		if t>28.93: at = _arc(HOT,tip,back,.209)
		yaw = lerpf(-.358*lift,yaw,back)
		heat = smoothstep(26.1,28.85,t)
	blade.transform = Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,raise)*Basis(Vector3.RIGHT,roll),at)
	metal.albedo_color = Color.WHITE.lerp(Color("ff702a"),heat)
	metal.emission = Color("ff4e0b").lerp(Color("ffb83b"),heat)*heat*1.6
	spare.visible = t<24.
	completed.visible = t>=24. or t<21.3
	fitting.visible = t<20.6
	hilt.visible = t>=20.6 and t<24.
	if hilt.visible:
		var mount := smoothstep(20.6,21.3,t)
		hilt.basis = blade.basis
		hilt.position = _arc(HANDLE,blade.transform*HELD,mount,.112)

func _cool(t: float) -> void:
	ripple.visible = t>=13.49 and t<15.67
	if ripple.visible:
		var ring := fposmod(t-13.49,.73)
		ripple.scale = Vector3.ONE*(.31+ring)
		ripple.position = BATH+Vector3(0,.759,.046)
	for i in steam.size():
		var puff := steam[i]
		var age := t-13.49-i*.116
		puff.visible = age>=0. and age<1.77
		if not puff.visible: continue
		var u := fposmod(age,.885)/.885
		puff.scale = Vector3.ONE*(.06+1.48*sin(u*PI))
		puff.rotation.y = i*2.4+u
		puff.position = BATH+Vector3(-.112*u,.749+u*.509,-.212+i*.146)

func _tongs(actor: Node3D, tool: MeshInstance3D, target: Vector3) -> void:
	# Approach the workplace from the shoulder when the desired grip is
	# beyond reach. The closed jaws stay on the tang throughout the arc.
	var shoulder: Vector3 = actor._body.transform*actor._joints.arm_l.position
	var pull := target.direction_to(Vector3(-.203,maxf(.922,target.y+.096),.344))
	var line := target.direction_to(shoulder)
	var d := target.distance_to(shoulder)
	var limit := acos(clampf((d*d+.32*.32-.574*.574)/(.64*d),-1.,1.))
	if pull.angle_to(line)>limit: pull = line.slerp(pull,limit/line.angle_to(pull))
	tool.quaternion = Quaternion(Vector3.BACK,-pull)
	tool.position = target-tool.basis*JAW

func pose(job: Node3D, actor: Node3D, t: float, still: bool) -> void:
	var tip: Vector3 = job.STRIKE+Vector3(-.144,0,.002)
	_steel(t,tip)
	_cool(t)
	stone.position = STONE
	stone.rotation = Vector3.ZERO
	if t<=HAMMER_END or still: return
	job._tools.spark.hide()
	var body: MeshInstance3D = actor._body
	var head: MeshInstance3D = actor._head
	var turn := smoothstep(12.,13.,t)-smoothstep(15.2,16.2,t)
	var inspect := smoothstep(21.3,22.,t)-smoothstep(23.1,24.,t)
	var stock := smoothstep(23.3,24.7,t)-smoothstep(24.9,25.7,t)
	var lean := smoothstep(12.,12.7,t)-inspect-smoothstep(29.3,30.,t)
	var fire := smoothstep(25.65,26.14,t)-smoothstep(28.93,29.8,t)
	body.position += Vector3(.019,-.036,.013)+Vector3(-.052*turn+.121*fire,-.073,.063)*lean
	body.rotation.x = .157+.132*lean
	body.rotation.y = -.38*turn-.61*stock+.25*fire
	head.rotation.y = -.39*turn-.54*stock+.24*fire+.112*sin(2.72*t)
	head.rotation.x = .45+.084*lean-.451*inspect
	if actor._joints.has("foot_l"): actor.plant_feet()

	var hammer: MeshInstance3D = job._tools.hammer
	var parked := smoothstep(12.,12.79,t)-smoothstep(29.32,30.,t)
	hammer.position = _arc(SWEEP,HAMMER,parked,.112)
	hammer.rotation = Vector3(PI/2-REST_TILT*parked-.38*sin(PI*parked),0,0)
	var right := hammer.position
	if t>=12.79 and t<29.32:
		right = _arc(HAMMER,IDLE,smoothstep(12.79,13.29,t),.057)
		if t>=15.5:
			right = _arc(IDLE,STONE,smoothstep(15.5,16.,t),.079)
		if t>=16.:
			var rub := smoothstep(16.,16.5,t)-smoothstep(19.42,20.,t)
			var pass_at := .5+.5*sin((t-16.6)*TAU)
			var offset := Vector3(.139+.329*pass_at,.031-.008*pass_at,-.024)
			var contact := blade.transform*offset
			stone.position = _arc(STONE,contact,rub,.107)
			stone.rotation.x = -.177*rub
			right = stone.position
		if t>=20.:
			right = _arc(STONE,Vector3(.121,.873,.51),smoothstep(20.,20.47,t),.098)
			right = right.lerp(IDLE,smoothstep(21.15,21.44,t))
			right = _arc(right,HAMMER,smoothstep(28.71,29.32,t),.093)
	job._reach(actor,1,right)

	var tongs: MeshInstance3D = job._tools.tongs
	var left: Vector3
	_tongs(actor,tongs,EDGE if t>=20. and t<24.38 else blade.position)
	if t>=20. and t<24.9:
		var away := smoothstep(20.,20.4,t)-smoothstep(24.38,24.9,t)
		tongs.position = _arc(tongs.position,TONG_REST,away,.095)
		tongs.quaternion = tongs.quaternion.slerp(Quaternion(Vector3.BACK,Vector3.LEFT),away)
	left = tongs.position
	if t>=20.4 and t<20.6:
		left = tongs.position.lerp(HANDLE,smoothstep(20.4,20.6,t))
	elif hilt.visible:
		left = hilt.position
	elif t>=24. and t<24.38:
		left = _arc(completed.transform*HELD,tongs.position,smoothstep(24.,24.38,t),.096)
	job._reach(actor,-1,left)

func _on_visibility_changed() -> void:
	if not is_visible_in_tree(): _release()

func _release() -> void:
	if is_instance_valid(_wrist):
		_wrist.mesh = _rest_mesh
		_wrist = null
		_rest_mesh = null
		glove.hide()

func grip(actor: Node3D, hammer: MeshInstance3D, t: float) -> void:
	# The hammer sits on the bench during grinding. Give Garrett his normal
	# free hand back before the palm leaves it, including on schedule changes.
	var held := t<=12.79 or t>=29.32
	if not held:
		_release()
		return
	if not is_instance_valid(_wrist):
		_wrist = actor._joints.wrist_r
		_rest_mesh = _wrist.mesh
		_wrist.mesh = Tools.mesh("bracer")
	# Keep the thumb on the head side. The palm is seated against the
	# handle and the back of the glove tracks the forearm's radial angle.
	var elbow: Vector3 = actor._body.transform*actor._joints.arm_r.transform*_wrist.position
	var toward := hammer.transform.affine_inverse()*elbow
	var twist := clampf(atan2(-toward.x,-toward.z),-1.2,1.2)
	glove.transform = hammer.transform*Transform3D(Basis(Vector3.UP,twist),Vector3.ZERO)
	glove.show()
