extends RefCounted

## A single deterministic encounter. The owner handles entering and returning,
## continuation, story, inventory and any grant attached to the terminal result.
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Fighter = preload("res://arena/fighter.gd")
const Catalog = preload("res://combat/catalog.gd")
const GROUND := Patterns.GROUND
const WIDTH := Patterns.WIDTH

var _view: RefCounted
var _volume: SubViewport
var _scale: float = 1.0
var _keys: Dictionary = {}

func set_ui(scale: float, bindings: Dictionary) -> void:
	_scale = clampf(scale, 1.0, 2.0)
	_keys = bindings.duplicate()

# The arena retains a single combat clock and collision model in both views.
# This viewport belongs to the visible stage, not the saved encounter.
func present_3d(canvas: CanvasItem, s: State, size: Vector2, reduced: bool, enabled: bool = true) -> void:
	if not enabled or s.arena.is_empty() or size.x < 2 or size.y < 2:
		_release_volume()
		return
	if is_instance_valid(_volume) and (_volume.get_parent() != canvas or _volume.get("encounter") != s.arena.id):
		_release_volume()
	if is_instance_valid(_volume) and _volume.is_queued_for_deletion():
		_volume = null
	if not is_instance_valid(_volume):
		_volume = load("res://pilgrimage3d/arena_view.gd").new()
		canvas.add_child(_volume)
		_volume.call("configure",s)
	_volume.call("present",s,size,reduced)

func _release_volume() -> void:
	if is_instance_valid(_volume):
		_volume.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_volume.queue_free()
	_volume = null

func draw(canvas: CanvasItem, s: State, size: Vector2, actors: RefCounted, reduced: bool) -> void:
	if is_instance_valid(_volume) and _volume.get_parent() == canvas and not _volume.is_queued_for_deletion():
		_volume.call("composite",canvas,s,size,reduced,_scale,_keys)
		return
	if _view == null:
		_view = load("res://arena/stage.gd").new()
	_view.draw(canvas, s, size, actors, reduced, _scale, _keys)

func enter(s: State, id: String) -> void:
	assert(Patterns.FOES.has(id), "Unknown duel or boss %s" % id)
	var foe: Array = Patterns.FOES[id]
	var mercy: bool = s.flags.get("law", "") == "mercy"
	var factor := (0.67 if s.difficulty == 0 else (1.20 if s.difficulty == 2 else 1.0))
	factor *= 1.0 + 0.32 * clampi(s.cycle, 0, 6)
	# Keep a short first trial. Later gates ask for sustained execution.
	if s.difficulty > 0 and id not in ["slime", "marcus"]:
		factor *= 1.24 if id in ["harvest", "grimm", "blight"] else 1.53
	var maximum := ceilf(float(foe[1]) * factor * (0.8 if mercy else 1.0))
	s.arena = {
		"id":id, "phase":1, "duel":id in Patterns.DUELS, "rounds":0, "foe_rounds":0,
		"posture":100.0, "ward":s.difficulty != 0, "life":maximum, "maximum":maximum, "time":0.0, "camera":78.0,
		"bx":502.0, "lift":0.0, "face_boss":-1, "state":"ready", "until":1.16, "span":1.16,
		"origin":502.0, "target":502.0, "memory":280.0, "pocket":0.0,
		"connected":false, "seq":0, "times":Vector3.ZERO, "zones":[], "move":"",
		"outcome":"", "round_label":"", "boss_step":false, "seals":0,
		"confluence":0.0, "erased":0, "mimic":s.weapon,
	}
	Fighter.prepare(s.arena)
	s.sound("phase")

func tick(s: State, dt: float, input: Dictionary) -> String:
	var a: Dictionary = s.arena
	if a.outcome != "":
		return a.outcome
	if dt <= 0.0:
		return ""
	# Normal calls are at 60 Hz. Bounded substeps protect short windows if
	# a host uses another physics rate without repeating edge-triggered inputs.
	var frames := clampi(ceili(dt * 60.0 - 0.00001), 1, 12)
	var step := minf(dt, 0.2) / float(frames)
	var controls := input
	for frame: int in frames:
		if frame == 1:
			controls = {"move":input.get("move", Vector2.ZERO), "attack":input.get("attack", false), "guard":input.get("guard", false)}
		_step(s, step, controls)
		if a.outcome != "":
			break
	return a.outcome

