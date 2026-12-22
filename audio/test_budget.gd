extends SceneTree

## Real-time audio-only load. Measures main thread work for update + _process,
## plus peak and continuity on the audio server. No rendering, game logic,
## test setup, test capture or OS output is included in scripting percentiles.
const Director := preload("res://audio/director.gd")
const State := preload("res://core/state.gd")
var d := Director.new()
var capture := AudioEffectCapture.new()
var peak := 0.0
var frames := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		printerr("Budget check requires --audio-driver Dummy")
		d.free()
		quit(2)
		return
	Engine.max_fps = 60
	var start := Time.get_ticks_usec()
	root.add_child(d)
	d.set_process(false)
	d.activate()
	var ready_us := Time.get_ticks_usec() - start
	capture.buffer_length = .75
	AudioServer.add_bus_effect(d._index("game"),capture,1)
	var metrics := PackedInt32Array()
	var s := State.new()
	s.weather = "storm"
	s.region = 1
	s.pos = Vector2(48,0)
	s.hp = 18
	s.battle = {"aggro":true,"mobs":[]}
	for i in 200:
		s.battle.mobs.append({"active":true, "titan":i==199})
	var tick := 0
	var previous := Time.get_ticks_usec()
	start = previous
	while tick < 1800:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := minf(.1, (now-previous)*.000001)
		previous = now
		s.pos.x += dt * 2
		if tick%5 == 0:
			s.sound(["swing","critical","parry","warning:R","shoot","dodge","hurt","hit"][(tick/5)%8])
		if tick%12 == 0:
			s.sound("cast")
		if tick%45 == 0:
			s.sound("phase")
		if tick == 900:
			s.mode = "arena"
			s.place = "source"
			s.arena = {"id":"source","phase":4}
			s.region = 6
		var t := Time.get_ticks_usec()
		d.update(s)
		d._process(dt)
		metrics.append(Time.get_ticks_usec()-t)
		if tick%6 == 0:
			_drain()
		tick += 1
	_drain()
	var elapsed := (Time.get_ticks_usec()-start)*.000001
	var dropped := capture.get_discarded_frames()
	await d.shutdown()
	d.free()
	metrics.sort()
	print("Audio budget • Godot ",Engine.get_version_info().string," ",OS.get_name()," ",OS.get_processor_name())
	print("Director ready %d us excluding preload. %d frames over %.2f s. update + process p50/p95/p99/max %d/%d/%d/%d us" % [ready_us,metrics.size(),elapsed,metrics[900],metrics[1710],metrics[1782],metrics[1799]])
	print("Pre-limiter peak %.2f dBFS in %d stereo frames. Dropped %d" % [linear_to_db(peak),frames,dropped])
	quit(0 if peak > .01 and peak < 1.0 and dropped == 0 else 1)

func _drain() -> void:
	var n := capture.get_frames_available()
	if n <= 0:
		return
	frames += n
	for value: Vector2 in capture.get_buffer(n):
		peak = maxf(peak,maxf(absf(value.x),absf(value.y)))
