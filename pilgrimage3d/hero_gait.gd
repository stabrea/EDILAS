extends RefCounted
## One independent travel cycle per pilgrim. Coordinates use +Z forward, with
## the floor at y=0. Pose is visual only, including through a change of course.
const Capture = preload("res://pilgrimage3d/travel_capture.gd")
const SOLE := 0.111
const TOE := 0.214
const HEEL := -0.088
const REACH := 0.812
var phase := 0.25
var turn := 0.0
var drive := 0.0
var run := 0.0
var sprint := 0.0
var brake := 0.0
var settling := 1.0
var _time := -1.0
var _last := Vector3.ZERO
var _yaw := 0.0
var _pace := 0.0
var _moving := false
var _foot: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _landing: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _fixed: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _release: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _planted: Array[bool] = [false,false]
var _first := 0
var _effort := 0.0

func reset() -> void:
	_time = -1.0

# Same-foot distance. Slow, ordinary and brisk walks have overlapping
# support. Above a jog, longer aerial recovery replaces double support.
static func stride_length(speed: float) -> float:
	if speed<1.0: return lerpf(0.42,1.18,speed)
	if speed<1.32: return lerpf(1.18,1.35,(speed-1.0)/0.32)
	if speed<1.87: return lerpf(1.35,1.59,(speed-1.32)/0.55)
	return minf(2.84,1.59+0.32*(speed-1.87))

static func _rest(side: float, width: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,side*0.115),Vector3(side*0.13*width,SOLE,-side*0.047))

func _step(i: int, side: float, width: float, travel: float, frame: Transform3D) -> void:
	# Phase zero is mid-stance on this leg. A heel rolls flat and then
	# lifts around the toe. The contact point stays fixed during the roll.
	var q := fposmod(phase-side*0.25+0.5,1.0)-0.5
	var brisk := clampf((_pace-1.0)/0.87,0,1)
	var on := lerpf(0.296-0.026*brisk,0.146,run)-0.016*sprint
	var off := lerpf(0.331-0.016*brisk,0.162,run)-0.019*sprint
	var ground := q>=-on and q<=off
	var toe := 0.48+0.09*run+0.08*sprint
	var heel := -0.235+0.125*run
	var roll := heel*(1.0-smoothstep(-on,-on*0.60,q))+toe*smoothstep(0.53*off,off,q)
	var lift := 0.0
	var z := -q*travel
	var out := 0.0
	var release := 0.0
	if not ground:
		var swing := 1.0-on-off
		var u := (fposmod(q,1.0)-off)/swing
		# Cubic Hermite return. Both ends match the backward velocity of
		# stance, so the limb doesn't reverse abruptly at toe-off.
		var arc := sin(PI*u)
		z = travel*(smoothstep(0.0,1.0,u)-off-u*swing)
		# Keep the knee soft as the ankle comes through and unfolds.
		z += (0.035+0.054*run)*arc*sin(TAU*u)
		release = smoothstep(0.0,0.42,u)
		lift = arc*arc*(0.063+0.104*run+0.09*sprint)*(1.0+0.48*sin(TAU*u))
		roll = lerpf(toe,heel,smoothstep(0.16,0.79,u))+arc*arc*(0.16+0.29*run)*sin(TAU*u)
		out = arc*arc*(0.022+0.013*run)
	var shoe := Basis(Vector3.UP,side*(0.085-0.055*run))
	var flat := Transform3D(shoe,Vector3(side*(0.097*width+out),SOLE,z))
	if ground:
		if not _planted[i]:
			_fixed[i] = frame*flat
		var lock := frame.inverse()*_fixed[i]
		# A reversal or a sharp corner can put the old footprint across
		# the other leg. Release it before the knee has to cross over.
		var hold := smoothstep(0.012,0.065,side*lock.origin.x)
		hold *= 1.0-smoothstep(0.108,0.22,lock.origin.distance_to(flat.origin))
		var contact := flat.interpolate_with(lock,hold)
		_release[i] = flat.inverse()*contact
		flat = contact
	elif release<1.0:
		# Carry the corner offset into swing, then recover the new heading.
		flat *= _release[i].interpolate_with(Transform3D.IDENTITY,release)
	_planted[i] = ground
	var pivot := Vector3(0,-SOLE,TOE if roll>0.0 else HEEL)
	var tipped := flat.basis*Basis(Vector3.RIGHT,roll)
	var ankle := flat.origin+flat.basis*pivot-tipped*pivot+Vector3.UP*lift
	var target := Transform3D(tipped,ankle)
	if drive<1.0 and not ground:
		target = _landing[i].interpolate_with(target,drive)
	_foot[i] = target