func _step(s: State, dt: float, input: Dictionary) -> void:
	var a: Dictionary = s.arena
	a.time += dt
	a.until -= dt
	a.boss_step = false
	if a.state == "death":
		if a.until <= 0.0:
			a.outcome = "won"
		return
	if s.hp <= 0.0:
		a.outcome = "lost"
		return
	if a.state == "shift" and a.duel:
		if a.until <= 0.0:
			a.life = a.maximum
			a.posture = 100.0
			a.bx = 502.0
			a.face_boss = -1
			Fighter.prepare(a)
			_change(a, "ready", 0.91)
		_camera(a, dt)
		return
	# Enemy motion is committed before the hit test, then incoming damage
	# resolves. A lethal player strike interrupts the hostile active frame.
	if a.stunned <= 0.0:
		_advance(s, dt)
	else:
		a.until += dt
	Fighter.update(s, dt, input)
	if a.life > 0.0 and a.state == "strike" and not a.connected:
		var body := Fighter.hero_box(a)
		for zone: Rect2 in a.zones:
			if body.intersects(zone):
				_incoming(s)
				break
	if a.duel and (a.life <= 0.0 or a.posture <= 0.0):
		_round(s)
	elif a.life <= 0.0:
		_win(s)
	elif s.hp <= 0.0:
		a.outcome = "lost"
	elif not a.duel and a.state != "shift" and a.life <= a.maximum * Patterns.threshold(a):
		a.phase += 1
		_change_phase(s)
	_camera(a, dt)

func _camera(a: Dictionary, dt: float) -> void:
	# Both actors stay visible. Swinging the camera cannot grant movement.
	var goal := clampf(0.57 * a.x + 0.43 * a.bx - 320.0, 0.0, WIDTH - 640.0)
	var smoothed := lerpf(float(a.camera), goal, 1.0 - exp(-dt * 8.0))
	var low := maxf(0.0, maxf(a.x, a.bx) - 620.0)
	var high := minf(WIDTH - 640.0, minf(a.x, a.bx) - 20.0)
	a.camera = clampf(smoothed, low, high)

func _change(a: Dictionary, state: String, seconds: float) -> void:
	if state == "rest":
		a.ward = false
	a.state = state
	a.until = seconds
	a.span = seconds

func _change_phase(s: State) -> void:
	var a: Dictionary = s.arena
	a.seq = 0
	a.ward = s.difficulty != 0
	a.zones = []
	a.pocket = 0.0
	a.lift = 0.0
	a.move = ""
	a.hit = 0.0
	a.stunned = 0.0
	a.bx = clampf(a.bx, 194.0, WIDTH - 194.0)
	_change(a, "shift", 1.20 if a.duel else 0.86)
	s.sound("phase")

func _round(s: State) -> void:
	var a: Dictionary = s.arena
	if a.life <= 0.0:
		a.rounds += 1
		a.round_label = "Round won"
	else:
		a.foe_rounds += 1
		a.round_label = "Guard broken"
	if a.rounds >= 2:
		_win(s)
	elif a.foe_rounds >= 2:
		a.outcome = "lost"
	else:
		a.phase += 1
		_change_phase(s)

func _win(s: State) -> void:
	var a: Dictionary = s.arena
	a.life = 0.0
	a.lift = 0.0
	a.zones = []
	a.pocket = 0.0
	a.action = ""
	a.hit = 0.0
	a.move = ""
	_change(a, "death", 0.82)
	s.sound("kill")

