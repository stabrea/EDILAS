extends SceneTree

## Local, disposable, muted driver. Exercises the actual mix graph using
## AudioEffectCapture and never touches live profiles or the user's output.
const Director := preload("res://audio/director.gd")
const State := preload("res://core/state.gd")
const Score := preload("res://audio/score.gd")
const Cues := preload("res://audio/cues.gd")
const Maker := preload("res://audio/make_bank.gd")
var failures := 0
var checks := 0
var notes := 0
var max_live := 0
var max_fx := 0
var max_beds := 0
var max_score := 0
var max_pending := 0
var cap := AudioEffectCapture.new()
var raw_cap := AudioEffectCapture.new()
var output_cap := AudioEffectCapture.new()
var output_peak := .0
var output_pcm := PackedByteArray()
var output_path := OS.get_environment("EDILAS_AUDIO_CAPTURE")
var raw_peak := .0
var frames := 0
var power := .0
var peak := .0
var channel_power := Vector2.ZERO

func _initialize() -> void:
	_run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _note(id: String, offset: int, volume: float) -> void:
	notes += 1
	verify(Maker.DURATION.has(id) and absi(offset) <= 31 and is_finite(volume) and volume <= 0, "note %s" % id)

func _inspect_bank(d: Director) -> void:
	verify(d._clips.size() == Maker.DURATION.size(), "bank count")
	var pcm := 0
	for id: String in Maker.DURATION:
		var sample: AudioStreamWAV = d._clips[id]
		var data := sample.data
		pcm += data.size()
		verify(sample.mix_rate == Maker.RATE and sample.format == AudioStreamWAV.FORMAT_16_BITS, "format %s" % id)
		verify(absf(sample.get_length()-float(Maker.DURATION[id])) < .002, "length %s" % id)
		var highest := 0
		for i in range(0, data.size(), 2):
			highest = maxi(highest, absi(data.decode_s16(i)))
		verify(highest > 2000 and highest <= 28201, "headroom %s" % id)
		if id in Maker.BEDS:
			var end_byte := sample.loop_end * 4
			verify(sample.loop_mode == AudioStreamWAV.LOOP_FORWARD and end_byte + 4 == data.size(), "loop guard bounds %s" % id)
			verify(end_byte + 4 <= data.size() and data.slice(end_byte,end_byte+4) == data.slice(sample.loop_begin*4,sample.loop_begin*4+4), "loop guard continuity %s" % id)
	print("Bank: %d voices, %d PCM bytes" % [d._clips.size(),pcm])
	for id: String in Cues.NOTES:
		for shape: Array in Cues.NOTES[id]:
			verify(shape.size() == 4 and d._clips.has(shape[0]) and shape[2] < 0 and shape[3] >= 0, "cue %s" % id)
	for theme: String in Score.ORBITS:
		var score := Score.new()
		score.theme = theme
		for i in range(384):
			score.phase = 1 + floori(i / 96.0) if theme == "source" else 3 if theme in ["gate","titan"] else 0
			score.region = floori(i/32.0)%7
			score.aggro = i%96 < 48
			score.night = i%48 < 24
			score.remaining = 0
			score.advance(.1,_note)
		verify(score.beat == 0, "transport wraps %s" % theme)
	var village := Score.new()
	village.theme = "inn"
	village.renown = 25
	village.stanzas = 13
	var before := notes
	village._community(_note,1,0,0)
	village._community(_note,1,1,0)
	village._community(_note,1,3,0)
	village._community(_note,1,5,0)
	verify(notes-before == 4,"Harold's full harmony and occupied tables")
	before = notes
	village.theme = "town"
	for ending: String in ["paradise","sacrifice","ascension"]:
		village.legacy = ending
		village._community(_note,6,0,0)
	verify(notes-before == 3,"each ending has its own refrain")
	print("Notation: %d themes, %d rendered events, %d cue groups" % [Score.ORBITS.size(),notes,Cues.NOTES.size()])

func _live(pool: Array[AudioStreamPlayer]) -> int:
	var count := 0
	for voice: AudioStreamPlayer in pool:
		count += int(voice.playing)
	return count

