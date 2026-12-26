extends SceneTree
## Cross-check the miniature against the rendered residents between two
## integer schedule positions. Only the disposable QA profile may run this.
const Game = preload("res://main.gd")
var game: Game
var checks := 0
var failures := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures<10: printerr("FAIL hologram ",label)
		failures += 1

func verify_people() -> void:
	var lens := game.hud.relief
	var bodies: Dictionary = game.field._scene._cast._bodies
	var batch := lens._crowd.multimesh
	check(batch.visible_instance_count==lens._people.size(),"one mesh instance per resident")
	var index := 0
	for id: String in lens._people:
		check(not id.begins_with("enemy:"),"enemy rendered as resident")
		# The headless dummy renderer returns an empty instance buffer.
		if DisplayServer.get_name()!="headless":
			var pose := batch.get_instance_transform(index)
			var point := lens._people[id]-Vector2(lens._anchor)
			check(pose.origin.is_equal_approx(Vector3(point.x,0,point.y)),id+" miniature position")
			check(pose.basis.y.is_equal_approx(Vector3.UP),id+" miniature upright")
		index += 1
		if not bodies.has(id): continue # Other actors include passengers.
		var feet: Vector3 = bodies[id].actor.position
		check(lens._people[id].is_equal_approx(Vector2(feet.x,feet.z)),id+" feet")
		# Compare the HUD marker with the terrain camera after the lens crop.
		var local := Vector2(feet.x,feet.z)-Vector2(lens._anchor)
		var plane := lens._camera.unproject_position(Vector3(local.x,0,local.y))
		var uv := plane/Vector2(lens._projector.size)-Vector2.ONE*0.5-lens._shift
		var ground := uv*lens.size*lens.SPAN/lens._distance
		var marker := lens._project(lens._people[id]-game.s.pos)*lens.size.x/lens._distance
		check(ground.distance_to(marker)<0.5,id+" within half a pixel of terrain")

func contact(point: Vector2, finger: int, down: bool, canceled := false) -> void:
	if finger<0:
		var e := InputEventMouseButton.new()
		e.pressed = down
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = point
		e.canceled = canceled
		root.push_input(e,true)
	else:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.index = finger
		e.position = point
		e.canceled = canceled
		root.push_input(e,true)

func hold_check() -> void:
	var lens := game.hud.relief
	var small := lens.get_global_rect()
	var point := small.get_center()
	var before := game.s.pos
	var bakes := lens._bakes
	for finger: int in [-1,3]:
		contact(point,finger,true)
		lens._process(.16)
		check(lens.get_global_rect()==small,"tap grace")
		check(not game.field.orbit.owns(finger),"no orbit capture")
		lens._process(.24)
		game._render(.05)
		var big := lens.get_global_rect()
		check(lens._enlarged and big.size.x>small.size.x and big.size.x<=640,"hold magnifies")
		check(Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(big),"inspection in bounds")
		check(lens._bakes==bakes and lens._projector.size==lens.DIAL_PROJECTION*2,"live texture only")
		verify_people()
		if finger==3:
			contact(point,4,false)
			check(lens._enlarged,"unrelated release")
			if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png("res://evidence/hologram-inspect.png")==OK,"inspection capture")
		contact(Vector2(91,165),finger,false)
		check(not game.atlas.visible and lens.get_global_rect()==small,"release outside")
		check(lens._projector.size==lens.DIAL_PROJECTION and not lens.is_processing(),"idle resolution")
		check(game.s.pos==before and game.s.battle.swing<=0,"no attack or steering")
	for stop: String in ["cancel","focus","hide"]:
		contact(point,2,true)
		lens._process(.41)
		match stop:
			"cancel": contact(point,2,false,true)
			"focus": lens.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"hide": lens.hide()
		check(not lens._enlarged and not game.atlas.visible and not lens.is_processing(),stop+" clears hold")
		lens.show()
	contact(point,5,true)
	contact(point,5,false)
	check(game.atlas.visible,"brief native tap opens atlas")
	game._resume()
	game._render(.05)
	check(lens.is_visible_in_tree() and lens.get_global_rect()==small,"normal after atlas")

func survey_site(place: String, point: Vector2i, label: String) -> void:
	game.session.move_to("room",place,0,1,Vector2(point))
	game._render(.05)
	var lens := game.hud.relief
	var player := Vector2i(game.s.pos.round())
	check(player==point,label+" reaches survey position")
	if place in ["skyline","rainmarket"]:
		check(not game.field._scene._dressing._borough.plots.is_empty(),label+" blocks retained on return")
	check(lens.is_visible_in_tree() and lens._covered.has(player),label+" player on map")
	# The lunar highlands use a sparse floor beyond the authored landing site.
	# Sample live collision tiles, including those absent from interior.cells.
	for y in range(-5,6):
		for x in range(-5,6):
			var offset := Vector2i(x,y)
			if offset.length_squared()>25: continue
			var cell := player+offset
			if game.session.world.tile(cell).ground in ["wall","void"]: continue
			check(lens._covered.has(cell),label+" terrain at "+str(cell))
	var mesh := lens._mesh.mesh
	check(mesh!=null and mesh.get_surface_count()==1,label+" single terrain surface")
	if mesh:
		var bounds := mesh.get_aabb()
		check(bounds.has_volume() and bounds.size.y>.22,label+" terrain relief "+str(bounds.size))
	if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/hologram-"+label+".png")==OK,label+" capture")