func _advance(s: State, dt: float) -> void:
	var a: Dictionary = s.arena
	if a.until <= 0.0:
		match a.state:
			"rest", "ready", "shift":
				if Patterns.reflected(a) and a.state == "rest":
					# No damage at the swap. Players can see the solid body
					# before the next telegraph chooses its danger zones.
					a.bx = WIDTH - a.bx
					a.face_boss = -int(a.face_boss)
					s.sound("cast")
				_change(a, "close", (0.44 if not a.duel else 0.75) / (1.0 + s.mod("fury")))
			"close":
				var score: Array = Patterns.SCORES[a.id][int(a.phase) - 1]
				a.move = score[int(a.seq) % score.size()]
				if a.id == "source" and a.phase == 1 and a.move == "blade":
					a.mimic = s.weapon
					a.move = Patterns.MIRROR.get(a.mimic, "blade")
				a.seq += 1
				a.times = Patterns.timing(a, s.difficulty)
				var haste := 1.0 + s.mod("fury")
				a.times.z = maxf(1.0, a.times.z / haste)
				if not Patterns.MOVES[a.move][1] in ["bank", "pocket", "drop", "burst", "leap", "erupt"]:
					a.times.x = maxf(0.6, a.times.x / haste)
				Patterns.aim(a)
				_change(a, "tell", a.times.x)
				s.sound("warning")
			"tell":
				_change(a, "strike", a.times.y)
				a.connected = false
				a.lift = 0.0
				a.bx = a.target
				if a.id == "sovereign" and a.move in ["tear","erasure"]:
					for ledge: Rect2 in Patterns.ledges(a):
						for zone: Rect2 in a.zones:
							if ledge.intersects(zone):
								a.erased |= 1 if ledge.get_center().x < WIDTH/2.0 else 2
				s.sound("enemy")
			"strike":
				_change(a, "rest", a.times.z)
				a.zones = []
				a.pocket = 0.0
	if a.state == "close":
		var delta_x: float = a.x - a.bx
		a.face_boss = 1 if delta_x > 0.0 else -1
		if a.snared <= 0.0 and absf(delta_x) > (49.0 if a.duel else 75.0):
			var limit := Patterns.bounds(a)
			var inset := maxf(173.0, limit.x + 18.0)
			var rate := (192.0 if a.duel else 107.0) * (1.0 + s.mod("fury"))
			var new_x := clampf(float(a.bx) + dt * a.face_boss * rate, inset, WIDTH - inset)
			a.boss_step = absf(new_x - float(a.bx)) > 0.05
			a.bx = new_x
	elif a.state == "tell":
		var t := clampf(1.0 - float(a.until) / float(a.span), 0.0, 1.0)
		match Patterns.MOVES[a.move][1]:
			"leap":
				a.bx = lerpf(float(a.origin), float(a.target), smoothstep(0.24, 1.0, t))
				a.lift = sin(PI * smoothstep(0.24, 1.0, t)) * 88.0
			"dash", "mirror": a.bx = lerpf(float(a.origin), float(a.target), smoothstep(0.82, 1.0, t))
			"erupt", "warp": a.bx = lerpf(float(a.origin), float(a.target), smoothstep(0.1, 0.93, t))

func _incoming(s: State) -> void:
	var a: Dictionary = s.arena
	# Mark contact even on a roll. The same continuous attack cannot hit twice
	# or wake up on top of the player as the dodge ends.
	a.connected = true
	if a.iframes > 0.0:
		Fighter.tip(a, "Evaded")
		return
	if a.guard and a.parry > 0.0:
		a.counter = 0.47
		a.expose = 2.0
		s.stamina = minf(s.max_stamina, s.stamina + 8.0)
		a.zones = []
		a.pocket = 0.0
		_change(a, "rest", 2.0)
		if a.duel:
			Fighter.damage_boss(a, Catalog.damage(s) * 1.5, "Counter")
		Fighter.tip(a, "Parried")
		s.sound("parry")
		return
	if not a.duel and s.battle.get("shield", 0) > 0:
		s.battle.shield -= 1
		Fighter.tip(a, "Earth shield")
		s.sound("block")
		return
	var raw: float = Patterns.FOES[a.id][2]
	var amount := raw * (0.40 if s.difficulty == 0 else (1.3 if s.difficulty == 2 else 1.0))
	if s.flags.get("law", "") == "mercy":
		amount *= 0.65
	amount *= 1.0 + 0.10 * clampi(s.cycle, 0, 6)
	amount = maxf(raw * 0.1, amount * maxf(0.2, 1.0 - s.mod("guard")) - s.mod("armor"))
	var cost := 5.0 if s.weapon == "shield" else 8.0
	if a.guard and s.stamina >= cost:
		s.stamina -= cost
		a.stamina_delay = 0.42
		amount *= 0.22
		s.sound("block")
	else:
		a.hurt = 0.22
		a.move_lock = 0.14
		# A dash can cross behind a hero locked in a windup. Force follows
		# the source of the hit even while the hero is facing away.
		var toward := signf(float(a.bx) - float(a.x))
		if is_zero_approx(toward):
			toward = float(a.facing)
		a.vx = toward * (310.0 if Patterns.MOVES[a.move][1] == "pull" else -120.0)
		if a.action != "heavy":
			a.action = ""
			a.plunge = false
		s.sound("hurt")
	var taken := maxf(1.0, roundf(amount))
	if a.duel:
		a.posture = maxf(0.0, a.posture - taken * 2.2)
		Fighter.tip(a, "Guard  -%d" % roundi(taken * 2.2))
	else:
		# Story aid leaves a margin to learn and repeat inputs. A real
		# successful strike is still required to advance every encounter.
		var before := s.hp
		s.hp = maxf(1.0 if s.difficulty == 0 else 0.0, s.hp - taken)
		Fighter.tip(a, "-%d HP" % roundi(before - s.hp) if before > s.hp else "Story protection")
