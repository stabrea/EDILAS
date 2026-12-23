extends SceneTree
## Real room anchors, camera and action dispatch inside disposable QA storage.
const Main = preload("res://main.gd")
const Commute = preload("res://pilgrimage3d/commute.gd")
const Sites = preload("res://world/crossings.gd")
var checks := 0
var errors := 0
var app := Main.new()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL shop signs ",label)
		errors+=1

func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=point
	event.pressed=true
	app._unhandled_input(event)
	event.pressed=false
	app._input(event)

func refresh() -> void:
	app._target()
	app.field.refresh(app.s,app.target,"",Vector2i.ZERO,true,false)

func touch_use() -> void:
	# The main process reenables and lays out the overlay after the folio closes.
	await process_frame
	await process_frame
	check(app.touch._enabled and app.touch.visible,"touch overlay ready")
	var point := app.touch.button_rect("interact").get_center()
	for down: bool in [true,false]:
		var finger := InputEventScreenTouch.new()
		finger.position=point
		finger.index=8
		finger.pressed=down
		root.push_input(finger,true)
		Input.flush_buffered_events()
		await process_frame

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	app.testing=true
	app.touch_platform=true
	app.field.use_3d=true
	root.add_child(app)
	await process_frame
	app.session.begin(1,1927,1)
	app._activate()
	await process_frame
	for id: String in ["diner","beast_healer","orchard_stall"]:
		var place := "skyline" if id=="diner" else "beast_market"
		var station := Vector2(Sites.TARGETS[0 if id=="beast_healer" else 2])
		var sign := Vector3(4.236,2.452,-2.277) if id=="diner" else Vector3(station.x,1.471,-4.716)
		var route := "expedition:"+id
		app.session.move_to("room",place,0,1,station+Vector2.DOWN)
		for zoom: int in [2,3,4]:
			app.s.pos=station+Vector2.DOWN
			app.field.dungeon_zoom=zoom
			refresh()
			var scene := app.field._scene
			var aim := scene.camera.unproject_position(sign)
			check(aim.distance_to(scene.project(Vector2(sign.x,sign.z),sign.y))<.11,"camera agreement "+id)
			click(aim)
			check(app.stack==[route],"sign center "+id+" zoom "+str(zoom))
			app._resume()
			var edge := sign+Vector3(.15,.11,-.15) if id=="diner" else sign+Vector3(.67,.27,.07)
			click(scene.camera.unproject_position(edge))
			check(app.stack==[route],"sign perimeter "+id)
			app._resume()
			click(app.field.project(station)-Vector2(0,28))
			check(app.stack==[route],"original foot interaction "+id)
			app._resume()
			# The old list can live until the next frame after a move.
			app.s.pos=Vector2(0,-2)
			click(aim)
			check(app.stack.is_empty(),"stale target rejected "+id)
			refresh()
			click(scene.camera.unproject_position(sign))
			check(app.stack.is_empty(),"distant sign cannot open a different station "+id)
			app.s.pos=station+Vector2.DOWN
			refresh()
			await touch_use()
			check(app.stack==[route],"touch Use "+id+" zoom "+str(zoom))
			app._resume()
		if place=="skyline":
			_supper(app.field._scene._dressing._commute)
	await app.music.shutdown()
	app.queue_free()
	await process_frame
	print("Shop signs ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)

func _supper(crew: Commute) -> void:
	var s := app.s
	var mother := crew.riders[0]
	var piri := crew.riders[1]
	crew.sync(s,0,"normal",true)
	var before := mother.mesh
	var empty := piri.mesh
	s.flags.skyline_supper=1
	crew.sync(s,0,"normal",true)
	var packed := piri.mesh
	check(packed!=empty and before==mother.mesh,"Piri brings the closed tin")
	s.flags.skyline_supper=2
	crew.sync(s,2.0,"normal",false)
	check(piri.mesh==empty and before!=mother.mesh,"the conductor now carries it")
	var sealed := mother.mesh
	crew.sync(s,4.75,"normal",false)
	check(mother.mesh!=sealed and piri.mesh!=packed and piri.mesh!=empty,"both take a break")
	var cloth := piri.material_override as ShaderMaterial
	var reach: Vector3 = cloth.get_shader_parameter("reach")
	check((piri.transform*(Commute.BUN+reach)).distance_to(mother.transform*Commute.OFFER)<.001,"bun starts on tray")
	var paint: PackedColorArray = piri.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var grasp := 0
	for tint: Color in paint:
		if tint.a<.01: grasp+=1
	check(grasp>100,"hands and bun have reach weights")
	crew.sync(s,5.3,"normal",false)
	var rising: Vector3 = cloth.get_shader_parameter("reach")
	check(rising!=reach and rising.length()>.01,"lifting a bun")
	crew.sync(s,6,"normal",false)
	check(cloth.get_shader_parameter("reach")==Vector3.ZERO,"bun at Piri's mouth")
	check(mother.basis.z.normalized().dot(mother.position.direction_to(piri.position))>.8,"facing each other")
	crew.sync(s,0,"normal",true)
	var pose := [mother.transform,piri.transform,mother.mesh,piri.mesh]
	crew.sync(s,10,"normal",true)
	check(pose==[mother.transform,piri.transform,mother.mesh,piri.mesh] and cloth.get_shader_parameter("reach")==Vector3.ZERO,"still shared meal")
	s.flags.erase("skyline_supper")
