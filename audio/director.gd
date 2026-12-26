extends Node

## Presentation only. Never touches game data other than consuming the
## transient sound queue. One audio bus tree with no writes to Master.
const State := preload("res://core/state.gd")
const Terrain = preload("res://world/terrain.gd")
const Score := preload("res://audio/score.gd")
const Cues := preload("res://audio/cues.gd")
const BANK := preload("res://audio/bank.res")
const MUSIC_LIMIT := 18
const EFFECT_LIMIT := 10
const BED_LIMIT := 4
const MAX_PENDING := 32

var score := Score.new()
var active := false
var _stopping := false
var buses: Dictionary = {}
var levels := Vector4(1.0, 1.0, 1.0, 1.0)
var _music: Array[AudioStreamPlayer] = []
var _effects: Array[AudioStreamPlayer] = []
var _beds: Array[AudioStreamPlayer] = []
var _bed_goals: Dictionary = {}
var _clips: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _cooldown: Dictionary = {}
var _pending: Array[Array] = []
var _modal := false
var _duck := .0
var _quiet_until := .0
var _last_pos := Vector2.ZERO
var _last_map := ""
var _stride := .0
var _last_step := .0
var _alert_kills := 0
var _near_fire := false
var _near_timer := .0
var _away_since := -1.0
var _rain := false
var _interior := false
var _bird_time := 3.7
var _heartbeat := .0
var _wounded := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 19274573
	for key: StringName in BANK.get_meta_list():
		_clips[String(key)] = BANK.get_meta(key) as AudioStreamWAV
	_add_bus("game", "Master")
	for key: String in ["score", "outside", "effects", "interface"]:
		_add_bus(key, buses.game)
	for key: String in ["left","right"]:
		_add_bus(key, buses.effects)
		var pan := AudioEffectPanner.new()
		pan.pan = -.68 if key == "left" else .68
		AudioServer.add_bus_effect(_index(key), pan)
	var room := AudioEffectReverb.new()
	room.room_size = .68
	room.damping = .66
	room.wet = .18
	room.dry = .92
	room.predelay_msec = 24
	AudioServer.add_bus_effect(_index("score"), room)
	# The bus fader runs after effects. Reserve mix headroom before the
	# limiter, then restore the same normal listening level at the fader.
	var headroom := AudioEffectAmplify.new()
	headroom.volume_db = -3.0
	AudioServer.add_bus_effect(_index("game"), headroom)
	var ceiling := AudioEffectLimiter.new()
	ceiling.ceiling_db = -1.5
	ceiling.threshold_db = 0.0
	AudioServer.add_bus_effect(_index("game"), ceiling)
	_make_pool(_music, MUSIC_LIMIT, "score")
	_make_pool(_effects, EFFECT_LIMIT, "effects")
	_make_pool(_beds, BED_LIMIT, "outside")
	mix(levels.x, levels.y, levels.z, levels.w)

func _exit_tree() -> void:
	_stop_all()
	var channels := buses.keys()
	channels.reverse()
	for key: String in channels:
		var idx := _index(key)
		if idx > 0:
			AudioServer.remove_bus(idx)
	buses.clear()

func _add_bus(key: String, parent: StringName) -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx, "EDILAS_%s_%s" % [get_instance_id(), key])
	AudioServer.set_bus_send(idx, parent)
	buses[key] = AudioServer.get_bus_name(idx)

func _index(key: String) -> int:
	return AudioServer.get_bus_index(buses[key])

func _make_pool(pool: Array[AudioStreamPlayer], count: int, channel: String) -> void:
	for i in count:
		var voice := AudioStreamPlayer.new()
		voice.bus = buses[channel]
		voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(voice)
		pool.append(voice)

func activate() -> void:
	if not _stopping:
		active = true

