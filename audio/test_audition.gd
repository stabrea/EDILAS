extends SceneTree

## Optional listening reel. Real-time capture from the private game bus only.
## Usage: ./godot --headless --audio-driver Dummy --path . --script res://audio/test_audition.gd -- /tmp/unique-name.wav
const State := preload("res://core/state.gd")
const Director := preload("res://audio/director.gd")

var pcm := PackedByteArray()
var capture := AudioEffectCapture.new()
var d := Director.new()
var s := State.new()
var target := ""

func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	if AudioServer.get_driver_name() != "Dummy" or args.size() != 1:
		printerr("Pass --audio-driver Dummy and -- /path/to/new.wav")
		quit(1)
		return
	target = args[0]
	if not target.is_absolute_path() or not target.ends_with(".wav") or FileAccess.file_exists(target):
		printerr("Pass an absolute, unused path ending in .wav")
		quit(1)
		return
	root.add_child(d)
	capture.buffer_length = .5
	AudioServer.add_bus_effect(d._index("game"),capture)
	d.activate()
	await _play("Haven", 5.1)
	s.sound("chop")
	await _play("Timber", .91)
	s.sound("door")
	s.mode = "room"
	s.place = "tavern"
	await _play("Rusty Tankard", 2.04)
	s.sound("cook")
	await _play("Kitchen", .82)
	s.sound("pour")
	await _play("Service", 1.51)
	s.sound("coin")
	await _play("Payment", .6)
	s.weather = "rain"
	s.pos = Vector2(54,0)
	s.region = 1
	s.mode = "field"
	s.place = ""
	await _play("Rotwood",3.45)
	s.mode = "dungeon"
	s.place = "dungeon1"
	s.weather = "clear"
	s.sound("door")
	await _play("Descent",2.3)
	s.sound("mine")
	await _play("Quartz",1.16)
	s.mode = "arena"
	s.place = "source"
	s.region = 6
	s.arena = {"phase":1, "id":"source"}
	s.sound("phase")
	await _play("The Source",1.9)
	s.sound("warning:L")
	await _play("Windup",.41)
	s.sound("parry")
	await _play("Deflect",1.7)
	s.arena.phase = 2
	s.sound("phase")
	await _play("Fragments",2.1)
	s.arena.phase = 3
	s.sound("phase")
	await _play("Blackout",2.5)
	s.arena.phase = 4
	s.sound("phase")
	await _play("Five artifacts",3.5)
	s.sound("swing")
	await _play("Blade",.135)
	s.sound("critical")
	await _play("Impact",.34)
	s.sound("victory")
	s.mode = "field"
	s.place = ""
	s.story.source = true
	await _play("Release",3.55)
	s.ending = "sacrifice"
	s.mode = "room"
	s.place = "home"
	s.region = 0
	s.minute = 1310
	s.sound("sacrifice")
	await _play("Embers",4.55)
	# Fade this review excerpt only, preserving the in-game mix.
	for k in range(12):
		d.mix((11-k)/12.0,1,1,1)
		await _play("", .08)
	await d.shutdown()
	d.free()
	if capture.get_discarded_frames() > 0 or FileAccess.file_exists(target):
		printerr("Capture discarded frames or target already exists")
		quit(2)
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = roundi(AudioServer.get_mix_rate())
	wav.stereo = true
	wav.data = pcm
	var status := wav.save_to_wav(target)
	print("Recorded %.3fs to %s (%s)" % [wav.get_length(),target,error_string(status)])
	quit(status)

func _play(label: String, duration: float) -> void:
	if label != "":
		print("%05.2f  %s" % [pcm.size() / (AudioServer.get_mix_rate()*4.0), label])
	var finish := Time.get_ticks_usec()+roundi(duration*1000000)
	while Time.get_ticks_usec() < finish:
		d.update(s)
		await process_frame
		var count := capture.get_frames_available()
		if count == 0:
			continue
		var buffer := capture.get_buffer(count)
		var pos := pcm.size()
		pcm.resize(pos+buffer.size()*4)
		for v: Vector2 in buffer:
			pcm.encode_s16(pos, roundi(clampf(v.x,-1,1) * 32767))
			pcm.encode_s16(pos+2, roundi(clampf(v.y,-1,1) * 32767))
			pos += 4
