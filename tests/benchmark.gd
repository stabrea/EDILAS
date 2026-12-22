extends SceneTree
## Run using the unmodified desktop renderer. All scenario construction is
## explicit, and the Main scene isolates fixture writes before its _ready().
## Modes --fast, --map-only, --latency, --soak, or no argument for the base route.
## See docs/performance.md for measurement scope and command lines.
const Game = preload("res://main.gd")
const Encounter = preload("res://combat/encounters.gd")
const Entry = preload("res://view/grid.gd").Entry
const FIELD_SEED := 1927
const TRIPS := 50
const MIB := 1048576.0

var game: Game
var report: Dictionary = {}
var long_run := false
var short_run := false
var chart_only := false
var response_only := false
var observed_strike := -1
var failed := false
var output: String
var viewport: RID
var save_times: Array[int] = []
var raw := PackedStringArray(["phase,frame_us,viewport_cpu_ms,viewport_gpu_ms,draw_calls,nodes,mobs,x,y"])
var counters: Dictionary = {}
var raw_file: FileAccess

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	short_run = "--fast" in args
	long_run = "--soak" in args
	response_only = "--latency" in args
	chart_only = "--map-only" in args
	if int(short_run)+int(long_run)+int(response_only)+int(chart_only) > 1:
		printerr("Select one performance mode.")
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		printerr("This benchmark requires an actual render surface.")
		quit(2)
		return
	var label := "soak" if long_run else "quick" if short_run else "route"
	if chart_only:
		label = "chart"
	if response_only:
		label = "input"
	output = "res://evidence/perf-%s-%d" % [label, OS.get_process_id()]
	while FileAccess.file_exists(output + ".json") or FileAccess.file_exists(output + ".csv"):
		output += "_"
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	if not ok:
		failed = true
		printerr("FAILED: ", note)

func _stamp() -> Dictionary:
	var voices := 0
	for player: Node in game.music.get_children():
		if player is AudioStreamPlayer and player.playing:
			voices += 1
	return {
		"nodes":get_node_count(),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"orphans":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"memory_MiB":snappedf(OS.get_static_memory_usage()/MIB,0.01),
		"peak_MiB":snappedf(OS.get_static_memory_peak_usage()/MIB,0.01),
		"texture_MiB":snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MIB,0.01),
		"voices":voices,
		"rendered":Engine.get_frames_drawn(),
		"physics":Engine.get_physics_frames()
	}

func _summary(data: Array[int]) -> Dictionary:
	if data.is_empty():
		return {}
	var sorted := data.duplicate()
	sorted.sort()
	var n := sorted.size()
	var spikes := 0
	var slow := 0
	for item: int in sorted:
		spikes += int(item > 100000)
		slow += int(item > 33300)
	return {
		"n":n, "p50":sorted[ceili(0.5*n)-1]/1000.0, "p95":sorted[ceili(0.95*n)-1]/1000.0,
		"p99":sorted[ceili(0.99*n)-1]/1000.0, "max":sorted[n-1]/1000.0, "over100ms":spikes,
		"over33ms":slow, "total_s":snappedf(float(sorted.reduce(_add,0))/1e6,0.001)
	}

func _add(a: int, b: int) -> int:
	return a + b

