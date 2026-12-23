extends SceneTree
## Pose and presentation only. No user records, physics or input.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Sweat = preload("res://pilgrimage3d/exertion.gd")
var count := 0
var failures := 0

class DropProbe extends "res://pilgrimage3d/exertion.gd":
	var beads: Array[Vector3] = []
	var radii: Array[Vector2] = []
	func _bead(bone: Transform3D, point: Vector3, tilt: float, width: float, height: float) -> void:
		if minf(width,height)<0.00065:
			return
		beads.append(point)
		radii.append(Vector2(width,height))
		super._bead(bone,point,tilt,width,height)

func test(ok: bool, label: String) -> void:
	count+=1
	if not ok:
		failures+=1
		if failures<=8:
			printerr("FAIL exertion ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hero := Hero.new()
	root.add_child(hero)
	var fx := DropProbe.new()
	hero._exertion = fx
	var session := 0
	for detail: bool in [false,true]:
		for preset: int in 4:
			for build: int in 3:
				for hood: int in 3:
					session+=1
					var look := Hero.Appearance.preset(preset)
					look.hood = hood
					look.body = build
					hero.configure(look,detail)
					hero.set_exertion(150,150,false,0,false,session)
					hero.pose(0,0,"idle",0)
					test(fx.heat==0 and fx.load_factor==0,"cold start and reset on new record")
					test(not is_instance_valid(fx.spray) or not fx.spray.visible,"no constant sweat")
					var base := hero._head.global_position
					var lowest := 2.0
					var highest := 0.0
					for i in 48:
						hero.set_exertion(6,150,true,1.0/24.0,false,session)
						fx.beads.clear()
						fx.radii.clear()
						hero.pose(i/24.0,0,"idle",0)
						if i<24: continue
						lowest = minf(lowest,hero._head.global_position.y)
						highest = maxf(highest,hero._head.global_position.y)
						test(hero._head.global_position.y<base.y,"posture responds to low stamina")
						test(fx.spray.visible and fx.spray.multimesh.visible_instance_count==fx.beads.size(),"visible batch")
						test(fx.spray.multimesh.visible_instance_count<=Sweat.LIMIT,"bounded bead count")
						for j: int in fx.beads.size():
							var p := fx.beads[j]
							test(p.is_finite() and fx.radii[j].is_finite() and fx.radii[j].x<=0.0161,"finite bead dimensions")
							if p.y<-0.09:
								test(absf(p.x)<0.03 and p.z<0.08 and p.y> -0.23,"forearm contour")
							elif p.y>0:
								test(p.z<0.13 and absf(p.x)<0.07 and p.y>=0.03,"brow clear of eyelids")
							else:
								test(p.z>0.085 and p.z<0.115 and absf(p.x)>0.057 and p.y< -0.008,"outside pupil")
					test(highest-lowest>0.025 and highest-lowest<0.09,"controlled panting amplitude")
					var mesh := fx.spray.multimesh.mesh
					test(mesh.get_surface_count()==1 and mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()<=96,"one light surface")
					hero.pose(2,0,"swim",0)
					test(not fx.spray.visible,"sweat suppressed in water")
					hero.pose(2,0,"death",1)
					test(not fx.spray.visible,"no beads on fallen player")
					hero.set_exertion(0,150,true,0.0,true,session)
					fx.beads.clear()
					hero.pose(0,0,"idle",0)
					var pos := hero._head.global_position
					var static_beads := fx.beads.duplicate()
					fx.beads.clear()
					hero.set_exertion(0,150,true,0.1,true,session)
					hero.pose(0,0,"idle",0)
					test(pos.is_equal_approx(hero._head.global_position) and static_beads==fx.beads,"reduced motion")
					for i in 50:
						hero.set_exertion(150,150,false,0.1,false,session)
					hero.pose(0.0,0.0,"idle",0.0)
					test(not fx.spray.visible and fx.heat==0 and fx.load_factor==0,"recovery")
					test(base.is_equal_approx(hero._head.global_position),"restored posture")
	_motion(hero)
	hero.free()
	print("Exertion ",count," checks, ",failures," failures")
	quit(1 if failures else 0)

func _motion(hero: Hero) -> void:
	for side: int in [-1,1]:
		var previous: Vector3 = Hero._step_arc(0,side)
		var supporting := 0
		var recovery := 0
		var max_lift := 0.0
		for i in range(1,361):
			var phase := TAU*i/360.0
			var foot := Hero._step_arc(phase,side)
			var velocity := (foot.x-previous.x)*360.0*Hero.CADENCE/TAU
			test(foot.is_finite() and foot.distance_to(previous)<0.04,"smooth cycle")
			max_lift = maxf(max_lift,foot.y)
			if previous.y==0.0 and foot.y==0.0:
				supporting+=1
				test(absf(velocity+4.10)<0.001,"stationary support in world space")
			if velocity>0.0:
				recovery+=1
				test(foot.y>0.01,"boot lifted while travelling forward")
			previous = foot
		test(supporting>80 and recovery>140 and max_lift>0.15,"support and flight phases")
	for i in 120:
		hero.pose(TAU*i/(120.0*Hero.CADENCE),1.0,"walk",0)
		for foot in hero._feet:
			var contact := foot.global_transform*Vector3(0,-0.111,0.094)
			test(contact.is_finite() and contact.y> -0.012,"feet clear ground")
