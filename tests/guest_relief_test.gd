extends SceneTree
## Only the fields delivered to the guest. No sockets, saves, or world data.
const Radar = preload("res://multiplayer/link_radar.gd")
const Relief = preload("res://multiplayer/lantern_relief.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL guest relief ",label)

func run() -> void:
	var board := Radar.new()
	board.custom_minimum_size = Vector2.ZERO
	board.size = Vector2(512,388)
	var cells := PackedByteArray()
	cells.resize(81)
	for i in 4: cells[9+i] = i+1
	var survey := {"cells":cells,"paused":false,"armed":true,"hp":58,"cooldown":0,
		"pilot":Vector2(-0.29,0.16),"spirit":Vector2(1.25,-1.4),"threats":[Vector2(2.1,1.7)]}
	board.sync(survey)
	root.add_child(board)
	await process_frame
	var stage := board.relief
	expect(stage!=null,"full-size survey has a 3D viewport")
	if not stage:
		quit(1)
		return
	expect(stage.own_world_3d and stage.gui_disable_input and board.mouse_filter==Control.MOUSE_FILTER_IGNORE,"isolated camera and no steering capture")
	expect(stage.size.x<=1024 and stage.render_target_update_mode!=SubViewport.UPDATE_ALWAYS,"bounded on-demand texture")
	expect(stage.terrain.size()==5,"only supported terrain types")
	for id in stage.terrain.size():
		var batch := stage.terrain[id]
		expect(batch.visible_instance_count==(77 if id==0 else 1),"tile count %d"%id)
		expect(batch.mesh.get_surface_count()==1,"one surface per terrain kind")
	expect(stage.terrain[1].mesh.get_aabb().size.y>0.6,"raised blocked tile")
	expect(stage.foes.visible_instance_count==1 and stage.foes.mesh.get_surface_count()==1,"exact enemy count")
	expect(stage.pilgrim.position==Vector3(-0.29,0,0.16) and stage.lantern.position==Vector3(1.25,0,-1.4),"host and guest at received coordinates")
	expect(stage.lantern._spark.visible,"ready bead")
	for p: Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2(3,-4)]:
		var camera_space := stage.camera.global_transform.basis.inverse()*Vector3(p.x,0,p.y)
		var seen := Vector2(camera_space.x,-camera_space.y)*Relief.SPAN.x/stage.camera.size
		expect(seen.is_equal_approx(Radar._point(p,Vector2.ZERO,1.0)),"same 3D and 2D projection")
	var stone := stage.terrain[1].mesh
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	survey.hp = 35
	board.sync(survey)
	expect(stage.render_target_update_mode==SubViewport.UPDATE_DISABLED and board.accessibility_description.contains("35"),"health update needs only the HUD")
	survey.cooldown = 8
	survey.spirit = survey.pilot
	survey.threats = []
	board.sync(survey)
	expect(stage.render_target_update_mode==SubViewport.UPDATE_ONCE,"position change requests one frame")
	expect(stage.foes.visible_instance_count==0 and not stage.lantern._spark.visible,"departed foes and mend availability clear")
	expect(stage.terrain[1].mesh==stone,"movement reuses geometry")
	survey.cells.fill(2)
	for i in 8: survey.threats.append(Vector2(i-4,-2))
	board.sync(survey)
	expect(stage.terrain[2].visible_instance_count==81 and stage.terrain[1].visible_instance_count==0,"terrain replacement")
	expect(stage.foes.visible_instance_count==8,"all reported enemies")
	board.configure(false,true,1.8)
	await process_frame
	expect(board.relief==stage and board._font_size>17,"contrast mode and large labels")
	board.size = Vector2(166,105)
	await process_frame
	expect(board.relief==null and board.packet.hp==35,"compact fallback keeps current data")
	board.size = Vector2(580,300)
	board.configure(true,true)
	await process_frame
	expect(board.relief==null,"reduced mode uses 2D")
	board.configure(false,false)
	expect(board.relief!=null,"normal mode restores the board")
	survey.paused = true
	board.sync(survey)
	await process_frame
	expect(board.relief==null and board.accessibility_description=="Host paused","pause hides stale survey")
	board.sync({})
	expect(board.accessibility_description.contains("Waiting") and board.packet.is_empty(),"disconnect clears the view")
	board.queue_free()
	await process_frame
	print("Guest relief ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