## Stop issuing voices before quitting. AudioServer releases a stopped stream
## on a later mix callback. A fixed-FPS test can advance several simulated
## seconds before the Dummy driver processes a single real audio buffer.
func shutdown() -> void:
	if not active:
		return
	_stopping = true
	active = false
	_stop_all()
	var until := Time.get_ticks_msec() + 200
	while is_inside_tree() and Time.get_ticks_msec() < until:
		await get_tree().process_frame

func mix(master: float, music: float, sfx: float, ambient: float) -> void:
	levels = Vector4(clampf(master,0,1),clampf(music,0,1),clampf(sfx,0,1),clampf(ambient,0,1))
	if buses.is_empty():
		return
	_set_gain("game", levels.x, 1.0)
	_set_gain("score", levels.y, _duck-2.0)
	_set_gain("effects", levels.z, -4.0)
	_set_gain("interface", levels.z, -3.0)
	_set_gain("outside", levels.w, _duck*.65)
	if levels.x == 0:
		_stop_all()
	elif levels.z == 0:
		_pending.clear()
		for player: AudioStreamPlayer in _effects:
			player.stop()

func _set_gain(key: String, level: float, db: float) -> void:
	var idx := _index(key)
	AudioServer.set_bus_mute(idx, level == 0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(level,.0001)) + db)

func _stop_all() -> void:
	_pending.clear()
	_cooldown.clear()
	for pool: Array in [_music,_beds,_effects]:
		for voice: AudioStreamPlayer in pool:
			voice.stop()

# A staffed flag introduces the sound of a village out in the wilderness.
# An abandoned flag or a stale, dismantled site must not imply safety.
func _neighbours(s: State) -> int:
	var residents := 0
	var sites: Dictionary = s.social.get("sites",{})
	for at: Vector2i in sites:
		if s.pos.distance_squared_to(Vector2(at)) <= 36.0 and "flag" in s.blocks.get(at,[]):
			var crew: Dictionary = sites[at].get("workers",{})
			residents = maxi(residents, crew.size())
	return residents

