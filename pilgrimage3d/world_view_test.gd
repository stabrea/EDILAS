extends SceneTree
## Exercise the same camera, actor, chunk and interaction paths as the game.
const Field = preload("res://view/field.gd")
const Session = preload("res://core/session.gd")
const Timber = preload("res://journey/timber.gd")
const Main = preload("res://main.gd")
var f := Field.new()
var game := Session.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",why)
		failures += 1

func refresh() -> void:
	f.refresh(game.s,{},"",Vector2i.ZERO,true,false)

func run() -> void:
	var scene_only := DisplayServer.get_name()=="headless" and "--scene-only" in OS.get_cmdline_user_args()
	if not scene_only and not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.begin(1,1927,1,null,false) # Exercise legacy roof material removal.
	f.use_3d=true
	root.add_child(f)
	f.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	refresh()
	await process_frame
	for place: Array in [["field","",1],["room","home",1],["room","shop",1],["room","tavern",1],["dungeon","dungeon0",1],["dungeon","dungeon0",2],["shadow_field","shadow_world",1]]:
		if place[0] == "shadow_field": game.shadow_data()
		game.move_to(place[0],place[1],5 if place[0]=="shadow_field" else 0,place[2])
		for step in 6:
			game.s.elapsed += 0.05
			refresh()
			await process_frame
		var scene := f._scene
		check(scene._ground.size() > 0 and scene._ground.size() < 60, "bounded visible ground")
		if place[0]=="room":
			check(scene._ground.size()==1 and scene._panes.size()>=2 and scene._panes.size()%2==0,"interior window apertures")
			for cell: Vector2i in game.world.interior.cells:
				check(Rect2i(-7,-5,15,11).has_point(cell),"indoor batch covers every tile")
		else:
			check(scene._panes.is_empty(),"window beams stay inside the room")
		if place[0] in ["room","dungeon"]:
			check(is_instance_valid(scene._dressing),"room and mine furnishing pass")
		check(scene._cast.hero.position.is_equal_approx(Vector3(game.s.pos.x,0,game.s.pos.y)),"feet match session")
		f.dungeon_zoom = 2.0
		refresh()
		var wide: float = scene.camera.size
		f.dungeon_zoom = 4.0
		refresh()
		check(scene.camera.size<wide,"close camera enlarges actors in "+str(place))
		f.dungeon_zoom = 3.0
		refresh()
		var forward:Vector2=-scene._down
		check(scene.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"true perspective")
		for offset: Vector2 in [Vector2.ZERO,forward*2+scene._right,forward*5-scene._right*2]:
			var world := game.s.pos+offset
			var projected := f.project(world)
			check(f.unproject(projected).distance_to(world)<0.0001,"camera inverse")
			var actual := scene.camera.unproject_position(Vector3(world.x,0,world.y))
			check(actual.distance_to(projected)<0.1,"camera matches overlay "+str([place,actual,projected]))
		if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://evidence/scene-%s-%s-%d.png"%place)
	game.move_to("field","",0,1,Vector2(-8,4))
	game.s.facing=Vector2(-1,-1).normalized()
	f.orbit.reset_view(true)
	refresh()
	check(f._scene._objects.has(Vector2i(-9,4)),"tree visible on approach")
	var scene := f._scene
	var trunk := scene._objects[Vector2i(-9,4)].node.get_node("Growth") as MeshInstance3D
	game.s.pos = Vector2(-10,3)
	refresh()
	check(trunk.mesh==trunk.get_meta(&"roots") and trunk.get_aabb().end.y<0.8,"canopy clears hero without a new material")
	game.s.pos = Vector2(-8,4)
	refresh()
	check(trunk.mesh==trunk.get_meta(&"crown") and trunk.get_aabb().end.y>1.0,"same tree returns on departure")
	var chop := Timber.new()
	var wood := game.s.count("wood")
	chop.use(game,{"kind":"resource","id":"tree","p":Vector2i(-9,4)})
	for i in 24:
		chop.step(game,0.1)
		game.s.elapsed+=0.1
		refresh()
		await process_frame
		if i==14:
			check(scene._objects[Vector2i(-9,4)].node.basis!=Basis.IDENTITY,"falling tree pivots")
	check(game.s.count("wood")>wood,"wood awarded")
	check(scene._objects[Vector2i(-9,4)].sig=="stump","stump persists on harvested tile")
	game.s.pos = Vector2(-6,-2)
	refresh()
	check(scene._objects.home.node.material_override==scene._cutaway,"behind farmhouse")
	game.s.pos = Vector2(-5,2)
	refresh()
	check(scene._objects.home.node.material_override==null,"farmhouse restored from the front")
	game.s.blocks[Vector2i(-6,2)] = ["floor","wall","roof"]
	f.refresh(game.s,{},"floor",Vector2i(-6,2),true,false)
	check(scene._objects["block:(-6, 2)"].node.get_child_count()==3,"three built layers")
	_build_updates()
	await process_frame
	for i in 22:
		game.s.pos = Vector2(-12-i*3,i%5)
		game.s.elapsed+=0.063
		refresh()
		await process_frame
		check(scene._ground.size() < 60 and scene._objects.size() < 300,"bounded negative chunk streaming")
	f.queue_free()
	await process_frame
	if not scene_only:
		await _navigation()
	print("World 3D ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)

func _build_updates() -> void:
	var scene := f._scene
	var site := Vector2i(-6,2)
	var plot := Vector2i(-5,3)
	var scans := scene._stream_count
	var original: Node3D = scene._objects["block:(-6, 2)"].node
	scene._project_grid(game.s)
	var corners := scene._grid_cells[site]
	check(corners.size()==4 and corners[0].distance_to(f.project(Vector2(site)-Vector2(0.5,0.5)))<0.001,"grid matches build picking")
	check(scene._grid_lines.size()==8*scene._grid_cells.size() and scene._grid_cells.size()==113,"six-tile build radius batched in one lattice")
	for i in 60:
		var cursor := site+Vector2i(i%4,i%3)
		f.refresh(game.s,{},"floor",cursor,i%2==0,false)
		scene._project_grid(game.s)
	check(scene._stream_count == scans and f._cursor == site+Vector2i(3,2) and f._plan.has(f._cursor),"60 cursor frames update preview without streaming")
	check(scene._grid_cells[site]==corners and scene._grid_cells.has(f._cursor),"cursor preserves grid projection")
	game.s.blocks[site].pop_back()
	f.refresh(game.s,{},"remove",site,true,false)
	check(scene._stream_count==scans+1 and scene._objects["block:(-6, 2)"].node.get_child_count()==2 and original.is_queued_for_deletion(),"top layer removed while paused")
	game.s.blocks[plot] = ["garden"]
	game.s.craft.plots[plot] = {"stage":1,"wet":false,"crop":"carrot"}
	f.refresh(game.s,{},"floor",site,true,false)
	var dry: Node3D = scene._objects["block:(-5, 3)"].node
	var wall: Node3D = scene._objects["block:(-6, 2)"].node
	game.s.craft.plots[plot].wet = true
	f.refresh(game.s,{},"floor",site,true,false)
	check(dry.is_queued_for_deletion() and not wall.is_queued_for_deletion(),"watering refreshes only the changed garden")
	game.s.blocks.erase(plot)
	game.s.craft.plots.erase(plot)
	game.s.blocks[site+Vector2i.DOWN] = ["bridge"]
	f.refresh(game.s,{},"floor",site,true,false)
	check(not scene._objects.has("block:(-5, 3)") and scene._objects["block:(-6, 3)"].node.has_node("Bridge"),"equal-count replacement draws bridge")
	game.s.blocks.clear()
	f.refresh(game.s,{},"floor",site,true,false)
	check(scene._visible_stacks.is_empty() and not scene._objects.has("block:(-6, 3)"),"undo clears build cache")
	var tree := Vector2i(-9,4)
	game.s.depleted.erase(tree)
	f.refresh(game.s,{},"floor",site,true,false)
	check(scene._objects[tree].sig=="tree","regrowth restores the cached resource")
	game.s.depleted[tree] = game.s.day+2
	f.refresh(game.s,{},"floor",site,true,false)
	check(scene._objects[tree].sig=="stump","gather refreshes without moving")
	if "--profile-build" in OS.get_cmdline_user_args():
		_profile_build()

func _profile_build() -> void:
	# Synthetic columns stress the scene cache only. No game transactions.
	var scene := f._scene
	for p: Vector2i in scene._grid_cells:
		game.s.blocks[p] = ["floor","wall","roof"]
	f.refresh(game.s,{},"floor",Vector2i(-6,2),true,false)
	for forced: bool in [true,false]:
		var samples := PackedInt64Array()
		var scans := scene._stream_count
		for i in 120:
			if forced: scene._refresh = 0.0
			var start := Time.get_ticks_usec()
			f.refresh(game.s,{},"floor",Vector2i(-6+i%4,2),true,false)
			samples.append(Time.get_ticks_usec()-start)
		samples.sort()
		print("Build columns ",game.s.blocks.size()," frames ",samples.size()," scans ",scene._stream_count-scans," median us ",samples[60]," p95 us ",samples[113])
	game.s.blocks.clear()
	f.refresh(game.s,{},"floor",Vector2i(-6,2),true,false)

func _navigation() -> void:
	var app := Main.new()
	app.testing=true
	app.field.use_3d=true
	root.add_child(app)
	await process_frame
	check(not app.field.visible,"title hides stage")
	app.session.begin(1,67321,1)
	app._activate()
	check(app.save(false),"save disposable first record")
	app._open("root:pause")
	var stamp := app.s.elapsed
	var position: Vector3 = app.field._scene._cast.hero.position
	for i in 4: await process_frame
	check(app.s.elapsed==stamp and app.field._scene._cast.hero.position==position,"pause keeps simulation and feet fixed")
	app._back()
	check(not app.paused(),"back resumes 3D")
	app._title()
	await process_frame
	check(not app.field._scene.is_visible_in_tree(),"no hidden stage bleed")
	app.session.begin(2,67321,1)
	app.session.move_to("room","home",0)
	app._activate()
	check(app.save(false),"save second record")
	app._title()
	app._action("continue")
	check(app.s!=null and app.s.slot==2 and app.field._scene.visible,"continue second record")
	var previous := app.field._scene._session_id
	app._title()
	app._action("records")
	app._select("load:1")
	check(app.s!=null and app.s.slot==1 and app.field._scene.is_visible_in_tree(),"switch to first record")
	check(previous != app.field._scene._session_id and app.field._scene._objects.has("home") and not app.field._scene._objects.has("hearth"),"no other room survives")
	await app.music.shutdown()
	app.queue_free()
	await process_frame
