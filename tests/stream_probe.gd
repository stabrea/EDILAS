extends SceneTree
## Real renderer only. Uncapped wall times include presentation and GPU stalls.
## Same first and repeat crossings as the animated preview. Report where
## wall time is spent without assuming that a long draw is shader compilation.
class MeasuredGame extends "res://main.gd":
	# Optional renderer-only controls for a second diagnostic run. They do
	# not touch saved data, camera position or simulation.
	var isolate := OS.get_environment("EDILAS_PROBE_HIDE")
	var update_usec := 0
	var simulation_usec := 0
	func _process(dt: float) -> void:
		var start := Time.get_ticks_usec()
		super._process(dt)
		if isolate!="" and s and s.mode=="field" and s.pos.x<=-21 and is_instance_valid(field._scene):
			var view := field._scene
			match isolate:
				"water":
					view._wilds.hide()
					view._atmosphere.hide()
				"shark":view._wilds.hide()
				"terrain":
					for mesh: Node3D in view._ground.values():mesh.hide()
				"props":
					for item: Dictionary in view._objects.values():item.node.hide()
				"actors":view._cast.hide()
				"overlay":
					hud.hide()
					hud.relief.hide()
				"shadows":view._sun.shadow_enabled=false
				"contacts":view._contacts.hide()
				"effects":view._fx.hide()
				"lamps":
					view._guide.hide()
					for lamp: OmniLight3D in view._lanterns:lamp.hide()
				"world":view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
				"markers":field.self_modulate.a = 0.0
				"map":
					if hud.relief._projector:
						hud.relief._projector.render_target_update_mode = SubViewport.UPDATE_DISABLED
					hud.relief.hide()
				"stage":view._stage.hide()
				"pause_clock":s.elapsed=1.0
		update_usec += Time.get_ticks_usec()-start

	func _physics_process(dt: float) -> void:
		var start := Time.get_ticks_usec()
		super._physics_process(dt)
		simulation_usec += Time.get_ticks_usec()-start

var game := MeasuredGame.new()
var pre_draw_usec := 0
var rows: Array[Dictionary] = []

func mark_pre_draw() -> void:
	pre_draw_usec = Time.get_ticks_usec()

var timings := {}

func _initialize() -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().begins_with(OS.get_user_data_dir().get_base_dir().path_join("EDILAS_QA_")):
		quit(2)
		return
	run.call_deferred()

func measure(label: String) -> void:
	var hold := clampi(OS.get_environment("EDILAS_PROBE_HOLD").to_int(),0,600) if label=="stream" else 0
	var before := Time.get_ticks_usec()
	for i in 45+hold:
		await RenderingServer.frame_post_draw
		var after := Time.get_ticks_usec()
		if i>3 and label=="stream" and after-before>20000:
			print("PRE-ROLL us ",i," ",after-before)
		before = after
	var samples: Array[int] = []
	var previous := Time.get_ticks_usec()
	var draws := 0
	var triangles := 0
	for i in 180:
		game.update_usec = 0
		game.simulation_usec = 0
		if label.begins_with("stream"):
			game.s.pos = Vector2(-21.0-0.15*i,-2)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(now-previous)
		if label.begins_with("stream"):
			var scene := game.field._scene
			var draw_usec := now-pre_draw_usec
			var other_usec := now-previous-draw_usec-game.update_usec-game.simulation_usec
			var clipped := []
			for item: Dictionary in scene._objects.values():
				if item.fade>0.23:clipped.append(item.anchor.art)
			var row := {"pass":label,"clipped":clipped,"isolate":game.isolate,"i":i,"x":game.s.pos.x,"total":now-previous,
				"game":game.update_usec,"physics":game.simulation_usec,"draw":draw_usec,"other":other_usec,
				"elapsed":game.s.elapsed,"tell_faces":scene._fx._faces.size(),"mobs":game.s.battle.mobs.size(),"bakes":game.hud.relief._bakes,
				"target":game.target.get("id",""),"plants":scene._plants.size() if "_plants" in scene else 0,
				"bodies":scene._cast._bodies.size(),"objects":scene._objects.size(),"chunks":scene._ground.size(),
				"shark":scene._wilds.visible,"weather":game.s.weather,"lights":scene._warm.size(),
				"trees":preload("res://pilgrimage3d/trees.gd")._meshes.size()}
			rows.append(row)
		previous=now
		draws=maxi(draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		triangles=maxi(triangles,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	samples.sort()
	timings[label]={"frames":samples.size(),"p50_ms":samples[89]/1000.0,"p95_ms":samples[170]/1000.0,"max_ms":samples.back()/1000.0,"peak_draws":draws,"peak_primitives":triangles}
	print(label," ",timings[label])

func run() -> void:
	RenderingServer.frame_pre_draw.connect(mark_pre_draw)
	game.testing = true
	root.add_child(game)
	game.field.use_3d = true
	game._action("start")
	game._select("slot:1")
	await measure("designer")
	game.pages.world_seed = 1927
	game.creator._commit()
	game._resume()
	await measure("haven")
	game.session.move_to("room","home",0)
	await measure("farmhouse")
	game.session.move_to("room","rainmarket",0,1,Vector2(0,1))
	game.s.flags.market_lights=true
	game.s.minute=1170
	game.s.weather="rain"
	await measure("quay")
	game.s.weather="clear"
	game.s.minute=620
	game.session.move_to("field","",0,1,Vector2(-21,-2))
	await measure("stream")
	game.s.pos=Vector2(-21,-2)
	await measure("stream_warm")
	RenderingServer.frame_pre_draw.disconnect(mark_pre_draw)
	for row: Dictionary in rows:
		if row.total>16000: print("SLOW us ",row)
	var target := OS.get_environment("REL")
	var path := target+"/logs/stream-trace.json" if target!="" else "user://stream-trace.json"
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"gpu":RenderingServer.get_video_adapter_name(),"backend":RenderingServer.get_current_rendering_method(),"resolution":str(root.size),"phases":timings,"samples_us":rows},"  "))
		f.close()
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	quit()
