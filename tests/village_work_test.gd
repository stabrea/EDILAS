extends SceneTree
## In-memory village presentation probe. No save files or input devices.
const Session = preload("res://core/session.gd")
const Cast = preload("res://pilgrimage3d/ensemble.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
const Field = preload("res://view/field.gd")
const Jobs = preload("res://pilgrimage3d/job_actions.gd")
const Tools = preload("res://pilgrimage3d/job_tools.gd")
var game := Session.new()
var field := Field.new()
var cast := Cast.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<12: printerr("FAIL ",label)

func tick(time: float, quiet := false) -> void:
	game.s.elapsed = time
	cast.sync(field,game.s,1.0/60,quiet,{})

func grip(actor: Figure, side: int, id: String, offset := Vector3.ZERO) -> float:
	var hand: MeshInstance3D = actor._joints.wrist_r if side>0 else actor._joints.wrist_l
	var work := actor.work
	return (hand.global_transform*Figure.GRIP).distance_to(work._tools[id].global_transform*offset)

func run() -> void:
	var largest := 0
	for role: String in Jobs.KITS:
		for id: String in Jobs.KITS[role]:
			var mesh := Tools.mesh(id)
			check(mesh.get_surface_count()==1 and mesh==Tools.mesh(id),"single shared surface "+id)
			largest = maxi(largest,mesh.surface_get_array_index_len(0)/3)
			for attr: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
				var finite := true
				for xyz: Vector3 in mesh.surface_get_arrays(0)[attr]:
					finite = finite and xyz.is_finite()
				check(finite,"geometry "+id)
	check(largest<=720,"prop triangle budget")
	game.begin(1,1927,1)
	var s := game.s
	field._world=game.world
	root.add_child(cast)
	tick(0)
	var garrett: Figure = cast._bodies.garrett.actor
	var eldric: Figure = cast._bodies.eldric.actor
	var saved := var_to_bytes([s.gold,s.bag,s.story,s.social,s.flags,game.world.anchors])
	var start := garrett.work._tools.anvil.global_transform
	var high := 0.0
	var low := 9.0
	var spark := false
	var reached := false
	var book := false
	var stroll := false
	var prev := Vector2.ZERO
	var max_step := 0.0
	var worst := {}
	var prior := 0.0
	var total := Time.get_ticks_usec()
	for i in 721:
		var t := i/60.0
		tick(t)
		var p: Vector2 = cast._bodies.martha.pos
		if i>0: max_step=maxf(max_step,prev.distance_to(p))
		prev=p
		check(p.distance_to(Vector2(game.world.lookup("martha").p))<=0.441,"merchant stays by stall")
		stroll = stroll or p.x<3.76
		check(start.is_equal_approx(garrett.work._tools.anvil.global_transform),"forge remains planted")
		var tool := garrett.work._tools.hammer
		var head := tool.transform*Jobs.HEAD
		low = minf(low,head.y)
		high = maxf(high,head.y)
		spark = spark or garrett.work._tools.spark.visible
		if garrett.work._tools.spark.visible and not reached:
			check(head.distance_to(Jobs.STRIKE)<0.012,"first sparks at billet "+str(head))
			reached = true
		var tongs := garrett.work._tools.tongs
		check((tongs.transform*Jobs.POINT).distance_to(Jobs.STRIKE+Vector3(-0.144,0,0.002))<0.001,"tongs stay on work")
		for key: String in cast._bodies:
			var citizen: Figure = cast._bodies[key].actor
			if not is_instance_valid(citizen.work) or not citizen.work.visible: continue
			var role := citizen.work.duty
			for held: String in Jobs.KITS[role]:
				var side := -1 if held in ["tongs","flowers","satchel","book","mortar"] else 1
				if held in ["spark","anvil","orb"]: continue
				var handle: Vector3 = {"book":Vector3(-0.063,-0.041,0.008),"quill":Vector3(0,-0.09,0),"mortar":Vector3(-0.04,-0.055,0)}.get(held,Vector3.ZERO)
				if held=="net" and role=="mending":side=-1
				if held=="tankard":
					side=-1
					handle=Vector3(-0.157,0,0)
				var d := grip(citizen,side,held,handle)
				worst[held] = maxf(worst.get(held,0.0),d)
		if is_instance_valid(eldric.work) and eldric.work.visible:
			var y := eldric.work._tools.orb.position.y
			book = book or (eldric.work._tools.book.visible and prior>0.0 and absf(y-prior)>0.002)
			prior=y
	print("Village work ",(Time.get_ticks_usec()-total)/721," us incl checks. Peak triangles ",largest," grip gaps ",worst)
	for prop: String in worst:
		check(worst[prop]<0.01,"tool detached "+prop+" "+str(worst[prop]))
	check(spark and reached and high>1.72 and low>0.81,"strike sweep "+str([high,low]))
	check(book,"ward study and rotating star")
	check(stroll and max_step<0.04,"clerk steps "+str(max_step))
	check(saved==var_to_bytes([s.gold,s.bag,s.story,s.social,s.flags,game.world.anchors]),"working poses cannot mutate history or inventory")
	for i in 4: tick(14+i,true)
	var still := garrett.work._tools.hammer.global_transform
	for i in 40:
		tick(20+i*0.25,true)
		check(garrett.work._tools.hammer.global_transform.is_equal_approx(still) and not garrett.work._tools.spark.visible,"reduced motion")
	var motion := []
	for minute in range(1080,1083):
		game.s.minute=minute
		game.world.schedule(s)
		for i in 60:
			tick(31.0+minute-1080+i/60.0)
			motion.append(garrett.position.x)
			check(not game.world.tile(Vector2i(roundi(garrett.position.x),roundi(garrett.position.z))).solid,"walk stays on pavement")
	check(motion.front()>6.90 and motion.back()==5.0,"walk to evening post")
	check(garrett.work.duty=="lamp" and garrett.work._tools.lantern.visible and not garrett.work._tools.hammer.visible,"evening rounds")
	var max_lamp := 0.0
	var max_net := 0.0
	for i in 180:
		tick(34+i/60.0)
		max_lamp = maxf(max_lamp,grip(garrett,1,"lantern"))
		max_net = maxf(max_net,grip(cast._bodies.silas.actor,-1,"net"))
	check(max_lamp<0.01 and max_net<0.01,"night rounds and mending "+str([max_lamp,max_net]))
	s.minute=360
	game.world.schedule(s)
	for i in 60: tick(37+i/60.0)
	check(garrett.work.duty!="smith","no floating anvil on the road")
	s.minute=361
	game.world.schedule(s)
	for i in 60: tick(38+i/60.0)
	check(garrett.work.duty=="smith" and garrett.work.visible,"tools resume on arrival")
	# Friends turn to greet the player without stopping the economy clock.
	s.pos=Vector2(5.5,0)
	s.social.bonds.garrett=135
	for i in 38: tick(39+i/60.0)
	check(absf(garrett._head.rotation.y)>0.8,"greet returning friend")
	check(grip(garrett,1,"hammer")<0.01,"working grip during greeting")
	for i in 140: tick(39+(i+38)/60.0)
	check(absf(garrett._head.rotation.y)<0.3,"return to work")
	s.companion="garrett"
	s.battle.companion=Vector2(1,0)
	tick(43.0)
	check(not cast._bodies.has("garrett") and not is_instance_valid(cast._bodies.escort.actor.work),"companion travels without work tools")
	game.enter("tavern")
	cast.reset()
	tick(45)
	var harold: Figure = cast._bodies.harold.actor
	var polish := 0.0
	for i in 120:
		tick(45+i/60.0)
		polish = maxf(polish,grip(harold,-1,"tankard",Vector3(-0.157,0,0)))
		polish = maxf(polish,grip(harold,1,"towel"))
	check(harold.work.duty=="polish" and polish<0.01,"tending mugs "+str(polish))
	s.minute=1150
	tick(50)
	check(harold.work.duty=="ledger" and not harold.work._tools.tankard.visible,"Harold's night song")
	cast.free()
	field.free()
	print("Village work ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