func _phase(id: String, seconds: float, scripted: Callable = Callable(), count: int = 0) -> void:
	var duration: Array[int] = []
	var cpu: Array[int] = []
	var gpu: Array[int] = []
	var stamp := _stamp()
	var samples := 0
	var calls := 0
	var max_rows := 0
	var max_monsters := 0
	var peak_chunks := 0
	var start := Time.get_ticks_usec()
	var last := start
	var elapsed := 0.0
	while samples < count or elapsed < seconds:
		if scripted.is_valid():
			scripted.call(samples)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var delta := now-last
		elapsed = float(now-start)/1000000.0
		last = now
		var frame_cpu := RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		var frame_gpu := RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu.append(roundi(frame_cpu*1000.0))
		gpu.append(roundi(frame_gpu*1000.0))
		duration.append(delta)
		var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		calls = maxi(draw_calls,calls)
		var n := 0
		var p := Vector2.ZERO
		if game.s:
			n = game.s.battle.mobs.size()
			p = game.s.pos
			peak_chunks = maxi(peak_chunks,game.session.world.atlas.chunks.size())
			if game.s.mode != "arena":
				max_rows = maxi(max_rows,game.field._visible_rows.size())
		max_monsters = maxi(max_monsters,n)
		raw.append("%s,%d,%.3f,%.3f,%d,%d,%d,%.3f,%.3f" % [id,delta,frame_cpu,frame_gpu,draw_calls,get_node_count(),n,p.x,p.y])
		samples += 1
	var end := _stamp()
	var stats := _summary(duration)
	report.phases[id] = {"wall_ms":stats, "viewport_cpu_ms":_summary(cpu), "viewport_gpu_ms":_summary(gpu),
		"max_draw_calls":calls,"max_rows":max_rows,"max_mobs":max_monsters,"max_chunks":peak_chunks,
		"begin":stamp,"end":end}
	print("PERF ",id," ",stats," max_dc=",calls," rows=",max_rows," mobs=",max_monsters," cpu95=",report.phases[id].viewport_cpu_ms.p95," gpu95=",report.phases[id].viewport_gpu_ms.p95," MiB=",end.memory_MiB)
	_check(end.rendered >= stamp.rendered + samples-1,"No render surface for " + id)
	raw_file.store_string("\n".join(raw)+"\n")
	raw_file.flush()
	raw.clear()

func _populate() -> void:
	var s := game.s
	# A deliberately impossible density, for animation, depth sort and
	# encounter scheduling stress. Normal play admits few simultaneous attackers.
	for y in range(10):
		for x in range(20):
			var p := Vector2((x-9.5)*0.43+(y-4.5)*0.45,(y-4.5)*0.45-(x-9.5)*0.43)
			s.battle.mobs.append(Encounter.create(s,"fixture_%d_%d" % [x,y],p,0,"Green Slime"))
	_check(s.battle.mobs.size() >= 200, "Missing stress actors")

func _build() -> void:
	for y in range(-8,9):
		for x in range(-8,9):
			var cell := Vector2i(x,y)
			var tile := game.session.world.tile(cell)
			if tile.solid or cell.length() < 1.6:
				continue
			var parts := ["floor","wall","iron_beam","roof"]
			if posmod(x+y,4) == 0:
				parts = ["floor","lantern"]
			if posmod(x+y,4) == 1:
				parts = ["floor","stove"]
			game.s.blocks[cell] = parts
	report.stacked_columns = game.s.blocks.size()

func _store(_i: int) -> void:
	var start := Time.get_ticks_usec()
	var ok := game.save(false)
	save_times.append(Time.get_ticks_usec()-start)
	_check(ok, "Rejected synthetic save " + game.archive.error)

func _transition(i: int) -> void:
	if i%2 == 0:
		game.session.enter("tavern")
	else:
		game.session.leave()

func _loop(i: int) -> void:
	if i == 0 or game.s.pos.x > 20.5:
		Input.action_release("ed_right")
		Input.action_release("ed_down")
		Input.action_press("ed_left",1.0)
		Input.action_press("ed_up",0.5)
	elif game.s.pos.x < 12.5:
		Input.action_release("ed_left")
		Input.action_release("ed_up")
		Input.action_press("ed_right",1.0)
		Input.action_press("ed_down",0.5)
	if game.s.pos.x > 16 and not counters.get("right",false):
		counters["right"] = true
		counters["crossings"] = int(counters.get("crossings",0))+1
	elif game.s.pos.x < 16 and counters.get("right",false):
		counters["right"] = false
		counters["crossings"] = int(counters.get("crossings",0))+1

func _release() -> void:
	for action: String in ["ed_right","ed_left","ed_down","ed_up","ed_guard","ed_attack"]:
		Input.action_release(action)

func _menu(_n: int) -> void:
	if game.atlas.visible:
		game._resume()
	else:
		game._map()

func _observe_strike() -> void:
	# This signal follows the actual field _draw. Verify the frame contains the
	# protagonist in the attack pose and the simulation has accepted this command.
	if game.s.battle.swing <= 0 or game.s.battle.hurt > 0 or game.s.battle.roll > 0:
		return
	for entry: Entry in game.field._visible_rows:
		if entry.kind == Entry.Kind.HERO:
			observed_strike = int(game.s.battle.sequence)
			return