func update(s: State, modal: bool = false) -> void:
	_modal = modal and s != null
	if s == null:
		if _last_map != "":
			_stop_all()
			score = Score.new()
			_last_map = ""
			_away_since = -1.0
			_quiet_until = .0
		_wounded = false
		_rain = false
		_interior = false
		_near_fire = false
		return
	var map := s.mode + "/" + s.place
	var changed := map != _last_map
	var region := clampi(s.region,0,6)
	var layout: int = s.flags.get("world_generation",1)
	var near_town := s.pos.length_squared() < 144.0 if region == 0 else s.pos.distance_squared_to(Vector2(Terrain.town_position(s.seed_value,region,layout))) < 49.0
	if not near_town and region>0 and region<6 and layout>=Terrain.SEEDED_SITES:
		near_town = s.pos.distance_squared_to(Vector2(Terrain.town_position(s.seed_value,region+6,layout))) < 49.0
	var aggro := s.mode in ["field","dungeon"] and bool(s.battle.get("aggro",false))
	score.neighbours = _neighbours(s) if s.mode == "field" and not aggro else 0
	score.legacy = s.ending
	score.stanzas = int(s.story.get("song",0))
	score.renown = int(s.social.get("inn",{}).get("rep",0))
	score.region = region
	score.night = s.minute >= 1170 or s.minute < 330
	var previous_phase := score.phase
	score.phase = 0
	match s.mode:
		"room":
			score.theme = "inn" if s.place == "tavern" else "town"
		"dungeon":
			score.theme = "rift" if s.place in ["rift","shadow"] else "deep"
		"arena":
			var boss := str(s.arena.get("id",s.place))
			score.theme = "source" if boss == "source" else "gate"
			score.phase = int(s.arena.get("phase",1))
			if changed or (boss == "source" and previous_phase != score.phase):
				score.beat = 0
				score.remaining = 0.0
		_:
			score.theme = "town" if (near_town and not aggro) or score.neighbours > 0 else Score.LAND[region]
	if s.mode != "arena" and s.story.get("source",false) and s.ending.is_empty():
		score.theme = "light"
		score.region = 6
		score.night = false
	if s.mode == "field" and aggro:
		for mob: Dictionary in s.battle.get("mobs",[]):
			if mob.get("titan",false) and mob.get("active",false):
				score.theme = "titan"
				break
	var kills := int(s.battle.get("kills",0))
	if not changed and score.aggro and not aggro and kills > _alert_kills and s.hp > 0:
		cue("victory")
	if changed or (aggro and not score.aggro):
		_alert_kills = kills
	score.aggro = aggro
	# Only a sustained absence earns the refrain. Door shuttling and
	# recovery after death must not repeatedly fire it.
	if score.theme in ["town","inn"]:
		if _away_since >= .0 and _clock - _away_since > 24.0 and "death" not in s.sounds:
			cue("homecoming")
		_away_since = -1.0
	elif _away_since < .0:
		_away_since = _clock
	_interior = s.mode == "room"
	_rain = s.weather in ["rain","storm","rainy","thunder"] and s.mode != "dungeon"
	_wounded = s.hp > 0 and s.hp < .24 * s.max_hp
	if changed or _clock >= _near_timer:
		_near_timer = _clock + .35
		_near_fire = s.mode == "field" and s.near("campfire")
	var travel := _last_pos.distance_to(s.pos)
	if changed or travel > .95 or _modal or s.mode == "arena":
		_stride = 0
	elif active and levels.x > 0 and levels.z > 0 and travel > .0001:
		_stride += travel
		if _stride >= .78 and _clock-_last_step > .155:
			_stride = fmod(_stride,.78)
			_last_step = _clock
			_play_fx("step", _rng.randf_range(-3,3), -19, "effects", false)
			if s.mode == "dungeon":
				_play_fx("grit", 9, -27, "effects", false)
			elif _interior:
				_play_fx("wood", -7, -26, "effects", false)
	_last_map = map
	_last_pos = s.pos
	var ending_beat := "death" in s.sounds or "victory" in s.sounds
	for name_id: String in s.sounds:
		if ending_beat and name_id in ["travel","door"]:
			continue
		cue(name_id)
	s.sounds.clear()

func cue(id: String, pan: float = .0) -> void:
	if not active or levels.x == 0 or levels.z == 0 or buses.is_empty():
		return
	if id.ends_with(":L") or id.ends_with(":R"):
		pan = -1.0 if id.ends_with(":L") else 1.0
		id = id.left(-2)
	if id == "phase" and score.theme == "source":
		if score.phase == 3:
			id = "blackout"
		elif score.phase >= 4:
			id = "concord"
	var channel := "interface" if Cues.UI.has(id) else "left" if pan < -.1 else "right" if pan > .1 else "effects"
	# Simultaneous flanks each need a warning. Keep the existing rate
	# limit for a crowd on one side and for all non-directional effects.
	var key := id+"_"+channel if id=="warning" else id
	if not Cues.NOTES.has(id) or _clock < float(_cooldown.get(key,-1)):
		return
	_cooldown[key] = _clock + float(Cues.TIMEOUTS.get(id,.075))
	var priority := Cues.CRITICAL.has(id)
	var vary := _rng.randf_range(-1.2,1.2) if Cues.ORGANIC.has(id) else .0
	if id in ["paradise","sacrifice","ascension","death"]:
		_quiet_until = _clock + 3.2
	elif id in ["level","quest","phase","victory","blackout","concord"]:
		_quiet_until = maxf(_quiet_until, _clock + .85)
	for part: Array in Cues.NOTES[id]:
		if float(part[3]) == 0.0:
			_play_fx(part[0],float(part[1])+vary,part[2],channel,priority)
		elif _pending.size() < MAX_PENDING:
			_pending.append([_clock+float(part[3]),part[0],float(part[1])+vary,part[2],channel,priority])

