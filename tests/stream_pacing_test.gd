extends SceneTree
## Exercise the westbound cold and warm route with real world geometry. The
## headless measurements include CPU preparation only, never GPU draw time.
const Field = preload("res://view/field.gd")
const Session = preload("res://core/session.gd")
const Trees = preload("res://pilgrimage3d/trees.gd")
var field := Field.new()
var session := Session.new()
var checks := 0
var failures := 0

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func refresh() -> void:
	session.s.elapsed += 1.0/60
	field.refresh(session.s,{},"",Vector2i.ZERO,true,false)

func measure(label:String) -> void:
	var scene := field._scene
	session.s.pos = Vector2(-21,-2)
	for i in 45:
		refresh()
		await process_frame
	var samples: Array[int] = []
	var max_new := 0
	var count := 0
	var ready := 0
	var partly := 0
	var slow := []
	for i in 180:
		var old := scene._ground.duplicate()
		var started := {}
		for key: Vector2i in scene._ahead:
			started[key] = scene._ahead[key].rows_ready
		var forest := Trees._meshes.size()
		session.s.pos = Vector2(-21.0-0.15*i,-2)
		var start := Time.get_ticks_usec()
		refresh()
		var usec := Time.get_ticks_usec()-start
		samples.append(usec)
		var added := 0
		for key:Vector2i in scene._ground:
			if old.has(key):continue
			added += 1
			if started.get(key,0)==scene.WIDTH:ready+=1
			elif started.get(key,0)>0:partly+=1
		check(scene._ground.size()<60 and scene._ahead.size()<=scene.AHEAD_LIMIT,"bounded ground")
		for key: Vector2i in scene._ahead:
			check(not scene._ground.has(key) and scene._ahead[key].rows_ready<=scene.WIDTH,"no duplicate or overflow")
		if usec>4000 or added>1:slow.append([i,usec,added,Trees._meshes.size()-forest])
		max_new = maxi(max_new,added)
		count += added
		await process_frame
	samples.sort()
	check(count>0 and ready>=count/2.0,"at least half of approaching chunks were ready")
	print(label," ready ",ready," partial ",partly," new chunks ",count," peak additions ",max_new," median/p95/max CPU us ",[samples[89],samples[170],samples[179]]," slow frames [tick,usec,chunks,trees] ",slow)

func check_mesh() -> void:
	const Land = preload("res://pilgrimage3d/terrain.gd")
	var world := session.world
	var s := session.s
	for area: Rect2i in [Rect2i(-40,-8,8,8),Rect2i(-8,-8,8,8),Rect2i(0,0,8,8)]:
		var delayed: RefCounted = Land.new()
		delayed.prepare_rows(world,s,area,2)
		check(delayed.rows_ready==2,"first preparation slice")
		delayed.prepare_rows(world,s,area,3)
		check(delayed.rows_ready==5,"second preparation slice")
		var wet := s.weather
		s.weather = "rain"
		var staged: MeshInstance3D = delayed.finish(world,s,area)
		var fresh := Land.build(world,s,area) as MeshInstance3D
		check(staged.mesh.surface_get_arrays(0)==fresh.mesh.surface_get_arrays(0),"eager and staged geometry agree on "+str(area))
		check(staged.get_active_material(0)==fresh.get_active_material(0),"latest weather applied")
		s.weather = wet
		staged.free()
		fresh.free()

func first_warning() -> void:
	# Follow the 120 Hz presentation route with a 60 Hz simulation. Keep
	# the profiler's attack timing independent of frame presentation.
	session.begin(1,1927,1)
	session.s.minute = 620
	session.s.weather = "clear"
	session.move_to("field","",0,1,Vector2(-21,-2))
	var tick := -1
	var active := ""
	for i in 140:
		session.s.pos = Vector2(-21.0-0.15*maxi(0,i-45),-2)
		if i%2==0:session.step(1.0/60.0,{})
		for mob: Dictionary in session.s.battle.mobs:
			if mob.tell>0.0:
				tick = i-45
				active = mob.name
				break
		if active!="":break
	field.refresh(session.s,{},"",Vector2i.ZERO,true,false)
	var scene := field._scene
	var surface := scene._fx.get("_surface") as MeshInstance3D
	var material := surface.material_override as StandardMaterial3D
	check(tick==21 and active=="Corrupted Rabbit","first warning still on the original simulation tick")
	check(surface.is_visible_in_tree() and surface.mesh.get_surface_count()==1,"warning mesh still displayed")
	check(surface.mesh.surface_get_array_index_len(0)>0,"visible warning geometry")
	check(material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and material.render_priority==8,"warning alpha and priority preserved")
	var sky := scene._atmosphere.get("_material") as StandardMaterial3D
	check(material.depth_draw_mode==sky.depth_draw_mode and material.depth_draw_mode==BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY,"field and warning share a depth mode")
	print("First warning ",active," at sample ",tick," position ",session.s.pos," elapsed ",session.s.elapsed)

func run() -> void:
	var probe := load("res://tests/stream_probe.gd") as GDScript
	check(probe!=null and probe.can_instantiate(),"renderer probe compiles")
	root.size = Vector2i(1280,720)
	session.begin(1,1927,1)
	field.use_3d = true
	root.add_child(field)
	field.bind(session.world,null,session.combat,session.craft,session.puzzle,session.cache_collected)
	refresh()
	session.move_to("room","home",0)
	refresh()
	session.move_to("field","",0,1,Vector2(-21,-2))
	refresh()
	await measure("First")
	await measure("Warm")
	check_mesh()
	var scene := field._scene
	for jump: Vector2 in [Vector2(-58,4),Vector2(217,0),Vector2(-30,-4)]:
		session.s.pos = jump
		refresh()
		var pos := Vector2i(jump)
		check(scene._ground.has(Vector2i(pos.x>>3,pos.y>>3)),"jump installs immediate floor")
		await process_frame
	session.move_to("room","home",0)
	refresh()
	check(scene._ahead.is_empty() and scene._plants.is_empty() and scene._ground.size()==1,"no outdoor prep indoors")
	first_warning()
	field.queue_free()
	await process_frame
	print("World pacing ",checks," checks, ",failures," failures")
	quit(int(failures>0))