func _read(d: Director) -> void:
	var output_available := output_cap.get_frames_available()
	if output_available:
		for f: Vector2 in output_cap.get_buffer(output_available):
			output_peak = maxf(output_peak, maxf(absf(f.x),absf(f.y)))
			if not output_path.is_empty():
				var pos := output_pcm.size()
				output_pcm.resize(pos + 4)
				output_pcm.encode_s16(pos, roundi(clampf(f.x,-1,1) * 32767))
				output_pcm.encode_s16(pos+2, roundi(clampf(f.y,-1,1) * 32767))
	var raw_available := raw_cap.get_frames_available()
	if raw_available:
		for f: Vector2 in raw_cap.get_buffer(raw_available):
			raw_peak = maxf(raw_peak, maxf(absf(f.x),absf(f.y)))
	var fx := _live(d._effects)
	var beds := _live(d._beds)
	var music := _live(d._music)
	max_live = maxi(max_live,fx+beds+music)
	max_fx = maxi(max_fx,fx)
	max_beds = maxi(max_beds,beds)
	max_score = maxi(max_score,music)
	max_pending = maxi(max_pending,d._pending.size())
	var available := cap.get_frames_available()
	if available == 0:
		return
	var samples := cap.get_buffer(available)
	frames += samples.size()
	for f: Vector2 in samples:
		power += f.length_squared()
		channel_power += f*f
		peak = maxf(peak, maxf(absf(f.x),absf(f.y)))

func _wait_for(d: Director, seconds: float) -> void:
	var until := Time.get_ticks_usec() + roundi(seconds*1000000.0)
	while Time.get_ticks_usec() < until:
		await process_frame
		_read(d)

