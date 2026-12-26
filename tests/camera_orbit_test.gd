extends SceneTree
## Geometry, culling and presentation use the same frame at any heading.
## Input-event coverage is in orbit_inputs_test.
const Game = preload("res://main.gd")
var game := Game.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures<12:printerr("FAIL orbit frame ",label)
		failures += 1

func run() -> void:
	game.testing = true
	game.touch_platform = true
	game.field.use_3d = true
	root.size = Vector2i(1280,720)
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	game.session.begin(1,1927,1,null,false) # Original street layout
	game._activate()
	var s := game.s
	var field := game.field
	var orbit := field.orbit
	var scene := field._scene
	var map := game.hud.relief
	game.controls.reduced = true
	for where: Array in [["field","",Vector2(-24,-2)],["room","home",Vector2(2,-2)],["room","tavern",Vector2(0,1)],["room","skyline",Vector2(1,0)],["dungeon","dungeon0",Vector2(0,8)]]:
		game.session.move_to(where[0],where[1],0,1,where[2])
		orbit.reset_view(true)
		game._render(0.02)
		var normal : float = scene.camera.size
		var rear: Vector2 = scene._down
		var origin := s.pos
		var bakes := map._bakes
		for k in 12:
			orbit.drag(Vector2(1280.0/12.0,320.0 if k%2 else -320.0),Vector2(1280,720))
			orbit.magnify(999.0 if k%3==0 else 0.001)
			game._render(0.02)
			check(scene.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"perspective on every turn")
			check(scene.chase.arm>=.919 and scene.chase.arm<=6.35 and scene.camera.size>=.58 and scene.camera.size<9.0,"safe boom and field of view")
			check(scene._pitch>=0.084 and scene._pitch<=1.281,"pitch bounds")
			check(scene._ground.size()<60,"finite streaming window")
			check(s.pos.is_equal_approx(origin),"camera never moves actor")
			check(scene._right.dot(scene._down)<.0001,"orthogonal plane")
			check(map._bakes==bakes,"survey mesh stable during turn")
			for p: Vector2 in [s.pos,s.pos-scene._down*2+scene._right,s.pos-scene._down*3]:
				var screen := field.project(p)
				check(field.unproject(screen).distance_to(p)<.0001,"floor inverse")
				for h:float in [0.0,1.64]:
					var real:=scene.camera.unproject_position(Vector3(p.x,h,p.y))
					check(real.distance_to(scene.project(p,h))<.12,"real projection at "+str([where,k,h]))
			for axis: Vector2 in [Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2(-1,-1)]:
				var dir:=field.direction(axis)
				check(absf(dir.length()-1)<.001,"steering normalized")
				var local:=Vector2(dir.dot(scene._right),dir.dot(scene._down))
				check(local.normalized().dot(axis.normalized())>.9999,"steering in the heading plane")
			if where[0]=="field":
				# The upper corners can see sky now. Check the near visible
				# ground by intersecting an independent ray with the floor.
				for ratio:Vector2 in [Vector2(.03,.03),Vector2(.97,.03),Vector2(.03,.97),Vector2(.97,.97)]:
					var ray:=scene.camera.project_ray_normal(scene.size*ratio)
					var pixel:=field.unproject(scene.size*ratio)
					if ray.y>=-.00001 or pixel.distance_to(s.pos)>11.:
						check(pixel.is_finite() and pixel.distance_to(s.pos)>10.99,"sky has no nearby interaction")
					else:
						var true_hit:=scene.camera.global_position-ray*scene.camera.global_position.y/ray.y
						var tile:=Vector2i(pixel.round())
						check(pixel.distance_to(Vector2(true_hit.x,true_hit.z))<.002,"pick matches viewport ray")
						check(scene._ground.has(Vector2i(tile.x>>3,tile.y>>3)),"visible floor streamed")
			if orbit.zoom>4.0:
				var face := scene.project(s.pos,1.62)
				check(face.y>90 and face.y<scene.size.y-110,"readable head in close framing")
				check(not game.hud.visible and game._view_return.visible and field._marker_layout().is_empty(),"close shot removes clutter")
				check(not game._view_return.get_rect().has_point(face),"reset clear of face")
			else:
				check(game.hud.visible and not game._view_return.visible,"HUD returns")
				check(map._down.is_equal_approx(scene._down),"map follows heading")
			await process_frame
		orbit.reset_view(true)
		game._render(.02)
		check(is_equal_approx(scene.camera.size,normal) and scene._down.is_equal_approx(rear),"reset native framing")
	game.session.move_to("field","",0,1,Vector2(-6,-2))
	s.facing=Vector2(-1,-1).normalized()
	orbit.reset_view(true)
	game._render(.02)
	check(scene._objects.home.fade>0.23,"front house cuts away")
	orbit.drag(Vector2(640,0),Vector2(1280,720))
	game._render(.02)
	check(scene._objects.home.fade==0,"house restores behind")
	s.pos=Vector2(-4,2)
	game._render(.02)
	check(scene._objects.home.fade>0.23,"rear house cuts away")
	orbit.magnify(5.8)
	game._render(.02)
	game._view_return.pressed.emit()
	game._render(.02)
	check(orbit.zoom==1.0 and game.hud.visible,"reset button")
	orbit.magnify(5.8)
	game._render(.02)
	game._open("root:pause")
	game._render(.02)
	check(not game._view_return.visible and game.folio.visible,"menu owns view")
	game._resume()
	game._render(.02)
	check(game._view_return.visible,"reset available again")
	s.battle.aggro=true
	game._render(.02)
	check(game.hud.visible and not game._view_return.visible and scene._pitch>=.49 and scene.chase.arm>=.919 and not scene.portrait,"danger restores view")
	orbit.reset_view(true)
	game.controls.reduced=false
	orbit.drag(Vector2(225,-188),Vector2(1280,720))
	orbit.magnify(2.5)
	game._render(.016)
	check(orbit.zoom>1.0 and orbit.zoom<2.5,"smooth normal controls")
	for i in 55:game._render(.016)
	check(absf(orbit.zoom-1.68)<.001,"cap remains during aggro")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Camera orbit ",checks," checks, ",failures," failures")
	quit(int(failures>0))
