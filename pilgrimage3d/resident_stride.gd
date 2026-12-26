extends RefCounted
## Coordinates relative to the travelling actor. Local +Z is forward.
## A step starts at heel strike. After toe-off the other leg bears the load.
const THIGH := .390
const CALF := .385
const ANKLE := .082
const STANCE := .61
const CYCLE := 1.32

static func plant(joints: Dictionary, pelvis: Vector3, cycle: float, weight: float) -> void:
	for side: float in [-1.,1.]:
		var suffix := "_l" if side<0 else "_r"
		var u := fposmod(cycle+(.5 if side<0 else 0.),1.)
		var swing := clampf((u-STANCE)/(1.-STANCE),0.,1.)
		var rise := sin(PI*swing)
		var roll := .44*smoothstep(.415,.62,u)*(1.-smoothstep(.65,.865,u))
		roll -= .19*(1.-smoothstep(.0,.096,u)+smoothstep(.835,.985,u))
		roll *= weight
		# Hold the heel, flat sole, then the toe at the same world mark.
		var pivot := .197 if roll>0. else -.083
		var y := ANKLE*cos(roll)+pivot*sin(roll)+.068*rise*rise*weight
		var z := (.284-u+smoothstep(0.,1.,swing))*CYCLE*weight
		z += pivot*(1.-cos(roll))+ANKLE*sin(roll)
		var pitch := Basis(Vector3.RIGHT,roll)
		var toe := Basis(Vector3.UP,side*(.115-.071*weight))*pitch
		var foot := Vector3(side*(.136-.044*weight+.015*rise*weight),y,z)
		var hip := pelvis+Vector3(side*.099,0,.025*cos(TAU*(u-.025))*weight)
		solve(joints,suffix,hip,foot,toe,side)

static func solve(joints: Dictionary, suffix: String, hip: Vector3, target: Vector3, sole: Basis, side: float) -> void:
	var upper: Node3D = joints["leg"+suffix]
	var lower: Node3D = joints["shin"+suffix]
	var shoe: Node3D = joints["foot"+suffix]
	var span := target-hip
	var axis := span.normalized()
	var d := clampf(span.length(),.02,THIGH+CALF-.0001)
	var along := (THIGH*THIGH-CALF*CALF+d*d)/(2.*d)
	var pole := Vector3(.14*side,0,1).slide(axis).normalized()
	var knee := axis*along+pole*sqrt(maxf(0.,THIGH*THIGH-along*along))
	var thigh := Basis(Quaternion(Vector3.DOWN,knee.normalized()))
	var shin := Basis(Quaternion(Vector3.DOWN,(axis*d-knee).normalized()))
	upper.transform = Transform3D(thigh,hip)
	lower.basis = thigh.transposed()*shin
	shoe.basis = shin.transposed()*sole

static func sit(joints: Dictionary, pelvis: Vector3, lower: float) -> void:
	for side: float in [-1.,1.]:
		var suffix := "_l" if side<0 else "_r"
		var hip := pelvis+Vector3(.099*side,-.064*lower,0)
		solve(joints,suffix,hip,Vector3(.136*side,ANKLE,.382*lower),Basis(Vector3.UP,.09*side),side)
