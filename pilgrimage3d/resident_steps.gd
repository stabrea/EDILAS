extends RefCounted
## Street footfalls in the parent coordinate system. Store the planted boot
## independently of the turning torso and only move the boot taking a step.
const Leg = preload("res://pilgrimage3d/resident_stride.gd")
const MAX_REACH := Leg.THIGH+Leg.CALF-.001
var _mark: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _yaw: Array[float] = [0.,0.]
var _source := Vector3.ZERO
var _from_angle := 0.
var _destination := Vector3.ZERO
var _end_angle := 0.
var _swing := -1
var _last := -1
var _age := 0.
var _period := .2
var _new := true
var _arc := 0.
var cycle := 0.

# Translation of the world origin preserves the stance and the arc of
# the airborne foot when the camera follows the player across a doorway.
func rebase(shift:Vector3) -> void:
	if _new:return
	for i in 2:_mark[i]+=shift
	_source+=shift
	_destination+=shift

func _rest(actor:Node3D, i:int, pace:float) -> Vector3:
	return actor.position+actor.basis.x*(i*2-1)*lerpf(.136,.10,pace)+Vector3.UP*Leg.ANKLE

func advance(actor:Node3D, delta:Vector2, dt:float) -> void:
	var yaw:=actor.rotation.y
	# A corrected position when the player squeezes past a resident can
	# be larger than a normal step. Never extrapolate that shove as a run.
	var velocity:=(Vector3(delta.x,0,delta.y)/dt).limit_length(2.45)
	var pace:=clampf(velocity.length()/1.65,0.,1.)
	if _new:
		for i in 2:
			_mark[i]=_rest(actor,i,0.)-Vector3(delta.x,0,delta.y)
			_yaw[i]=yaw+(i*2-1)*.115
		_new=false
	if _swing<0:
		# A shorter first step picks up the unloaded foot from a quiet stance.
		var travel:=velocity.length()
		var duration:=minf(.24,.33/maxf(.1,travel))
		var forward:=velocity*duration*.5
		var left:=_rest(actor,0,pace)+forward-_mark[0]
		var right:=_rest(actor,1,pace)+forward-_mark[1]
		if maxf(left.length_squared(),right.length_squared())<.0036:
			_last=-1
			return
		_swing=1-_last if _last>=0 and travel>.3 else int(right.length_squared()>left.length_squared())
		_period=duration*(.52 if _last<0 and travel>.35 else 1.)
		_source=_mark[_swing]
		_from_angle=_yaw[_swing]
		_destination=_rest(actor,_swing,pace)+velocity*_period+forward
		_end_angle=yaw+(_swing*2-1)*(.115-.071*pace)
		_age=0.
	_age=minf(_period,_age+dt)
	var progress:=_age/_period
	# Adjust the landing if the resident stops or turns during the swing.
	var desired:=_rest(actor,_swing,pace)+velocity*(_period-_age+.10)
	var adapt:=1.-exp(-dt*13.*(1.-smoothstep(.63,.98,progress)))
	_destination=_destination.lerp(desired,adapt)
	_end_angle=lerp_angle(_end_angle,yaw+(_swing*2-1)*(.115-.071*pace),adapt)
	var blend:=smoothstep(0.,1.,progress)
	var arc:=sin(PI*progress)
	_arc=arc*arc
	var rise:=clampf(_source.distance_to(_destination)*.16,.023,.073)*_arc
	_mark[_swing]=_source.lerp(_destination,blend)+Vector3.UP*rise
	_yaw[_swing]=lerp_angle(_from_angle,_end_angle,blend)
	cycle=(.11 if _swing==0 else .61)+.5*progress
	if progress>=1.:
		_last=_swing
		_swing=-1

func plant(actor:Node3D, torso:Node3D, joints:Dictionary, pace:float) -> void:
	# Both leg chains have fixed lengths. Soften the knees by lowering
	# the pelvis just enough to keep the loaded boot on the pavement.
	var inverse:=actor.transform.affine_inverse()
	var left:=inverse*_mark[0]
	var right:=inverse*_mark[1]
	var twist:=.025*cos(TAU*(cycle-.025))*pace
	var hip:=Vector3(.099,0,twist)
	var y:=torso.position.y
	y=minf(y,_limit(torso.position-hip,left))
	y=minf(y,_limit(torso.position+hip,right))
	torso.position.y=maxf(torso.position.y-.079,y)
	for i in 2:
		var side:=float(i*2-1)
		var lean:=.11*_arc if _swing==i else 0.
		var angle:=_yaw[i]-actor.rotation.y
		var basis:=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,lean)
		Leg.solve(joints,"_l" if i==0 else "_r",torso.position+hip*side,left if i==0 else right,basis,side)

static func _limit(hip:Vector3, ankle:Vector3) -> float:
	var distance:=Vector2(hip.x-ankle.x,hip.z-ankle.z)
	return ankle.y+sqrt(maxf(.01,MAX_REACH*MAX_REACH-distance.length_squared()))
