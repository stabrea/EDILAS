extends SceneTree
## Real resident, local tool frames and shared steel geometry. No saved records.
const Figure = preload("res://pilgrimage3d/figures.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const Tools = Jobs.Tools
var checks := 0
var failures := 0
var actor := Figure.new()
var worst := {}
var times := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures<12: printerr("FAIL ",label)
		failures += 1

func pose(t: float, quiet := false) -> void:
	actor.pose(0. if quiet else t,0.,"idle",0.)
	actor.occupation("smith",t,quiet)

func gap(id: String, p: Vector3, q: Vector3, t: float) -> void:
	var distance := p.distance_to(q)
	if not worst.has(id) or worst[id]<distance:
		worst[id] = distance
		times[id] = t

func run() -> void:
	quit(1)
	root.add_child(actor)
	actor.configure("garrett",false,"",true)
	actor.position = Vector3(7,0,0)
	actor.rotation.y = atan2(Jobs.SMITH_FACE.x,Jobs.SMITH_FACE.y)
	pose(0.)
	var job := actor.work
	var smith := job.smith
	var count := smith.get_child_count()
	var anvil := job._tools.anvil.global_transform
	var last_length := 0.
	for i in 10:
		var steel := Tools.steel(i)
		var length := steel.get_aabb().size.x
		check(length>last_length and steel==Tools.steel(i),"length increases once per blow")
		last_length = length
	for id: String in ["hilt","trough","rack","coals","steam","bench","cradle","whetstone","ripple"]:
		var art := Tools.mesh(id)
		check(art==Tools.mesh(id) and art.surface_get_array_index_len(0)<=720*3,"fixture budget "+id)
		for point: Vector3 in art.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			check(point.is_finite(),"finite fixture vertices")
	var phases := []
	var last_blows := 0
	var cloud := false
	var cold := false
	var fully_hot := false
	var swipes := 0.
	var stroke := 0.
	var last_grip := job._tools.tongs.position
	var jump := 0.
	for i in 1801:
		var t := i/60.
		pose(t)
		if not smith.phase in phases: phases.append(smith.phase)
		check(anvil.is_equal_approx(job._tools.anvil.global_transform),"anvil remains fixed")
		check(smith.get_child_count()==count,"stable prop count")
		jump = maxf(jump,last_grip.distance_to(job._tools.tongs.position))
		last_grip = job._tools.tongs.position
		check(actor._head.global_position.y>1.30,"posture")
		var left: Vector3 = actor._joints.wrist_l.global_transform*Figure.GRIP
		var right: Vector3 = actor._joints.wrist_r.global_transform*Figure.GRIP
		if t<20. or t>=24.9:
			gap("tongs",job._tools.tongs.global_position,left,t)
			gap("tang",job._tools.tongs.transform*Jobs.POINT,smith.blade.position,t)
		if t<=12.79 or t>=29.32:
			gap("hammer",job._tools.hammer.global_position,right,t)
		if smith.blows>last_blows:
			check(job._tools.spark.visible,"spark synchronized")
			gap("strike",job._tools.hammer.transform*Jobs.HEAD,Jobs.STRIKE,t)
		last_blows = smith.blows
		if t>=16. and t<=20.:
			gap("stone",smith.stone.global_position,right,t)
			if t>=16.5 and t<=19.4:
				if stroke!=0.: swipes += absf(stroke-smith.stone.position.x)
				stroke = smith.stone.position.x
		if smith.hilt.visible:
			gap("hilt",smith.hilt.global_position,left,t)
			if t>=21.3: gap("mounted",smith.hilt.position,smith.blade.transform*smith.HELD,t)
		if t>=13.8 and t<=14.9:
			cloud = cloud or smith.steam[1].visible
			check(smith.blade.position.y<.755 and smith.ripple.visible,"immersed blade")
		if t==25.: cold = smith.heat==0.
		if t==29.: fully_hot = smith.heat>.98
	print("Work order ",phases," peak contact gaps ",worst," at ",times," maximum tong movement per frame ",jump)
	check(jump<.095,"tongs move continuously between stages")
	check(phases==["hammer","quench","sharpen","fit","inspect","stock","heat"],"all stages")
	for key: String in worst: check(worst[key]<.006,key+" contact")
	check(swipes>1.4 and cloud and cold and fully_hot,"grinding, steam and heat")
	pose(14.2,true)
	check(not smith.steam[0].visible and not job._tools.spark.visible,"reduced motion")
	actor.occupation("lamp",32.,false)
	check(not smith.visible and not job._tools.hammer.visible,"leave forge at night")
	actor.free()
	print("Smith cycle ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
