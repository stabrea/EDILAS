extends SceneTree
## In-memory survey only. This test creates no save, discovery or checkpoint.
const Relief = preload("res://ui/relief_map.gd")
const Session = preload("res://core/session.gd")
const Touch = preload("res://ui/touch.gd")
const Nodes = preload("res://journey/nodes.gd")
const Game = preload("res://main.gd")
var session := Session.new()
var survey := Relief.new()
var host := Control.new()
var checks := 0
var failures := 0
var presses := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL local survey ",message)

func show_terrain(track: String = "home", toast: Label = null) -> void:
	survey.sync(session.s,session.world,track,Rect2(953,20,305,68),false,false,true,toast)

func run() -> void:
	root.add_child(host)
	host.size = Vector2(1280,720)
	host.add_child(survey)
	survey.map_requested.connect(func() -> void: presses+=1)
	await process_frame
	session.begin(1,1927,1,null,false) # Original street layout
	var s := session.s
	var before := var_to_bytes([s.visited,s.blocks,s.depleted,s.bag,s.xp,s.elapsed])
	show_terrain()
	expect(survey.visible,"visible on first frame")
	expect(survey._covered.has(Vector2i(-5,0)) and survey._covered.has(Vector2i(-1,-5)),"Haven chart buildings")
	expect(survey._goal==Vector2(-5,0),"home marker")
	expect(survey._projector.own_world_3d and survey._mesh.mesh!=null and survey._mesh.mesh.get_surface_count()==1,"three dimensional batch")
	expect(survey._mesh.get_aabb().size.y>1.5,"actual raised roof")
	var triangles: int = survey._mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	expect(triangles<4000,"triangle count "+str(triangles))
	expect(survey._has_point(survey.size*0.5) and not survey._has_point(Vector2.ZERO),"transparent corners pass through")
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.pressed = down
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = survey.get_global_rect().get_center()
		root.push_input(click,true)
		await process_frame
	expect(presses==1,"map request "+str(presses))
	var bake := survey._bakes
	var start := Time.get_ticks_usec()
	for i: int in 240:
		s.pos.x = 1.3*sin(i*0.05)
		s.elapsed += 0.01666
		show_terrain()
	print("Cached refresh usec ", (Time.get_ticks_usec()-start)/240.0)
	expect(survey._bakes==bake,"walking does not continuously rebuild")
	s.pos = Vector2.ZERO
	s.elapsed = 0
	expect(before==var_to_bytes([s.visited,s.blocks,s.depleted,s.bag,s.xp,s.elapsed]),"no simulation or survey mutation")
	var toast := Label.new()
	host.add_child(toast)
	toast.position = survey.position
	toast.size = survey.size*0.5
	show_terrain("home",toast)
	expect(not survey.visible,"toast priority")
	toast.hide()
	show_terrain("home",toast)
	expect(survey.visible,"returns after toast")
	s.visited[Vector2i(-2,0)] = false
	show_terrain()
	expect(not survey._covered.has(Vector2i(-8,2)),"unknown cells remain hidden")
	s.visited[Vector2i(-2,0)] = true
	s.elapsed+=0.3
	show_terrain()
	expect(survey._covered.has(Vector2i(-8,2)),"same-size discovery")
	s.pos = Vector2(-8,4)
	show_terrain()
	var tree := Vector2i(-9,4)
	expect(survey._forest.has(tree) and survey._forest[tree]==false,"tree charted")
	s.depleted[Nodes.key(s,tree)]=s.day+1
	show_terrain()
	expect(survey._forest[tree],"tree harvest visible")
	s.day+=1
	show_terrain()
	expect(not survey._forest[tree],"regrowth visible")
	var cell := Vector2i(-8,5)
	s.blocks[cell]=["floor","wall","roof"]
	show_terrain()
	expect(survey._heights[cell]==3,"stack height")
	s.blocks[cell].pop_back()
	s.elapsed+=0.3
	show_terrain()
	expect(survey._heights[cell]==2,"remove layer")
	var touch := Touch.new()
	host.add_child(touch)
	for canvas: Vector2 in [Vector2(1280,720),Vector2(1280,1150),Vector2(1680,720),Vector2(1420,750),Vector2(1280,960)]:
		var bounds := Rect2(Vector2.ZERO,canvas)
		touch.layout_for(bounds)
		var clock := Rect2(canvas.x-433,20,411,80)
		var rect := Relief.frame(clock,canvas,true)
		expect(rect.has_area() and bounds.encloses(rect) and not rect.intersects(clock),"within safe area")
		for key: String in touch.visible_ids():
			expect(not rect.intersects(touch.button_rect(key)),"clear "+key)
	expect(not Relief.frame(Rect2(450,12,200,68),Vector2(660,390),true).has_area(),"no cramped overlap")
	for mode: Array in [["room","home",0],["room","tavern",0],["dungeon","dungeon0",0],["dungeon","strata",1],["shadow_field","shadow_world",5]]:
		if mode[0]=="shadow_field": session.shadow_data()
		session.move_to(mode[0],mode[1],mode[2],6 if mode[1]=="strata" else 1)
		show_terrain("exit")
		expect(survey._mesh.mesh!=null and survey._covered.size()<=441,"bounded relief "+mode[1])
		for d: Vector2 in [Vector2.ONE,Vector2(0,1),Vector2(2,-1),Vector2(-3,2)]:
			var screen := survey._camera.unproject_position(Vector3(d.x,0.0,d.y))
			var expected := Vector2(Relief.PROJECTION)*0.5+survey._project(d)*Relief.PROJECTION.x/Relief.SPAN
			expect(expected.distance_to(screen)<0.002,"orthographic overlay "+str([mode,d,screen,expected]))
	survey.sync(session.s,session.world,"",Rect2(),true,false,false)
	expect(not survey.visible,"hidden during other activity")
	session.begin(2,42,1,null,false) # Original street layout
	show_terrain("tavern")
	expect(survey._heights.is_empty() and survey._goal==Vector2(-1,-5),"new record clears previous geometry")
	host.queue_free()
	await process_frame
	await _open_map()
	print("Relief ",checks," checks, ",failures," failures. Haven triangles ",triangles)
	quit(1 if failures else 0)

func _open_map() -> void:
	var game := Game.new()
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	await process_frame
	var folder := game.archive._directory
	if not folder.begins_with("user://test_%s_" % OS.get_process_id()) or DirAccess.dir_exists_absolute(folder):
		printerr("Refusing non-fixture storage")
		quit(1)
		return
	game.controls.master = 0.0
	game.field.use_3d = true
	game.session.begin(1,1927,1,null,false) # Original street layout
	game._activate()
	game.set_physics_process(false)
	for i: int in 5:
		await process_frame
	var lens := game.hud.relief
	expect(lens.is_visible_in_tree() and lens._goal==Vector2(-5,0),"Haven begins at the farmhouse")
	var before := var_to_bytes([game.s.visited,game.s.pos,game.s.xp])
	if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args() and OS.get_user_data_dir().contains("EDILAS_QA_"):
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_png("res://evidence/relief.png")==OK,"capture")
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.pressed = down
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = lens.get_global_rect().get_center()
		root.push_input(click,true)
		await process_frame
	expect(game.atlas.visible and not game.hud.visible and game.paused(),"touch opens full atlas")
	expect(before==var_to_bytes([game.s.visited,game.s.pos,game.s.xp]),"tap changes no record progress")
	game._resume()
	await process_frame
	expect(lens.is_visible_in_tree(),"atlas dismissal returns relief")
	game._title()
	await process_frame
	expect(not lens.is_visible_in_tree(),"title hides relief")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
