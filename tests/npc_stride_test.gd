extends SceneTree
## Sample real boot vertices in world space along a full stride and while working.
const Figure = preload("res://pilgrimage3d/figures.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const Stride = Figure.Stride
var checks := 0
var errors := 0
var actor := Figure.new()
var boot := PackedVector3Array()

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		if errors<8: printerr("FAIL resident ",reason)
		errors += 1

func sole(side: String) -> float:
	var frame := actor._joints["foot"+side].global_transform
	var y := INF
	for v: Vector3 in boot:
		y = minf(y,(frame*v).y)
	return y

func run() -> void:
	quit(1)
	root.add_child(actor)
	actor.configure("garrett",false,"",true)
	boot = actor._joints.foot_r.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var camera := Camera3D.new()
	root.add_child(camera)
	var drift := 0.
	var clearance := 0.
	var height := 10.
	for i in 12:
		var yaw := TAU*i/12.
		actor.rotation.y = yaw
		var planted := Vector3.ZERO
		for j in 121:
			var u := j/120.
			var distance := u*Stride.CYCLE
			actor.position = actor.basis.z*distance
			actor.pose(u,1.,"walk",0.,distance)
			var right := sole("_r")
			var left := sole("_l")
			clearance = maxf(clearance,right)
			expect(absf(minf(left,right))<.002,"support "+str([u,left,right]))
			if j==12: planted = actor._joints.foot_r.global_position
			if j>=12 and j<=49: drift = maxf(drift,planted.distance_to(actor._joints.foot_r.global_position))
			height = minf(height,actor._head.global_position.y)
			expect(actor._body.global_basis.y.dot(Vector3.UP)>.98,"upright torso")
			if j%12==0:
				for view in 8:
					var center := actor.position+Vector3.UP*.83
					camera.position = center+Vector3(0,.75,3).rotated(Vector3.UP,view*TAU/8.)
					camera.look_at(center)
					var top := camera.unproject_position(actor._head.global_position)
					var bottom := camera.unproject_position(actor.global_position)
					expect(bottom.y-top.y>root.size.y*.25,"projected silhouette")
	expect(drift<.002 and height>1.49 and clearance>.064,"stride envelope")
	actor.position = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	for id: String in ["lily","garrett","eldric","silas","martha"]:
		actor.configure(id,false,"",true)
		for i in 241:
			var t := i/60.
			actor.pose(t,0.,"idle",0.)
			actor.occupation(Jobs.DAY[id],t,false)
			expect(absf(sole("_l"))<.002 and absf(sole("_r"))<.002,"working stance "+id)
			expect(actor._body.global_basis.y.y>.90 and actor._head.global_position.y>1.31,"working posture "+id)
			if id=="garrett":
				var tool := actor.work._tools.hammer
				var hand: Vector3 = actor._joints.wrist_r.global_transform*Figure.GRIP
				expect(hand.distance_to(tool.global_position)<.003,"attached hammer")
				expect((tool.global_transform*Jobs.HEAD).y>=Jobs.STRIKE.y-.001,"no billet penetration")
	actor.free()
	camera.free()
	print("Resident stride ",checks," checks, ",errors," failures. Maximum planted drift ",drift," m, clearance ",clearance," m, min head ",height," m.")
	quit(1 if errors else 0)
