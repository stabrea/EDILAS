extends SceneTree
## Sample the actual animated joints, independently of the trail renderer.
const Hero = preload("res://pilgrimage3d/hero.gd")
const TIP := Hero.Hands.GRIP + Vector3.BACK*0.93
var checks := 0
var errors := 0
var actor := Hero.new()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors<=12: printerr("FAIL combat pose ", detail)

func tip() -> Vector3:
	return actor._weapon.global_transform*TIP

func sole(i: int) -> Vector3:
	return actor._feet[i].global_transform*Vector3(0,-0.111,0)

func swing(kind: String, speed: float, start: float) -> void:
	actor.set_strike_kind(kind)
	var previous := Vector3.ZERO
	var low := INF
	var jolt := 0.0
	var back := 0.0
	var front := 0.0
	var high := 0.0
	for i in 201:
		var t := i/200.0
		actor.pose(start+t*0.43,speed,"attack",t)
		var point := tip()
		low = minf(low,point.y)
		if i: jolt = maxf(jolt,previous.distance_to(point))
		previous = point
		check(point.is_finite() and actor.position==Vector3.ZERO,"rig stays on simulation anchor")
		if i==60:
			high = point.y
			if kind=="quick": check(point.x< -0.93 and point.y<1.83,"low horizontal load")
			else: check(high>2.04,"overhead load")
		if i==110:
			if kind=="drop":
				check(absf(point.x)<0.2 and point.y<0.20 and point.z>1.46,"descending target")
			else:
				check(absf(point.x)<0.2 and point.y>0.8 and point.z>1.61,"forward contact")
			check(sole(0).z-sole(1).z>0.48,"weight on extended front leg")
			front = sole(0).z
			back = sole(1).z
		if i in range(110,144):
			for foot in 2:
				check(absf(sole(foot).y)<0.009,"planted sole")
				check(absf(sole(foot).z-(back if foot else front))<0.009,"no foot skating")
		if i==142:
			if kind=="heavy": check(point.x>0.80 and high-point.y>1.85,"heavy cuts diagonally")
			if kind=="quick": check(point.x>1.0 and point.y>0.54,"quick blade clears hip")
			if kind=="drop": check(point.y<0.33 and point.z>1.2,"plunge rebound")
	check(jolt<0.13,"%s continuity %f"%[kind,jolt])
	check(low>0,"%s ground clearance %f"%[kind,low])
	if low<0.0 or jolt>0.13: print("TRACE ",kind," speed ",speed," clock ",start," min ",low," jump ",jolt)
	actor.pose(start+0.43,speed,"idle",0.0)
	check(previous.distance_to(tip())<0.002,"return to rest or running stride")

func guard_and_hit() -> void:
	actor.pose(1.0,0.0,"idle",0.0)
	var rest := tip()
	actor.pose(1.0,0.0,"guard",0.0)
	var guard := tip()
	check(guard.y>1.5 and guard.z>0.35,"parry raised immediately")
	actor.pose(1.1,0.0,"guard",1.0)
	check(tip().y>1.48 and tip().distance_to(guard)>0.1,"guard settles")
	var raised := tip()
	actor.pose(1.12,0.0,"idle",0.0)
	check(tip().distance_to(raised)<0.29,"release does not snap")
	actor.pose(1.25,0.0,"idle",0.0)
	check(tip().distance_to(rest)<0.11,"guard returns")
	var neck := actor._head.global_position
	actor.pose(1.3,0.0,"hit",0.19)
	check(actor._head.global_position.z<neck.z-0.26,"head recoils")
	actor.pose(1.45,0.0,"hit",1.0)
	check(actor._head.global_position.distance_to(neck)<0.04,"recover posture")

func run() -> void:
	root.add_child(actor)
	for i in Hero.Appearance.PRESETS.size():
		actor.configure(Hero.Appearance.preset(i),false)
		actor.equip("sword")
		for mode: String in ["quick","heavy","drop"]:
			swing(mode,0.0,0.0)
			for j in 8: swing(mode,1.0,0.07*j)
		guard_and_hit()
	actor.free()
	print("Strike pose ", checks," checks, ",errors," failures")
	quit(1 if errors else 0)
