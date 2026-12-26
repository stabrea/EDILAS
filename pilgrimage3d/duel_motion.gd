extends "res://pilgrimage3d/hero_gait.gd"
## Overlay for armed footwork. Sample the same stride and two-link leg solver
## as exploration, but keep the chest facing the opponent on a retreat.
const Hero = preload("res://pilgrimage3d/hero.gd")
var _backward := false
var _blocked_at := -1.0
var _connected := false
var _stance: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]

# Prepare, hold the line long enough to read it, then drive off the back foot.
# 0.55 is the rig's point of contact. Keep it on the first strike tick.
static func rival_phase(a: Dictionary, t: float) -> float:
	match a.state:
		"tell":
			var release := 0.82 if a.move in ["lunge","brace","echo"] else 0.86
			return 0.30*smoothstep(0.0,0.52,t)+0.045*smoothstep(0.52,release,t)+0.205*smoothstep(release,1.0,t)
		"strike":
			return 0.55+0.205*(1.0-pow(1.0-t,2.0))
		"rest":
			var elapsed: float = a.span-a.until
			if a.counter>0:
				# A successful parry skips straight from tell to rest.
				return 0.55+0.45*smoothstep(0.0,0.32,elapsed)
			return 0.755+0.245*smoothstep(0.0,0.31,elapsed)
	return 1.0

static func _pulse(age: float, peak: float, end: float) -> float:
	return smoothstep(0.0,peak,age)-smoothstep(peak,end,age)

# Set a blade direction in the fighter's axes. Never translate the hilt
# out of the fist or inherit an extra twist from the elbow.
static func _edge(actor: Hero, angles: Vector3, amount: float) -> void:
	var arm := actor._body.basis*actor._shoulders[0].basis*actor._elbows[0].basis
	var wrist := actor._hands[0]
	wrist.basis = wrist.basis.slerp(arm.transposed()*Basis.from_euler(angles),amount)

# Enter and leave a cut through the same low guard. The base attack rig
# carries the arm at the side at either endpoint, so it would otherwise
# jump when the action flag changes to or from idle.
static func _ready(actor: Hero, weight: float) -> void:
	if weight<=0.0: return
	var breath := actor._travel_breath
	actor._body.rotation.y = lerpf(actor._body.rotation.y,-0.19,weight)
	actor._shoulders[0].rotation = actor._shoulders[0].rotation.lerp(Vector3(-0.24+0.024*breath,0.16,-0.21),weight)
	actor._elbows[0].rotation.x = lerpf(actor._elbows[0].rotation.x,-1.16,weight)
	actor._shoulders[1].rotation = actor._shoulders[1].rotation.lerp(Vector3(-0.25,-0.48,0.39),weight)
	actor._elbows[1].rotation.x = lerpf(actor._elbows[1].rotation.x,-1.09,weight)
	_edge(actor,Vector3(-0.39+0.038*breath,0.31,0.44),weight)

static func _technique(actor: Hero, move: String, t: float) -> void:
	var cock := smoothstep(0.0,0.30,t)
	var push := smoothstep(0.32,0.55,t)
	var finish := smoothstep(0.55,0.75,t)
	var mix := cock*(1.0-smoothstep(0.75,1.0,t))
	var shoulder := actor._shoulders[0]
	var elbow := actor._elbows[0]
	if move in ["lunge","thrust"]:
		# Chamber by the ribs. Extend the elbow last, then pull the
		# point back along its line instead of finishing with a cut.
		var reach := push-0.22*finish
		shoulder.rotation = shoulder.rotation.lerp(Vector3(0.29-1.84*reach,-0.06, -0.24+0.16*reach),mix)
		elbow.rotation.x = lerpf(elbow.rotation.x,-1.95+1.79*reach,mix)
		actor._body.rotation.y = lerpf(actor._body.rotation.y,-0.43+0.88*push,mix)
		_edge(actor,Vector3(-0.17+0.20*push,0.33-0.31*push,0.74),mix)
	elif move=="highcut":
		# A duckable horizontal cut must clear the ducking silhouette.
		shoulder.rotation.x -= 0.33*mix
		actor._body.rotation.x -= 0.15*push*mix
		_edge(actor,Vector3(-0.19,1.24*(2.0*smoothstep(0.37,0.73,t)-1.0),1.17),mix)
	elif move=="brace":
		# Lead the rush with the free forearm, sword tucked to the side.
		actor._shoulders[1].rotation = actor._shoulders[1].rotation.lerp(Vector3(-0.95-0.37*push,-0.38,0.23),mix)
		actor._elbows[1].rotation.x = lerpf(actor._elbows[1].rotation.x,-1.52,mix)
		shoulder.rotation = shoulder.rotation.lerp(Vector3(0.41,-0.22,-0.32),mix)
		elbow.rotation.x = lerpf(elbow.rotation.x,-1.04,mix)
		actor._body.rotation.y = lerpf(actor._body.rotation.y,-0.38,mix)
		_edge(actor,Vector3(-0.56,-0.44,0.32),mix)

