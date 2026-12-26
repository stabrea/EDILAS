extends SceneTree
## Check the source samples, cycle seam and the final rig after retargeting.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Capture = preload("res://pilgrimage3d/travel_capture.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<=8: printerr("FAIL travel capture ",detail)

func samples() -> void:
	check(Capture.sample(Capture.HIP,0,0).is_equal_approx(Vector4(0.0016,-0.0208,-0.0907,0.0770)),"walk reference")
	check(Capture.sample(Capture.TORSO,0.25,1).is_equal_approx(Vector4(0.0364,-0.0116,-0.0098,-0.0435)),"running left support")
	check(Capture.sample(Capture.ARMS,0,0).is_equal_approx(Vector4(-0.2687,-0.2929,0.2100,0.1971)),"independent arms")
	for channel in Capture.CHANNELS:
		for speed: float in [0.0,0.5,1.0]:
			var a := Capture.sample(channel,0.9999,speed)
			var b := Capture.sample(channel,0.0,speed)
			var c := Capture.sample(channel,0.0001,speed)
			check((b-a).length()<0.001 and (c-b).length()<0.001,"no pop at seam")
			check(((b-a)-(c-b)).length()<0.00001,"velocity through seam")
		for k in 48:
			var phase := k/48.0
			var walk := Capture.sample(channel,phase,0)
			var jog := Capture.sample(channel,phase,1)
			var blend := Capture.sample(channel,phase,0.5)
			check(blend.distance_to(walk.lerp(jog,0.5))<0.00001,"continuous pace change")

func rig() -> void:
	var hero := Hero.new()
	root.add_child(hero)
	hero.configure(Hero.Appearance.preset(0),false)
	var gait := hero._gait
	gait.advance(0,hero.transform,hero._width,false)
	for speed: float in [0.0,0.5,1.0]:
		gait.drive = 1.0
		gait.run = speed
		var twist := 0.0
		var swing := 0.0
		for k in 48:
			gait.phase = k/48.0
			hero.pose(0,1,"walk",0.5)
			gait.apply(hero,0,0,0,false,false)
			var torso := hero._body.global_basis.get_euler()
			var yaw := cos(gait.phase*TAU-0.12)*(0.091+0.062*speed)
			var capture := Capture.sample(Capture.TORSO,gait.phase,speed)
			check(absf(torso.y-lerpf(yaw,capture.y,0.78))<0.0001,"captured shoulder rotation on rig")
			twist += hero._root.rotation.y*torso.y
			swing += (hero._hands[0].global_position.z-hero._hands[1].global_position.z)*cos(gait.phase*TAU)
			for i in 2:
				var boot := hero._feet[i].global_transform
				check(boot.origin.distance_to(gait._foot[i].origin)<0.0001,"boot target unchanged")
				check(boot.basis.is_equal_approx(gait._foot[i].basis),"boot orientation unchanged")
		check(twist<0.0 and swing>0.0,"shoulders and hands counter the loaded leg")
		print("Run blend ",speed,", integrated twist ",twist,", opposing hand travel ",swing)
	hero.pose(0,1,"walk",0.5)
	var grasp := hero._shoulders[0].rotation
	gait.apply(hero,0,0,0,false,true)
	check(grasp.is_equal_approx(hero._shoulders[0].rotation),"weapon arm retains pose")
	gait.drive = 0
	gait.apply(hero,0,0,0,false,false)
	check(hero._body.global_basis.is_equal_approx(Basis.IDENTITY),"no residual motion at rest")
	hero.free()

func run() -> void:
	samples()
	rig()
	print("Travel capture ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