func advance(time: float, frame: Transform3D, width: float, still: bool) -> void:
	var dt := time-_time
	var delta := frame.origin-_last
	delta.y = 0.0
	var yaw := frame.basis.get_euler().y
	var distance := delta.length()
	var angle := angle_difference(_yaw,yaw)
	if _time<0 or dt<0 or dt>0.25 or distance>maxf(0.2,dt*11.0):
		phase = 0.25
		turn = 0.0
		drive = 0.0
		brake = 0.0
		_pace = 0.0
		_moving = false
		settling = 1.0
		for i in 2:
			_planted[i] = false
			_release[i] = Transform3D.IDENTITY
			_foot[i] = _rest(2.0*i-1.0,width)
			_landing[i] = _foot[i]
	elif dt>0:
		turn = 0.0 if still else lerpf(turn,clampf(angle/(dt*5.1),-1,1),1.0-exp(-15.0*dt))
		if distance>0.0001:
			var measured := minf(9.0,distance/dt)
			if not _moving:
				_pace = measured
				for i in 2:
					_landing[i] = _foot[i]
					_release[i] = Transform3D.IDENTITY
			_pace = lerpf(_pace,measured,1.0-exp(-13.0*dt))
			run = smoothstep(1.87,3.54,_pace)
			sprint = smoothstep(4.1,5.412,_pace)
			drive = move_toward(drive,1.0,dt*8.0)
			settling = 0.0
			brake = move_toward(brake,0.0,dt*8.0)
			var travel := stride_length(_pace)
			phase = fposmod(phase+distance/travel,1.0)
			for i in 2:
				_step(i,2.0*i-1.0,width,travel,frame)
			_moving = true
		else:
			if _moving or (settling>=1.0 and absf(angle)>0.006 and not still):
				_first = 0 if _foot[0].origin.y>_foot[1].origin.y else 1
				if not _moving: _first = 1 if angle>0 else 0
				for i in 2:
					_landing[i] = _foot[i]
					_fixed[i] = Transform3D(Basis(Vector3.UP,_yaw),_last)*_foot[i]
					_planted[i] = false
				_effort = drive
				settling = 0.0
			_moving = false
			settling = 1.0 if still else move_toward(settling,1.0,dt/0.29)
			drive = _effort*(1.0-smoothstep(0.0,0.87,settling))
			brake = _effort*sin(PI*settling)
			# Set the raised foot down first. The supporting foot then
			# takes a short closing step instead of skating back to rest.
			for i in 2:
				var u := smoothstep(0.0,0.54,settling) if i==_first else smoothstep(0.45,1.0,settling)
				var foot := frame.inverse()*_fixed[i] if settling<1.0 else _landing[i]
				_foot[i] = foot.interpolate_with(_rest(2.0*i-1.0,width),u)
				_foot[i].origin.y += 0.043*sin(PI*u)
			if settling>=1.0:
				phase = 0.25 if _first==0 else 0.75
	_last = frame.origin
	_time = time
	_yaw = yaw

# The two shafts have fixed lengths. Solve in character space to allow
# the hips to turn and tip independently of the ground and knee pole.
func _leg(hero: Node3D, i: int, side: float) -> void:
	var pelvis: Transform3D = hero._root.transform
	var delta: Vector3 = _foot[i].origin-pelvis*hero._thighs[i].position
	var axis := delta.normalized()
	var pole := Vector3(side*0.10,0,1).slide(axis).normalized()
	var d := clampf(delta.length(),0.08,REACH)
	var upper: float = hero.UPPER
	var lower: float = hero.LOWER
	var along := (upper*upper-lower*lower+d*d)/(2.0*d)
	var knee := axis*along+pole*sqrt(maxf(0.0,upper*upper-along*along))
	var x := pole.cross(axis).normalized()
	var y := -knee.normalized()
	var shin_y := (knee-axis*d).normalized()
	var thigh := Basis(x,y,x.cross(y))
	var shin := Basis(x,shin_y,x.cross(shin_y))
	hero._thighs[i].basis = pelvis.basis.transposed()*thigh
	hero._knees[i].basis = thigh.transposed()*shin
	hero._feet[i].basis = shin.transposed()*_foot[i].basis