func _footwork(actor: Hero, t: float, attack: float, recoil: float, travel: float) -> void:
	var hip := actor._root
	var heavy := actor._strike_kind=="heavy"
	var step := smoothstep(0.19,0.51,t)-smoothstep(0.76,1.0,t)
	var shift := smoothstep(0.27,0.52,t)-smoothstep(0.65,0.94,t)
	hip.position.x += (-0.045*shift+0.024*recoil)*(1.0-travel)
	hip.position.y = minf(hip.position.y,0.843-0.043*attack-0.071*recoil)
	# Keep the pelvis under both hip sockets even at maximum extension.
	# Never stretch the leg to push a boot through the floor.
	for i in 2:
		var side := 2.0*i-1.0
		var lead := step if i==0 else 0.0
		var toe := side*(0.10 if i==0 else 0.41)
		var anchor := Vector3(side*actor._width*0.154,SOLE+0.064*sin(PI*lead),-side*0.205)
		anchor.z += lead*(0.26 if heavy else 0.184)
		var target := Transform3D(Basis(Vector3.UP,toe),anchor)
		if travel>0:
			var stride := _foot[i]
			if _backward:
				stride.origin.z *= -1
				stride.basis = Basis.from_euler(stride.basis.get_euler()*Vector3(-1,1,1))
			target = target.interpolate_with(stride,travel)
		_stance[i] = target
		var gap := target.origin-hip.transform*actor._thighs[i].position
		var height := sqrt(maxf(0.0,REACH*REACH-gap.x*gap.x-gap.z*gap.z))
		hip.position.y = minf(hip.position.y,target.origin.y+height)
	for i in 2:
		var stride := _foot[i]
		_foot[i] = _stance[i]
		_leg(actor,i,2.0*i-1.0)
		_foot[i] = stride

func pose(actor: Hero, a: Dictionary, rival: bool, action: String, t: float, quiet: bool) -> void:
	var time: float = a.time
	# The simulation can clear and set connected inside a single tick
	# when consecutive strikes land. Only count the active contact window.
	var contact: bool = a.connected and (a.state=="strike" or a.counter>0)
	if _time<0 or time<_time or time-_time>0.25:
		_blocked_at = -1.0
		_connected = contact
	if not rival and contact and not _connected and a.guard and a.hurt<=0 and a.iframes<=0:
		_blocked_at = time
	_connected = contact
	if action in ["death","jump","dodge"] or actor._crouch>0.0 or (not rival and not a.grounded):
		reset()
		return
	var cut := action=="attack" and actor._weapon_name in ["sword","axe"]
	var swing := t if cut else 0.0
	var load := smoothstep(0.0,0.30,swing)-smoothstep(0.71,1.0,swing)
	if actor._weapon_name in ["sword","axe"] and action in ["idle","walk","attack"]:
		var release := smoothstep(0.0,0.115,time-actor._guard_time)
		_ready(actor,(1.0-load)*release)
	var recoil := 0.0
	if rival:
		var age := 0.34-float(a.hit)
		var force := 0.22 if a.state in ["tell","strike"] else 1.0
		if a.stunned>0: force = 1.0
		if a.counter>0: force *= 1.32
		recoil = _pulse(age,0.068,0.33)*force*(0.49 if quiet else 1.0)
		if cut: _technique(actor,a.move,t)
		actor._root.position.z -= 0.118*recoil
		actor._body.rotation += Vector3(-0.28,-0.26,0.117)*recoil
		actor._head.rotation.x -= 0.175*_pulse(age,0.033,0.20)*force*(0.49 if quiet else 1.0)
		actor._shoulders[0].rotation.z -= 0.28*recoil
		actor._cape.rotation.x += 0.25*recoil
	elif action=="guard":
		recoil = _pulse(time-_blocked_at,0.048,0.195)*(0.5 if quiet else 1.0)
		actor._root.position.z -= 0.077*recoil
		actor._body.rotation.x -= 0.136*recoil
		actor._elbows[0].rotation.x -= 0.18*recoil

	# Convert arena travel to a straight local track. Ignore visual lane
	# separation at a pass and the opponent's larger model scale.
	var lane := actor.position.x/actor.scale.x
	var facing: float = a.face_boss if rival else a.facing
	if action=="walk" or (not rival and a.moving):
		_backward = not rival and a.vx*facing<0
	if rival and action=="attack" and a.move in ["lunge","brace","anvil","echo","step","fold"]:
		# The action already contains the take-off and landing.
		reset()
	advance(time,Transform3D(Basis(Vector3.UP,facing*PI*0.5),Vector3(-lane if _backward else lane,0,0)),actor._width,quiet)
	var travel := drive*(1.0-load)
	_footwork(actor,swing,load,recoil,travel)
