extends RefCounted
## Dr. Vale's away mission. A lost window forces a retreat to the lab,
## never damage to the crew. Only a completed contract enters the record.
const State = preload("res://core/state.gd")
const Crossings = preload("res://world/crossings.gd")
const ACTIVE := &"skywatch_sortie"
const PAID := "skywatch_day"
const FEE := 24
const STATIONS := ["signal_array","telescope","shuttle"]
const TITLES := ["Signal array","Refractor","Shuttle"]
const DURATION := [9.0,5.6,4.3]
const RADIUS := 2.05
const FLASH := 0.78
const WARNING := 1.65
const LYS_OFFSETS := [0.0,.91,-.91,0.0]
const APPROACH := [Vector3(-5.4,1.68,2.65),Vector3(-2.65,2.36,.74),Vector3(5.4,2.4,2.76)]

static func valid(flags: Dictionary) -> bool:
	return not flags.has(PAID) or (flags[PAID] is int and flags[PAID]>0 and flags[PAID]<=2147483646)

static func _site(s: State) -> int:
	if not s or s.mode!="room" or s.place!="starport" or s.hp<=0: return 0
	var d: Variant = s.flags.get("sky_destination",0)
	return d if d is int and d in [1,2] else 0

static func _ready_at(s: State, i: int) -> bool:
	return s.pos.distance_to(Vector2(Crossings.TARGETS[i]))<=RADIUS and s.near(STATIONS[i])

static func _eligible(s: State) -> bool:
	return _site(s)>0 and valid(s.flags) and (s.near("signal_array") or s.near("telescope"))

static func offer(s: State, data: Dictionary) -> void:
	if not _eligible(s) or active(s): return
	var hint := "24 gold" if s.flags.get(PAID,0)<s.day else "Practice · Already paid today"
	var row := s.row("skywatch:start","Skywatch  ·  Protect Dr. Vale",
		"Reach three lit stations and pulse each shield. "+hint,"shield")
	data.rows.insert(maxi(0,data.rows.size()-1),row)

static func start(s: State) -> bool:
	if not _eligible(s) or active(s): return false
	# Always begin away from the player so one repeated button cannot
	# trigger the defense and clear the first wave at the same time.
	var first := 1 if s.pos.x < -2 else 0
	var route := [first,2,1-first] if _site(s)==1 else [2,first,1-first]
	s.set_meta(ACTIVE,{"stop":_site(s),"order":route,"phase":0,"since":s.elapsed,
		"span":DURATION[clampi(s.difficulty,0,2)],"alert":false,"pulse":-1.0,
		"emitter":-1,"hit":Vector3.ZERO,"retreat":false})
	s.sound("warning")
	s.notify("Vale  ·  Three probes! Reach each station, then pulse.")
	return true

static func frame_for(s: State) -> Dictionary:
	if not s or not s.has_meta(ACTIVE): return {}
	var watch: Dictionary = s.get_meta(ACTIVE)
	if watch.stop!=_site(s) or s.elapsed < watch.since: return {}
	if watch.phase>=3 and s.elapsed-watch.pulse>=FLASH: return {}
	return watch

static func active(s: State) -> bool:
	return frame_for(s).get("phase",3)<3

static func station(s: State) -> String:
	var w := frame_for(s)
	return STATIONS[w.order[w.phase]] if w.get("phase",3)<3 else ""

static func objective(s: State) -> String:
	var w := frame_for(s)
	if w.get("phase",3)>=3: return ""
	var left := ceili(maxf(0.0,w.since+w.span-s.elapsed))
	var action := "Pulse" if in_reach(s) else "Hurry" if w.alert else "Shield"
	return "%s %d/3  ·  %s  ·  %ds"%[action,w.phase+1,TITLES[w.order[w.phase]],left]

static func in_reach(s: State) -> bool:
	var w := frame_for(s)
	return w.get("phase",3)<3 and s.elapsed<w.since+w.span and _ready_at(s,w.order[w.phase])

# The dotted preview and the live craft sample the same flight. Neither
# pattern changes the reach check or asks for a second timed button press.
static func flight(stop: int, index: int, u: float) -> Vector3:
	var cell: Vector2i = Crossings.TARGETS[index]
	var origin: Vector3 = APPROACH[index]
	var finish := Vector3(cell.x+1.04,1.82,cell.y+1.36)
	var sideways := Vector3(1,0,-1).normalized()
	if stop==1:
		# Two brief holds between the three notes of the signal under Lys.
		var beat := mini(2,floori(u*3.0))
		var blend := smoothstep(.08,.93,u*3.0-beat)
		var lateral := lerpf(LYS_OFFSETS[beat],LYS_OFFSETS[beat+1],blend)
		return origin.lerp(finish,(beat+blend)/3.0)+sideways*lateral+Vector3.UP*.48*absf(lateral)
	# Orison's sentry traces a narrowing loop in the plane of its rings.
	var arc := TAU*1.5*u
	var orbit := sideways*sin(arc)+Vector3(-.29,.60,-.29)*cos(arc)
	return origin.lerp(finish,u)+orbit*(1.22*sin(PI*u))

static func probe(w: Dictionary, elapsed: float, still: bool = false) -> Vector3:
	var u := .55 if still else clampf((elapsed-w.since)/w.span,0,1)
	return flight(w.stop,w.order[w.phase],u)

static func tick(s: State) -> void:
	if not s or not s.has_meta(ACTIVE): return
	var w := frame_for(s)
	if w.is_empty():
		s.remove_meta(ACTIVE)
		return
	if w.phase>=3: return
	var left: float = w.since+w.span-s.elapsed
	if left<=0:
		w.hit = probe(w,s.elapsed)
		w.emitter = w.order[w.phase]
		w.retreat = true
		w.phase = 3
		w.pulse = s.elapsed
		s.notify("Vale  ·  %s missed. Shutters held. Try again."%TITLES[w.emitter])
		s.sound("block")
	elif left<=WARNING and not w.alert:
		w.alert=true
		s.sound("warning")

static func interact(s: State) -> bool:
	if not active(s): return false
	tick(s)
	if not active(s): return true
	# The exit and ordinary station menus remain accessible outside the
	# lit pad. A missed attempt costs no health, inventory or chapter state.
	if not in_reach(s): return false
	var w := frame_for(s)
	w.hit = probe(w,s.elapsed)
	w.emitter = w.order[w.phase]
	w.pulse = s.elapsed
	w.since = s.elapsed
	w.phase += 1
	w.alert = false
	s.sound("parry")
	if w.phase==3:
		if s.flags.get(PAID,0)<s.day and s.trade({}, {}, FEE):
			s.flags[PAID]=s.day
			var discovery := "The ice echoed all three pulses." if w.stop==1 else "The rings sent our signal back."
			s.notify("Vale  ·  "+discovery+"  +24 gold")
			s.sound("victory")
		else:
			s.notify("Vale  ·  All three deflected. That reading confirms it.")
	else:
		s.sound("mark")
	return true