func run() -> void:
	var batch := preload("res://pilgrimage3d/relief_tiles.gd").new()
	batch.house(Vector3.ZERO,"home",true)
	var plot := batch.finish().get_aabb()
	check(plot.size.x>=15. and plot.size.z>=11. and plot.size.y>=4.,"full farmhouse")
	game = Game.new()
	game.testing = true
	game.touch_platform = true
	game.field.use_3d = true
	root.size = Vector2i(1280,720)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	game.controls.master = 0.0
	game.controls.reduced = false
	game.session.begin(1,1927,1)
	game._activate()
	await process_frame
	var lens := game.hud.relief
	var scene := game.field._scene
	check(lens.is_visible_in_tree(),"phone HUD")
	check(lens._people.has("marcus") and lens._people.size()>=3,"Haven residents")
	verify_people()
	if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/hologram.png")==OK,"capture")
	# A hidden render window receives no system focus. Simulate foreground
	# play for this scripted gesture without activating a desktop window.
	game._app_focused = true
	var bakes := lens._bakes
	var terrain := lens._mesh.mesh
	var initial_heading := lens._down
	var initial_position: Vector2 = scene._cast._bodies.marcus.pos
	var before := var_to_bytes([game.s.visited,game.s.blocks,game.s.pos,game.s.xp])
	game.s.minute = 1079
	game.s.flags.pin = "marcus"
	game.session.advance(1)
	var destination := Vector2(game.session.world.lookup("marcus").p)
	var walking_frames := 0
	var gait := false
	for i in 18:
		if i==4: game.field.orbit.drag(Vector2(320,0),Vector2(1280,720))
		game.s.elapsed += 0.05
		game._render(0.05)
		verify_people()
		var feet: Vector2 = scene._cast._bodies.marcus.pos
		check(lens._people.has("marcus"),"walking resident stays visible")
		check(lens._goal.is_equal_approx(feet),"pin follows the moving resident")
		if feet.distance_to(initial_position)>.1 and feet.distance_to(destination)>.1:
			walking_frames += 1
			gait = gait or lens._stride.get("marcus",0.0)>0.0
		check(lens._down.is_equal_approx(scene._down),"camera bearing")
	check(walking_frames>=3 and gait,"footsteps between schedule tiles")
	check(not initial_heading.is_equal_approx(lens._down),"orbit exercised")
	check(lens._bakes==bakes and lens._mesh.mesh==terrain,"terrain cached during turn and shift change")
	check(before==var_to_bytes([game.s.visited,game.s.blocks,game.s.pos,game.s.xp]),"no progression from rendering")
	game.session.move_to("room","tavern",0,1,Vector2(0.35,1.3))
	game._render(0.05)
	check(lens._people.has("harold") and not lens._people.has("marcus"),"taproom replaces street residents")
	verify_people()
	game.s.minute = 480
	game.s.flags.erase("pin")
	game.session.move_to("field","",0,1,Vector2(1,-15))
	game.session._chart()
	game._render(.05)
	verify_people()
	check(lens._covered.has(Vector2i(0,-15)),"Northgate main street")
	check(lens._people.has("vendor_2"),"Northgate counter")
	if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://evidence/hologram-northgate.png")==OK,"street capture")
	await hold_check()
	var home := game.session.world.lookup("home")
	if home.get("full_size",false):
		game.session.move_to("field","",0,1,Vector2(home.p)+Vector2.DOWN*2.)
		game.session._chart()
		game._render(.05)
		check(lens._covered.has(home.p) and lens._mesh.get_aabb().end.y>4.,"Southbank roof at the entrance")
		if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png("res://evidence/hologram-southbank.png")==OK,"Southbank capture")
	for district: String in ["rainmarket","skyline","moon_walk","starport","world_tree","beast_market","hours_palace"]:
		game.session.move_to("room",district,0,1,Vector2.ZERO)
		game._render(.05)
		verify_people()
		check(not lens._people.has("vendor_2"),district+" clears vendors")
	await survey_site("skyline",Vector2i(-15,16),"promenade")
	await survey_site("moon_walk",Vector2i(17,-44),"crown-arch")
	await survey_site("moon_walk",Vector2i(-9,-26),"relay")
	await survey_site("moon_walk",Vector2i(17,-140),"highlands")
	await survey_site("rainmarket",Vector2i(14,12),"rainmarket")
	await survey_site("starport",Vector2i(17,0),"starport")
	game._title()
	check(not lens.is_visible_in_tree(),"title hides survey")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Hologram ",checks," checks, ",walking_frames," moving frames, ",failures," failures")
	quit(int(failures>0))