func _process(delta: float) -> void:
	if not active or levels.x <= 0:
		return
	var dt := minf(.1,delta)
	_clock += dt
	for i in range(_pending.size()-1,-1,-1):
		var note: Array = _pending[i]
		if _clock >= float(note[0]):
			_play_fx(note[1],note[2],note[3],note[4],note[5])
			_pending.remove_at(i)
	var desired := -10.0 if _clock < _quiet_until else -6.0 if _modal else .0
	if _duck != desired:
		_duck = move_toward(_duck,desired,dt*(48 if _duck>desired else 9))
		_set_gain("score",levels.y,_duck-2.0)
		_set_gain("outside",levels.w,_duck*.65)
	score.advance(dt, _music_note)
	_environment(dt)

func _music_note(id: String, offset: int, volume: float) -> void:
	if levels.y <= 0:
		return
	var player := _reserve(_music, false)
	_trigger(player, id, offset, volume, "score", false)

func _play_fx(id: String, pitch: float, volume: float, bus: String, priority: bool) -> void:
	var player := _reserve(_effects, priority)
	if player != null:
		_trigger(player,id,pitch,volume,bus,priority)

func _reserve(pool: Array[AudioStreamPlayer], priority: bool) -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer
	var first := INF
	for player: AudioStreamPlayer in pool:
		if not player.playing:
			return player
		if not priority and bool(player.get_meta("priority",false)):
			continue
		var start: float = player.get_meta("start",0.0)
		if start < first:
			oldest = player
			first = start
	return oldest

func _trigger(player: AudioStreamPlayer, id: String, pitch: float, volume: float, channel: String, priority: bool) -> void:
	player.stream = _clips[id]
	player.pitch_scale = pow(2.0, pitch/12.0)
	player.volume_db = volume
	player.bus = buses[channel]
	player.set_meta("priority", priority)
	player.set_meta("start", _clock)
	player.play()

func _environment(dt: float) -> void:
	_bed_goals.clear()
	if levels.w > 0:
		if _interior or _near_fire:
			_bed_goals.hearth = -22.5
		if score.theme in ["deep","gate","titan","source","rift"]:
			_bed_goals.hollow = -21.0
		elif score.region == 3 and not _interior:
			_bed_goals.surf = -19.0
		elif not _interior:
			_bed_goals.wind = -25.0 if score.theme == "town" else -21.0
		if _rain:
			_bed_goals.rain = -28.0 if _interior else -19.0
	for voice: AudioStreamPlayer in _beds:
		if not voice.playing:
			continue
		var id := voice.stream.resource_name
		var goal := float(_bed_goals.get(id,-60.0))
		_bed_goals.erase(id)
		voice.volume_db = move_toward(voice.volume_db,goal,dt*32)
		if voice.volume_db <= -60:
			voice.stop()
	for id: String in _bed_goals:
		for voice: AudioStreamPlayer in _beds:
			if not voice.playing:
				_trigger(voice,id,.0,-59.0,"outside",false)
				break
	if levels.w == 0 or _modal:
		return
	if _clock > _bird_time:
		_bird_time = _clock + _rng.randf_range(6.0, 15.0)
		if score.theme == "deep" or _rain:
			_play_fx("drop",_rng.randf_range(-10,0),-20,"outside",false)
		elif score.theme in ["title","road","rot","town"] and not _interior:
			var bird := "owl" if score.night or score.theme == "rot" else "bird"
			_play_fx(bird,_rng.randf_range(-4,1),-25,"outside",false)
		elif score.theme == "ash":
			_play_fx("grit",-13,-23,"outside",false)
		elif score.theme in ["sand","rift","tide"]:
			_play_fx("swell",-15,-23,"outside",false)
	if _wounded and _clock > _heartbeat:
		_heartbeat = _clock + 1.08
		_play_fx("heart", .0, -16.0, "outside",false)