func apply(hero: Node3D, time: float, breath: float, heave: float, quiet: bool, armed: bool) -> void:
	var cycle := phase*TAU
	var sway := sin(cycle)*drive
	var yaw := cos(cycle-0.12)*drive
	var idle := 0.0 if quiet else (1.0-drive)*sin(time*1.15)
	var force := 0.55 if quiet else 1.0
	# Match the trial to the actual distance traveled, including changes
	# of pace. Only the leg solver decides where each boot lands.
	var load := Capture.sample(Capture.HIP,phase,run)*drive
	var trunk := Capture.sample(Capture.TORSO,phase,run)*drive
	var arms := Capture.sample(Capture.ARMS,phase,run)*drive
	var shift := lerpf((0.039-0.019*run)*sway,load.x,0.70)
	var hip := Vector3((0.011+0.013*idle)*(1.0-drive)+shift+turn*0.024,
		hero.HIP-0.007+0.004*breath-heave*(0.047-0.012*breath),0.036*brake)
	var rise := lerpf(-0.034*cos(cycle*2.0),0.034*cos(cycle*2.0-0.17),run)
	hip.y += drive*lerpf(-0.036,-0.061-0.013*sprint,run)-0.037*brake
	hip.y += lerpf(rise*drive,load.y,0.76)
	# Preserve the long field stride's hip lead as the measured jog
	# gives way to a faster run.
	var hip_yaw := lerpf(-0.147*yaw,load.z,0.8-0.36*run)
	var pelvis := Basis.from_euler(Vector3(0.025*drive+trunk.w*0.72,hip_yaw-0.09*turn,
		lerpf(0.052*sway,load.w,0.64)+0.011*idle))
	# Lower the center of mass when a heel reaches forward. Both legs
	# stay inside their reach, without stretching either shin or thigh.
	for i in 2:
		var joint: Vector3 = pelvis*hero._thighs[i].position
		var gap := _foot[i].origin-joint-hip
		var vertical := sqrt(maxf(0,REACH*REACH-gap.x*gap.x-gap.z*gap.z))
		hip.y = minf(hip.y,_foot[i].origin.y-joint.y+vertical)
	hero._root.transform = Transform3D(pelvis,hip)
	var lean := drive*(0.045+0.106*run+0.107*sprint)-0.067*brake+heave*(0.225-breath*0.073)
	lean += trunk.x*0.8
	var twist := lerpf((0.091+0.062*run)*yaw,trunk.y,0.78)
	var bank := lerpf(-0.046*sway,trunk.z,0.70)
	var torso := Basis.from_euler(Vector3(lean,twist+turn*0.095,
		force*(bank-0.15*turn)+0.008*idle))
	hero._body.basis = pelvis.transposed()*torso
	# Counter the trunk at the neck. Preserve facial animation and fatigue.
	var gaze := Basis.from_euler(Vector3(lean*0.31+breath*0.019+heave*0.078,
		turn*0.249+0.045*idle,-0.028*turn-0.01*sway))
	hero._head.basis = (torso.transposed()*gaze*hero._travel_expression).orthonormalized()
	hero._cape.rotation.y -= 0.24*turn
	hero._scarf.rotation.y -= 0.36*turn
	hero._cape.rotation.x += drive*0.16*sprint
	for i in 2:
		var side := 2.0*i-1.0
		_leg(hero,i,side)
		var swing := side*cos(cycle-0.23)*drive
		var delay := side*cos(cycle-0.56)*drive
		hero._shoulders[i].position.y += 0.012*swing-0.008*brake
		if armed and i==0: continue
		var upper := 0.126+0.028*breath+0.208*run*drive+0.067*sprint*drive
		var reach := swing*(0.382+0.263*run+0.146*sprint)
		var weight := 0.78-0.22*run-0.10*sprint
		upper += lerpf(reach,arms[i*2],weight)-0.171*brake
		var flex := -0.293-drive*(0.132+0.63*run+0.239*sprint)
		flex += lerpf(0.17*delay,arms[i*2+1],weight)
		var spread := 0.142+0.03*idle+0.061*drive+0.099*brake+maxf(-turn*side,0.0)*0.13
		hero._shoulders[i].rotation = Vector3(upper,-side*(0.075+0.12*drive),side*spread)
		hero._elbows[i].rotation = Vector3(flex,0,-side*(0.055+0.073*drive))
		hero._hands[i].rotation = Vector3(0.071*delay+0.05*breath,side*(0.146+0.099*swing),side*0.056)
