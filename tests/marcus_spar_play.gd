extends SceneTree

const Game = preload("res://main.gd")
var held: Dictionary = {}

func key(code: Key, down: bool) -> void:
	if held.get(code,false) == down:
		return
	held[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _initialize() -> void:
	play.call_deferred()

func play() -> void:
	var out := OS.get_environment("EDILAS_SPAR_CAPTURE")
	if DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().contains("EDILAS_QA_") or not DirAccess.dir_exists_absolute(out):
		quit(2)
		return
	var game := Game.new()
	game.testing = true
	root.add_child(game)
	game.session.begin(1,34821,1)
	game._activate()
	game._open("social:npc:marcus")
	for button: Button in game.folio.rows:
		if button.get_meta("id") == "do:rematch:marcus":
			button.pressed.emit()
			break
	if game.s.mode != "arena" or game.s.arena.id != "marcus":
		quit(1)
		return
	var trace := FileAccess.open(out.path_join("trace.csv"),FileAccess.WRITE)
	trace.store_line("tick,x,bx,state,move,action,struck,guard,hurt,hit,life,posture")
	var costs: Array[float] = []
	for tick in 540:
		if game.s.mode != "arena":
			break
		var a: Dictionary = game.s.arena
		var gap := float(a.bx) - float(a.x)
		key(KEY_D,tick < 90 or (tick > 145 and gap > 29))
		key(KEY_A,(tick >= 90 and tick < 106) or (tick > 145 and gap < -29))
		key(KEY_V,tick >= 107 and tick < 174)
		key(KEY_W,tick == 210)
		key(KEY_G,tick == 180 or tick == 285)
		key(KEY_F,tick > 312 and tick % 45 < 15)
		await RenderingServer.frame_post_draw
		trace.store_line("%d,%.2f,%.2f,%s,%s,%s,%s,%s,%.3f,%.3f,%.1f,%.1f" % [tick,a.x,a.bx,a.state,a.move,a.action,a.struck,a.guard,a.hurt,a.hit,a.life,a.posture])
		if tick % 4 == 0:
			root.get_texture().get_image().save_png(out.path_join("frame%03d.png" % tick))
		if tick > 30:
			costs.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
	trace.close()
	costs.sort()
	print("Live spar process ms p50=",costs[costs.size()/2]," p95=",costs[int(costs.size()*0.95)]," frames=",costs.size())
	for code: int in held:
		key(code,false)
	await game.music.shutdown()
	game.queue_free()
	await create_timer(0.35,true,false,true).timeout
	quit(0)