func _run() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		printerr("Audio QA requires --headless --audio-driver Dummy")
		quit(2)
		return
	var before := AudioServer.bus_count
	var was_muted := AudioServer.is_bus_mute(0)
	var old_volume := AudioServer.get_bus_volume_db(0)
	# Parent buses must precede their sends in Godot's mixing order.
	# This disposable sink measures post-fader output without touching Master.
	var sink_index := AudioServer.bus_count
	AudioServer.add_bus(sink_index)
	var sink_name := "EDILAS_test_sink_%s" % get_instance_id()
	AudioServer.set_bus_name(sink_index, sink_name)
	output_cap.buffer_length = .5
	AudioServer.add_bus_effect(sink_index, output_cap)
	var d := Director.new()
	root.add_child(d)
	var s := State.new()
	_inspect_bank(d)
	verify(AudioServer.bus_count == before + 8, "own private buses and test sink")
	AudioServer.set_bus_send(d._index("game"), sink_name)
	d.update(null)
	d.cue("ui")
	await process_frame
	verify(not d.active and _live(d._effects)+_live(d._music)+_live(d._beds) == 0, "silent until gesture")
	d.mix(0,1,1,1)
	d.activate()
	s.sound("warning")
	d.update(s)
	await process_frame
	verify(s.sounds.is_empty() and _live(d._effects)+_live(d._music) == 0, "muted cues discarded")
	# Compare the incoming mix with the signal after the headroom pad and
	# before the private safety limiter. Both captures use the Dummy driver.
	raw_cap.buffer_length = .5
	cap.buffer_length = .5
	AudioServer.add_bus_effect(d._index("game"), raw_cap, 0)
	AudioServer.add_bus_effect(d._index("game"), cap, 2)
	d.mix(1,0,1,0)
	d.cue("warning:L")
	await _wait_for(d,.34)
	verify(channel_power.x > 1.3*channel_power.y, "directional warning pans left")
	# A quiet cue stays below the limiter threshold. Its output is the same
	# -3.5 dB relative to the raw mix as before the gain-stage correction.
	verify(raw_peak > .01 and absf(output_peak/raw_peak - db_to_linear(-3.5)) < .025, "normal output level preserved")
	channel_power = Vector2.ZERO
	d.cue("warning:R")
	await _wait_for(d,.34)
	verify(channel_power.y > 1.3*channel_power.x, "directional warning pans right")
	d.mix(1,1,1,1)
	d.update(null)
	await _wait_for(d,.55)
	verify(d.score.theme == "title" and _live(d._music)>0, "one title transport")
	d.update(s)
	await _wait_for(d,.37)
	verify(d.score.theme == "town", "Haven")
	s.mode = "room"
	s.place = "tavern"
	s.sound("door")
	d.update(s,true)
	await _wait_for(d,.35)
	verify(d.score.theme == "inn" and d._duck < -5.9, "duck in tavern panel")
	s.sound("pour")
	d.update(s)
	await _wait_for(d,.21)
	for i in range(50):
		s.mode = "field" if i%2 == 0 else "room"
		s.place = "" if i%2 == 0 else "home"
		s.sound("door")
		d.update(s)
		_read(d)
		await process_frame
	verify(d.score.theme == "town", "town/home doorways")
	s.mode = "field"
	s.place = ""
	s.pos = Vector2(20,3)
	s.weather = "rain"
	var flag := Vector2i(21,3)
	s.social.sites = {flag:{"workers":{"Dara":"guard"}}}
	s.blocks[flag] = ["flag"]
	d.update(s)
	verify(d.score.theme == "town" and d.score.neighbours == 1,"staffed flag gains village music")
	s.blocks.erase(flag)
	d.update(s)
	verify(d.score.theme == "road" and d.score.neighbours == 0,"removed flag releases town")
	s.blocks[flag] = ["flag"]
	s.battle = {"aggro":true}
	d.update(s)
	await _wait_for(d,.36)
	verify(d.score.theme == "road" and d.score.pressure > 0, "field battle ramp")
	s.battle.mobs = [{"active":true,"titan":true}]
	d.update(s)
	verify(d.score.theme == "titan","roaming Titan overrides regional battle")
	s.battle = {"aggro":false,"kills":1}
	d.update(s)
	verify(d._cooldown.has("victory"), "victory once after aggro")
	s.mode = "dungeon"
	s.place = "dungeon0"
	s.sound("mine")
	d.update(s)
	await _wait_for(d,.41)
	verify(d.score.theme == "deep", "mine descent")
	s.mode = "arena"
	s.place = "source"
	s.region = 6
	s.hp = 18
	s.arena = {"id":"source","phase":3}
	s.sound("phase")
	d.update(s)
	verify(d._cooldown.has("blackout") and d.score.phase == 3,"darkness changes cue")
	s.arena.phase = 4
	s.sound("phase")
	for i in range(30):
		s.sound(["swing","cast","parry","critical","dodge","warning:L"][i%6])
		s.sound("hit" if i%3 == 0 else "hurt")
		if i == 14:
			s.sound("phase")
		d.update(s)
		await _wait_for(d,.092)
	verify(d.score.phase == 4 and d.score.theme == "source" and d._cooldown.has("concord") and d.score._scale == Score.LYDIAN, "five notes and bright final phase")
	s.mode = "field"
	s.story.source = true
	d.update(s)
	verify(d.score.theme == "light" and not d.score.night,"disclosure")
	s.story.source = false
	s.sound("death")
	d.update(s, true)
	await _wait_for(d,.27)
	verify(d._quiet_until > d._clock, "death duck")
	print("Mix: %d frames at %d Hz, peak %.2f dBFS, mean RMS %.2f dBFS, dropped %d" % [frames,AudioServer.get_mix_rate(),linear_to_db(maxf(.0000001,peak)),linear_to_db(sqrt(power/maxf(1,frames*2))),cap.get_discarded_frames()])
	print("Live voice highs: %d total, %d score, %d effects, %d beds, %d pending layers" % [max_live,max_score,max_fx,max_beds,max_pending])
	verify(raw_peak > .01 and absf(peak/raw_peak - db_to_linear(-3.0)) < .015 and raw_cap.get_discarded_frames() == 0, "pre-limiter mix receives 3 dB headroom pad")
	verify(peak < 1 and peak > .01 and cap.get_discarded_frames() == 0, "captured audio has headroom before limiter")
	verify(output_peak < 1 and output_peak > .01 and output_cap.get_discarded_frames() == 0, "post-limiter and post-fader output stays below full scale")
	print("Output sample peak %.2f dBFS" % linear_to_db(maxf(.0000001,output_peak)))
	verify(max_live <= 32 and max_pending <= 32 and max_fx <= 10 and max_beds <= 4, "bounded active and delayed sounds")
	d.mix(0,.5,.5,.5)
	await process_frame
	verify(_live(d._music)+_live(d._effects)+_live(d._beds) == 0 and d._pending.is_empty(), "muting silences and clears")
	await d.shutdown()
	d.free()
	AudioServer.remove_bus(AudioServer.get_bus_index(sink_name))
	verify(AudioServer.bus_count == before, "all buses released")
	verify(AudioServer.is_bus_mute(0) == was_muted and AudioServer.get_bus_volume_db(0) == old_volume, "master unchanged")
	if not output_path.is_empty():
		if not output_path.is_absolute_path() or FileAccess.file_exists(output_path):
			printerr("Capture path must be absolute and unused")
			failures += 1
		else:
			var wav := AudioStreamWAV.new()
			wav.format = AudioStreamWAV.FORMAT_16_BITS
			wav.mix_rate = roundi(AudioServer.get_mix_rate())
			wav.stereo = true
			wav.data = output_pcm
			if wav.save_to_wav(output_path) != OK:
				failures += 1
	print("Audio checks: %d assertions, %d failures" % [checks,failures])
	quit(1 if failures else 0)
