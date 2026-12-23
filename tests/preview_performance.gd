extends SceneTree
## Real renderer only. Uncapped wall times include presentation and GPU stalls.
const Game = preload("res://main.gd")
var game := Game.new()
var timings := {}

func _initialize() -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().begins_with(OS.get_user_data_dir().get_base_dir().path_join("EDILAS_QA_")):
		quit(2)
		return
	run.call_deferred()

func measure(label: String) -> void:
	for i in 45:
		await RenderingServer.frame_post_draw
	var samples: Array[int] = []
	var previous := Time.get_ticks_usec()
	var draws := 0
	var triangles := 0
	for i in 180:
		if label=="stream":
			game.s.pos = Vector2(-21.0-0.15*i,-2)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(now-previous)
		previous=now
		draws=maxi(draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		triangles=maxi(triangles,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	samples.sort()
	timings[label]={"frames":samples.size(),"p50_ms":samples[89]/1000.0,"p95_ms":samples[170]/1000.0,"max_ms":samples.back()/1000.0,"peak_draws":draws,"peak_primitives":triangles}
	print(label," ",timings[label])

func run() -> void:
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
	game.session.move_to("dungeon","dungeon0",0,1)
	await measure("mine")
	game.session.move_to("field","",0)
	game.session.fight("marcus",true)
	await measure("duel")
	var f:=FileAccess.open("res://evidence/preview-performance.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"gpu":RenderingServer.get_video_adapter_name(),"backend":RenderingServer.get_current_rendering_method(),"resolution":str(root.size),"phases":timings},"  "))
	f.close()
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	quit()