func _tap(down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = game.controls.keys.attack
	key.physical_keycode = key.keycode
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func _response(trials: int) -> void:
	game.field.draw.connect(_observe_strike)
	var times: Array[int] = []
	var budget := Time.get_ticks_msec() + 90000
	for i: int in trials:
		var b := game.s.battle
		while b.swing > 0.0 or b.recover > 0.0 or game.s.stamina < 50.0 or game.controls.awaiting_release:
			if Time.get_ticks_msec() > budget:
				_check(false,"Stuck in recovery")
				return
			await RenderingServer.frame_post_draw
		# Offset the starting frame so commands do not line up with the same
		# physics/render cadence throughout a sequence of swings.
		for frame: int in range(i%5 + 1):
			await RenderingServer.frame_post_draw
		var expected := int(b.sequence) + 1
		var start := Time.get_ticks_usec()
		_tap(true)
		while observed_strike < expected and Time.get_ticks_usec()-start < 500000:
			await RenderingServer.frame_post_draw
		var elapsed := Time.get_ticks_usec()-start
		_tap(false)
		if observed_strike != expected:
			_check(false,"Strike %d never appeared in the field" % expected)
			return
		times.append(elapsed)
	game.field.draw.disconnect(_observe_strike)
	report.attack_ms = _summary(times)
	report.strikes_us = times
	print("Input to drawn strike ", report.attack_ms)

func _run() -> void:
	if "--hd" in OS.get_cmdline_user_args():
		# Window managers can constrain a launch request to the desktop size.
		# Re-request the size after startup and keep the actual result on record.
		root.size = Vector2i(1920,1080)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec()
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	game = Game.new()
	game.testing = true
	root.add_child(game)
	var private_root := "user://test_%s_" % OS.get_process_id()
	if not game.archive._directory.begins_with(private_root) or DirAccess.dir_exists_absolute(game.archive._directory):
		printerr("Expected a fresh, isolated QA archive.")
		quit(2)
		return
	await RenderingServer.frame_post_draw
	var title := Time.get_ticks_usec()
	var screen := DisplayServer.window_get_current_screen()
	report = {"engine":Engine.get_version_info().string,"platform":OS.get_name(), "os":OS.get_version(),
		"cpu":OS.get_processor_name(),"gpu":RenderingServer.get_video_adapter_name(),
		"backend":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),
		"resolution":str(root.size),"view":str(root.get_visible_rect().size),
		"frame_image":str(root.get_texture().get_image().get_size()),
		"scale":DisplayServer.screen_get_scale(screen),"refresh_hz":DisplayServer.screen_get_refresh_rate(screen),
		"vsync":DisplayServer.window_get_vsync_mode(),"audio":AudioServer.get_driver_name(),
		"title_ms":title/1000.0,"node_to_title_ms":(title-first)/1000.0,"seed":FIELD_SEED,"phases":{},
		"utc":Time.get_datetime_string_from_system(true),"source":{}}
	print("Machine ", report)
	raw_file = FileAccess.open(output + ".csv", FileAccess.WRITE)
	for file: String in [
		"project.godot", "main.gd", "core/archive.gd", "core/session.gd", "world/terrain.gd",
		"view/field.gd", "view/ground.gd", "view/motion.gd", "view/air.gd", "actors/actors.gd",
		"combat/combat.gd", "combat/encounters.gd", "arena/stage.gd", "ui/shell.gd",
		"cartography/map.gd", "cartography/chart.gd", "cartography/ink.gd", "audio/director.gd", "tests/benchmark.gd"
	]:
		report.source[file] = FileAccess.get_sha256("res://"+file)
	await _phase("title",0.4 if short_run else 1)
	game.music.activate()
	game._action("start")
	game._select("slot:2")
	game.pages.world_seed = FIELD_SEED
	var start := Time.get_ticks_usec()
	game._select("begin:0")
	await RenderingServer.frame_post_draw
	report.begin_ms = (Time.get_ticks_usec()-start)/1000.0
	game._resume()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	print("Begin ms ", report.begin_ms)
	_check(game.s.slot == 2 and game.archive.occupied(2),"Initial state did not persist to QA record")
	await _phase("haven",1 if short_run or chart_only or response_only else 65)
	if response_only:
		await _response(50)
		await _finish()
		return
	await _phase("map_toggle",0,_menu,12 if short_run else 100)
	game._map()
	await _phase("map_open",0.5 if short_run else 3)
	game._resume()
	if chart_only:
		await _finish()
		return
	await _phase("saves",0,_store,24)
	report.saves_ms = _summary(save_times)
	var dir := game.archive._directory
	report.biggest_file_bytes = 0
	for slot in 2:
		var handle := FileAccess.open(dir + "/2.%d.edilas" % slot,FileAccess.READ)
		if handle:
			report.biggest_file_bytes = maxi(report.biggest_file_bytes,handle.get_length())
	print("Record ",report.saves_ms," bytes ",report.biggest_file_bytes)
	await _phase("warm_doors",0,_transition,10)
	await _phase("doors",0,_transition,2*TRIPS)
	await _phase("idle_after_doors",0.2 if short_run else 2)
	_check(game.s.mode == "field" and game.s.slot == 2, "Return failed")
	var before: Dictionary = report.phases.doors.begin
	var after: Dictionary = report.phases.doors.end
	report.memory_delta_percent = snappedf(100.0*(after.memory_MiB - before.memory_MiB)/before.memory_MiB,0.01)
	_check(after.nodes == before.nodes, "New nodes after repeated travel")
	_check(after.orphans == before.orphans, "Lost node after repeated travel")
	# Two scripted scene fixtures accelerate access to the streaming boundary
	# and battle. This is a profiling test, not unrestricted campaign play.
	game.session.move_to("field","",0,1,Vector2(15,0))
	game.s.weather = "rain"
	Input.action_press("ed_guard")
	await _phase("rain_crossing",5 if short_run else 35,_loop)
	_release()
	report.crossings = counters.get("crossings",0)
	print("x=16 crossings ",report.crossings)
	_check(report.crossings > 0,"Boundary not crossed")
	game.session.move_to("dungeon","dungeon0",0)
	await _phase("mine",1 if short_run else 5)
	game.session.move_to("field","",0)
	game.session.fight("harvest",true)
	await _phase("arena",1 if short_run else 5)
	if game.s.mode == "arena":
		game.session._resolve_match("lost")
	game.session.move_to("field","",0)
	_build()
	await _phase("stacked_home",1 if short_run else 5)
	game.s.blocks.clear()
	game.session.combat.enter(game.s)
	_populate()
	await _phase("crowd",2 if short_run else 10)
	var rendered_mobs := 0
	for e in game.field._visible_rows:
		if e.kind == Entry.Kind.ENEMY:
			rendered_mobs += 1
	report.rendered_mobs = rendered_mobs
	_check(rendered_mobs >= 200,"Did not render full synthetic crowd")
	game.session.move_to("field","",0)
	if long_run:
		_write()
		for cycle: int in 10:
			var part := "lap_%02d" % cycle
			await _phase(part + "_haven", 20)
			game.session.enter("home")
			await _phase(part + "_home",5)
			game.session.leave()
			game.session.move_to("field","",0,1,Vector2(15,0))
			var prior_crossings := int(counters.get("crossings",0))
			counters["right"] = false
			game.s.hp = game.s.max_hp
			game.s.stamina = game.s.max_stamina
			Input.action_press("ed_guard")
			await _phase(part + "_rain",25,_loop)
			_release()
			_check(not game.paused() and int(counters.crossings) > prior_crossings, "No road activity in "+part)
			game.session.move_to("dungeon","dungeon0",0)
			await _phase(part + "_mine",5)
			game.session.move_to("field","",0)
			game.session.enter("tavern")
			await _phase(part + "_tavern",5)
			game.session.leave()
			_check(game.s.mode == "field" and game.s.slot == 2, "Wrong route or slot after "+part)
			_check(game.archive.error == "", "Checkpoint failed during "+part)
			report.completed_laps = cycle+1
			_write()
	await _finish()

func _finish() -> void:
	_release()
	raw_file.close()
	_write()
	await game.music.shutdown()
	_cleanup(game.archive._directory)
	quit(int(failed))

func _write() -> void:
	report.ok = not failed and (not long_run or int(report.get("completed_laps",0)) >= 10)
	var json := FileAccess.open(output + ".json",FileAccess.WRITE)
	json.store_string(JSON.stringify(report,"\t",true,true)+"\n")
	json.close()
	var status := "PASS"
	if failed:
		status = "FAIL"
	elif long_run and int(report.get("completed_laps",0)) < 10:
		status = "IN PROGRESS"
	print("PERF ", status," ",output)

func _cleanup(dir: String) -> void:
	if not dir.begins_with("user://test_%s_" % OS.get_process_id()):
		return
	for copy in 2:
		var path := dir.path_join("2.%d.edilas" % copy)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
