extends RefCounted

## Pilgrim controls for the side view. Units here are pixels and seconds.
## Character feet, guard, crouch and the hurt box all derive from one position.
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const Catalog = preload("res://combat/catalog.gd")
const Gear = preload("res://craft/gear.gd")
const GROUND := Patterns.GROUND
const TIMERS := ["hurt", "iframes", "hit", "grace", "move_lock", "dash", "dash_cd",
	"parry", "parry_cd", "combo_time", "heavy_buffer", "jump_buffer", "attack_buffer",
	"tip", "confluence", "stamina_delay", "roll_buffer", "expose", "counter", "snared", "venom", "stun_cd", "stunned", "bleeding", "echo_fx", "riposte"]

static func prepare(a: Dictionary) -> void:
	for key: String in TIMERS:
		a[key] = 0.0
	a.merge({"x":280.0, "y":GROUND, "facing":1, "vx":0.0, "vy":0.0, "moving":false,
		"stride":0.0, "grounded":true, "jumps":0, "air_dodge":true, "guard":false, "duck":false,
		"down":false, "dash_dir":1, "hit_text":"", "hit_pos":Vector2.ZERO,
		"hint":"", "combo":0, "action":"", "t_action":0.0, "windup":0.0, "duration":0.0,
		"aim":1, "struck":false, "plunge":false, "range":0.0, "attack_count":0,
		"impact":Vector2.ZERO, "origin_fx":Vector2.ZERO, "poison_tick":0.0,
		"bleed_tick":0.0, "bleed_power":0.0, "wounds":0, "echoes":[], "spirit":Vector2.ZERO}, true)

static func tip(a: Dictionary, text: String, seconds: float = 0.88) -> void:
	a.hint = text
	a.tip = seconds

static func update(s: State, dt: float, input: Dictionary) -> void:
	var a: Dictionary = s.arena
	for key: String in TIMERS:
		a[key] = maxf(0.0, float(a[key]) - dt)
	s.battle.imprint_cd = maxf(0.0, float(s.battle.get("imprint_cd", 0.0)) - dt)
	var move: Vector2 = input.get("move", Vector2.ZERO)
	if move.length() > 1.0:
		move = move.normalized()
	if input.get("attack", false):
		a.attack_buffer = 0.11
	if input.get("heavy", false):
		a.heavy_buffer = 0.19
	if input.get("jump", false):
		a.jump_buffer = 0.14
	if input.get("dodge", false):
		a.roll_buffer = 0.14

	# Rolling is a deliberate cancel. Guard can interrupt the recovery after a hit.
	if a.roll_buffer > 0.0 and a.dash_cd <= 0.0 and (a.grounded or a.air_dodge):
		var cost := maxf(3.0, 10.0 * (1.0 - s.mod("dodge")))
		if s.stamina >= cost:
			a.dash = 0.235
			a.dash_cd = 0.30 if s.weapon == "dual" else 0.55
			a.roll_buffer = 0.0
			a.iframes = maxf(float(a.iframes), 0.301 if s.weapon == "dual" else 0.215)
			if s.weapon == "dual" and Catalog.mastery(s) >= 5:
				a.riposte = 0.86
			a.dash_dir = int(signf(move.x)) if absf(move.x) > 0.15 else int(a.facing)
			a.facing = a.dash_dir
			if not a.grounded:
				a.air_dodge = false
				a.vy = minf(float(a.vy), 40.0)
			a.action = ""
			a.plunge = false
			a.heavy_buffer = 0.0
			a.stamina_delay = 0.4
			s.stamina -= cost
			s.sound("dodge")
		else:
			tip(a, "Recover stamina")
	var guard: bool = input.get("guard", false) and a.dash <= 0.0 and a.hurt <= 0.0
	if guard and s.weapon == "dual":
		guard = false
		tip(a, "Twin blades   ·   Roll to evade")
	if guard and not a.guard and a.parry_cd <= 0.0:
		a.parry = (0.085 if s.difficulty != 0 else 0.22) * (1.50 if s.weapon == "shield" else 1.0)
		a.parry_cd = 0.62
	a.guard = guard
	if guard:
		a.attack_buffer = 0.0
		a.heavy_buffer = 0.0
		a.action = ""
		a.plunge = false
	if input.get("switch", false) and a.action == "" and a.dash <= 0.0:
		var ids: Array = Catalog.WEAPONS.keys()
		var index := ids.find(s.weapon)
		for j: int in range(1, ids.size() + 1):
			var id: String = ids[(index + j) % ids.size()]
			if s.count(id) > 0:
				Gear.select_weapon(s, id)
				if id == "dual":
					a.guard = false
					a.parry = 0.0
				a.combo = 0
				tip(a, Catalog.WEAPONS[id].name)
				s.sound("ui")
				break
	if input.get("imprint", false) and a.dash <= 0.0 and a.hurt <= 0.0:
		_imprint(s)
	if a.venom > 0.0:
		a.poison_tick -= dt
		if a.poison_tick <= 0.0:
			a.poison_tick = 1.0
			damage_boss(a, 0.44 * Catalog.damage(s), "Spore")

	_lingering(a, dt)
	# A delayed hit or Imprint may already have ended this fight.
	# Do not start another swing, wear gear or spend its stamina.
	if a.life <= 0.0:
		return
	_walk(s, move, dt)
	if a.hurt <= 0.0 and a.dash <= 0.0 and not a.guard and a.action == "" and (a.heavy_buffer > 0.0 or a.attack_buffer > 0.0):
		_attack(s, a.heavy_buffer > 0.0, move.y > 0.45)
	if a.action != "":
		a.t_action += dt
		if not a.struck and ((a.plunge and a.grounded) or (not a.plunge and a.t_action >= a.windup)):
			if a.plunge:
				a.t_action = a.windup
			a.struck = true
			_connect(s)
		if a.t_action >= a.duration and a.struck:
			a.action = ""
			a.plunge = false
	if a.stamina_delay <= 0.0:
		var recovery := 35.0 if a.duel else 24.0
		recovery *= clampf(1.0 + s.mod("haste"), 0.65, 1.6)
		if a.guard:
			recovery *= 0.40
		s.stamina = minf(s.max_stamina, s.stamina + dt * maxf(8.0, recovery + s.mod("stamina")))

static func _walk(s: State, move: Vector2, dt: float) -> void:
	var a: Dictionary = s.arena
	var limits := Patterns.bounds(a)
	var dx: float = a.bx - a.x
	var intent := move.x
	if absf(intent) < 0.13:
		intent = 0.0
	# Story assistance only closes distance while holding an attack, never
	# against directed input. Releasing the button always releases movement.
	if s.difficulty == 0 and intent == 0.0 and move.y < 0.5 and not a.guard and (
			a.attack_buffer > 0.0 or a.action != ""):
		var weapon: Dictionary = Catalog.WEAPONS.get(s.weapon, Catalog.WEAPONS.sword)
		if absf(dx) > float(weapon.reach) * 22.0 + 4.0:
			intent = signf(dx)
	if a.dash <= 0.0 and a.action == "" and absf(dx) > 3.0:
		a.facing = int(signf(dx))
	var wall: bool = a.x <= limits.x + 0.5 or a.x >= limits.y - 0.5
	if a.jump_buffer > 0.0 and a.dash <= 0.0 and a.hurt <= 0.0 and not a.plunge:
		var boost: bool = not a.grounded and a.grace <= 0.0
		if not boost or wall or (s.level >= 13 and a.jumps < 2):
			a.vy = -372.0 if boost else -425.0
			if boost and wall:
				a.vx = 180.0 if a.x <= limits.x + 0.5 else -180.0
				a.move_lock = 0.15
			a.jumps = 2 if boost else 1
			a.jump_buffer = 0.0
			a.grace = 0.0
			a.grounded = false
			s.sound("jump")
	var pressed_down: bool = move.y > 0.5
	if pressed_down and not a.down and a.grounded and a.y < GROUND - 1:
		a.y += 2.0
		a.grounded = false
	a.down = pressed_down
	a.duck = pressed_down and a.grounded and a.dash <= 0.0 and a.action == ""
	var speed := clampf(158.0 * (1.0 + s.mod("speed")), 135.0, 240.0)
	if a.duck:
		speed *= 0.19
	elif a.guard:
		speed *= 0.48
	elif a.action != "" and a.grounded:
		speed *= 0.75 if s.difficulty == 0 else 0.64
	if a.dash > 0.0:
		a.vx = float(a.dash_dir) * 385.0
	elif a.move_lock <= 0.0:
		a.vx = move_toward(float(a.vx), intent * speed, 1700.0 * dt)
	var old_x: float = a.x
	a.x = clampf(old_x + float(a.vx) * dt, limits.x, limits.y)
	a.stride = fposmod(float(a.stride) + absf(old_x - float(a.x)) / 24.0, 1.0)
	a.moving = absf(old_x - float(a.x)) > 0.003
	var old_y: float = a.y
	var old_ground: bool = a.grounded
	var gravity := 994.0
	if a.id == "sovereign" and a.phase == 2:
		gravity = 821.0
	a.vy = minf(670.0, float(a.vy) + gravity * dt)
	a.y += a.vy * dt
	a.grounded = false
	if a.vy >= 0.0:
		for ledge: Rect2 in Patterns.ledges(a):
			if a.x >= ledge.position.x and a.x <= ledge.end.x and old_y <= ledge.position.y and a.y >= ledge.position.y and not a.plunge:
				a.y = ledge.position.y
				a.grounded = true
				break
	if a.y >= GROUND:
		a.y = GROUND
		a.grounded = true
	if a.grounded:
		a.air_dodge = true
		a.jumps = 0
		a.vy = 0.0
	elif old_ground:
		a.grace = 0.10

static func _attack(s: State, heavy: bool, down: bool) -> void:
	var a: Dictionary = s.arena
	var spec: Dictionary = Catalog.WEAPONS.get(s.weapon, Catalog.WEAPONS.sword)
	var plunge: bool = down and not a.grounded
	heavy = heavy or plunge
	var cost: float = spec.cost * (1.75 if heavy else 1.0) * Catalog.Smith.effort(s)
	if s.stamina < cost:
		tip(a, "Recover stamina")
		return
	a.attack_buffer = 0.0
	a.heavy_buffer = 0.0
	a.action = "heavy" if heavy else "attack"
	a.aim = a.facing
	a.range = float(spec.reach) * (33.0 if s.weapon in Catalog.RANGED else 27.0)
	if heavy:
		a.range *= 1.16
	var haste := clampf(1.0 + s.mod("haste"), 0.65, 1.6)
	a.windup = (float(spec.windup) + (0.20 if heavy else 0.0)) / haste
	a.duration = float(a.windup) + float(spec.recovery) * (1.31 if heavy else 1.0) / haste
	a.t_action = 0.0
	a.struck = false
	a.plunge = plunge
	if plunge:
		a.vy = 610.0
		a.range = 97.0
		a.windup = 0.13
		a.duration = 0.44
	a.duck = false
	s.stamina -= cost
	Gear.wear_weapon(s)
	a.stamina_delay = maxf(0.12, a.windup)
	s.sound("shoot" if s.weapon in ["bow","crossbow","gun","throwing"] else ("cast" if s.weapon in ["staff","wand","totem"] else "swing"))

static func _connect(s: State) -> void:
	var a: Dictionary = s.arena
	var box := boss_box(a)
	var distance: float = absf(a.x - a.bx)
	var ranged := s.weapon in Catalog.RANGED
	var contact := Vector2(float(a.x), float(a.y) - 20.0)
	var target := Vector2(float(a.bx), clampf(contact.y, box.position.y, box.end.y))
	var towards: bool = (float(a.bx) - float(a.x)) * int(a.aim) >= -box.size.x / 2.0
	var high_enough := absf(contact.y - target.y) <= (185.0 if ranged else 26.0)
	var in_range: bool = distance <= float(a.range) + box.size.x / 2.0
	var braced: bool = s.weapon == "gun" and Catalog.mastery(s) >= 5 and not a.moving and a.grounded
	if s.weapon == "gun" and not braced:
		a.vx = -a.aim * 101.0
		a.move_lock = 0.095
	a.origin_fx = contact
	a.impact = contact + Vector2(float(a.range) * int(a.aim), 0)
	if not high_enough or not in_range or (not towards and not a.plunge):
		return
	if a.state == "shift":
		return
	if a.state == "tell" and Patterns.MOVES[a.move][1] == "erupt":
		tip(a, "Wait for the breach")
		return
	a.impact = target
	a.attack_count += 1
	var heavy: bool = a.action == "heavy"
	var power := Catalog.damage(s, heavy) * (1.24 if s.difficulty == 0 else 1.0)
	if a.combo_time <= 0.0:
		a.combo = 0
	a.combo += 1
	a.combo_time = 0.94
	var note := ""
	var mastery := Catalog.mastery(s)
	match s.weapon:
		"sword":
			if a.combo % 3 == 0:
				note = "Arc"
				power *= 1.38 if mastery < 5 else 1.60
		"spear":
			if distance > 54.0:
				note = "Tip"
				power *= 1.33
				if mastery >= 5:
					s.stamina = minf(s.max_stamina, s.stamina + 3.0)
		"hammer":
			if heavy or mastery >= 5:
				a.expose = 2.0
				note = "Fracture"
		"dagger":
			if a.combo % (4 if mastery >= 5 else 5) == 0:
				note = "Rupture"
				power *= 2.0
			elif float(a.x - a.bx) * int(a.face_boss) < 0:
				note = "Backstab"
				power *= 1.65
		"bow":
			if heavy:
				note = "Frost"
				a.snared = maxf(float(a.snared), 1.4)
		"staff":
			if a.phase >= 2:
				note = "Radiance"
				power *= 1.35
		"axe":
			if float(a.life) <= float(a.maximum) * 0.30:
				power *= 1.50
				note = "Fell"
		"crossbow":
			a.snared = maxf(float(a.snared), 0.80)
			if mastery >= 5:
				a.expose = maxf(float(a.expose), 1.50)
			note = "Pin"
		"wand":
			if a.combo % 3 == 0:
				a.echoes.append({"time":0.11, "damage":0.70 * power, "kind":"Spark", "p":contact})
				if mastery >= 5:
					s.stamina = minf(s.max_stamina, s.stamina + 3.0)
				note = "Twin spark"
		"shield":
			if mastery >= 5 and a.expose > 0.0:
				power *= 1.50
			if heavy:
				a.expose = maxf(float(a.expose), 1.30)
				note = "Bash"
		"throwing":
			if distance < (82.5 if mastery >= 5 else 49.5):
				power *= 1.40
				note = "Fan"
		"whip":
			# Interrupt pauses a distant attack, preserving its marked zone.
			if mastery >= 5 and a.state == "tell" and distance > 66.0 and a.stun_cd <= 0.0:
				a.stunned = 0.42
				a.stun_cd = 2.2
				note = "Interrupt"
			if a.state in ["ready", "rest", "close"] and distance > 54.0:
				var inset := maxf(173.0, Patterns.bounds(a).x + 18.0)
				var pull := move_toward(float(a.bx), float(a.x), minf(33.0, distance - 42.0))
				a.bx = clampf(pull, inset, Patterns.WIDTH - inset)
				note = "Draw in"
		"claws":
			if a.bleeding <= 0.0:
				a.bleed_tick = 0.75
				a.wounds = 0
			a.wounds = mini(a.wounds + 1, 4 if mastery >= 5 else 2)
			a.bleeding = 3.0
			a.bleed_power = power * 0.20 * a.wounds
			note = "Bleed"
		"gun":
			# Armor penetration bypasses damage reduction, never the phase floor.
			if braced:
				a.expose = maxf(float(a.expose), 1.5)
			note = "Brace" if braced else "Pierce"
		"fists":
			# Stagger extends a tell without causing untelegraphed contact.
			if a.combo % 3 == 0 and a.stun_cd <= 0.0 and a.state != "strike":
				a.stunned = 0.42
				a.stun_cd = 2.2
				a.expose = maxf(float(a.expose), 0.80)
				if mastery >= 5:
					s.stamina = minf(s.max_stamina, s.stamina + 3.0)
				note = "Stagger"
		"dual":
			if a.riposte > 0.0:
				power *= 1.5
				a.riposte = 0.0
				note = "Counter"
		"totem":
			if mastery >= 5:
				a.echoes.append({"time":0.52, "damage":0.45 * power, "kind":"Spirit", "p":contact - Vector2(16,44)})
			a.echoes.append({"time":0.31, "damage":0.62 * power, "kind":"Spirit", "p":contact - Vector2(0,34)})
	if a.plunge:
		note = "Plunge"
		power *= 1.32
	var chance := clampf(0.04 + s.mod("crit"), 0.0, 0.85)
	if absi(hash([s.seed_value, a.id, a.attack_count])) % 1000 < chance * 1000:
		power *= 1.58
		note = "Critical"
	if a.expose > 0.0:
		power *= 1.20
	if a.state == "rest":
		power *= 1.25
	elif a.id == "stone" and a.phase == 3:
		power *= 0.65
	if Patterns.exposed(a):
		var weak := Patterns.weak_point(a)
		# Ranged heavy shots aim at marked targets. Melee contact requires
		# matching the illuminated opening in world height as well as reach.
		if (ranged and heavy) or (absf(contact.y - weak.y) <= 20.0 and absf(contact.x - weak.x) <= float(a.range) + 10.0):
			a.impact = weak
			power *= 2.15
			note = "Weak point"
			s.stamina = minf(s.max_stamina, s.stamina + 7.0)
	if a.id == "source" and a.phase == 4 and a.seals < 5:
		a.seals += 1
		note = Patterns.SEALS[a.seals - 1]
		s.sound("mark")
		if a.seals == 5:
			_resonate(s)
	# Boss movement and damage share a clock. Pausing the visual pose
	# for impact never changes the underlying timing.
	var before: float = a.life
	damage_boss(a, power, note, s.weapon == "gun")
	if s.weapon == "axe" and mastery >= 5 and a.life == 0.0 and before > 0.0:
		s.stamina = minf(s.max_stamina, s.stamina + 8.0)
	if s.weapon == "scythe" and not a.duel and a.life < before and s.hp < s.max_hp:
		var drained := minf(5.0 if mastery >= 5 else 3.0, minf(before - a.life, s.max_hp - s.hp))
		s.hp += drained
		tip(a, "+%d life" % roundi(drained))
	s.sound("critical" if heavy or note == "Critical" else "hit")

static func _lingering(a: Dictionary, dt: float) -> void:
	if a.bleeding > 0.0:
		a.bleed_tick -= dt
		if a.bleed_tick <= 0.0:
			a.bleed_tick += 1.0
			damage_boss(a, a.bleed_power, "Bleed")
	# Pending sparks and spirit hits retain the power of their origin weapon.
	for i: int in range(a.echoes.size() - 1, -1, -1):
		var strike: Dictionary = a.echoes[i]
		strike.time -= dt
		if strike.time <= 0.0:
			a.spirit = strike.p
			a.echo_fx = 0.14
			damage_boss(a, strike.damage, strike.kind)
			a.echoes.remove_at(i)

static func damage_boss(a: Dictionary, amount: float, note: String, pierce: bool = false) -> void:
	if a.state in ["death", "shift"]:
		return
	# A fresh ward makes each phase legible even against an overlevelled
	# weapon. Its protection lasts through precisely the first attack.
	var ward_floor := 0.0
	if a.ward:
		ward_floor = 1.0 + ceilf(float(a.maximum) * Patterns.threshold(a))
		if not pierce:
			amount *= 0.34
	elif not pierce and a.state in ["close", "tell", "strike"]:
		amount *= 0.74
	# The four-part finale must reach its final choice even with a
	# high-level build, an active poison tick or the Story assistance mode.
	if a.id == "source":
		if a.phase < 4:
			ward_floor = maxf(ward_floor, floorf(float(a.maximum) * Patterns.threshold(a)))
		elif a.seals < 5:
			ward_floor = maxf(ward_floor, ceilf(float(a.maximum) * 0.18))
			amount *= 0.34
	var dealt := mini(maxi(0, ceili(float(a.life) - ward_floor)), maxi(1, roundi(amount)))
	a.life = maxf(0.0, float(a.life) - dealt)
	if dealt == 0:
		tip(a, "Unite the five Imprints" if a.id == "source" and a.phase == 4 and a.seals < 5 else "Ward holds until the strike")
		return
	a.hit = 0.34
	a.hit_text = (note + "  " if note else "") + str(dealt)
	a.hit_pos = Vector2(float(a.bx), GROUND - float(Patterns.FOES[a.id][4]) - float(a.lift) - 4.0)

static func boss_box(a: Dictionary) -> Rect2:
	var foe: Array = Patterns.FOES[a.id]
	var w: float = foe[3]
	var h: float = foe[4]
	return Rect2(float(a.bx) - w / 2.0, GROUND - float(a.lift) - h, w, h)

static func hero_box(a: Dictionary) -> Rect2:
	var height := 19.0 if a.duck else 34.0
	return Rect2(float(a.x) - 8.0, float(a.y) - height, 16.0, height)

static func _resonate(s: State) -> void:
	var a: Dictionary = s.arena
	a.seals = 5
	a.confluence = 1.10
	a.expose = 2.4
	a.iframes = maxf(float(a.iframes), 1.2)
	tip(a, "Five Imprints united", 1.6)
	s.sound("phase")

static func _imprint(s: State) -> void:
	var a: Dictionary = s.arena
	var id: String = s.mark.get("imprint", "")
	if a.id == "source" and a.phase == 4 and a.seals < 5 and a.state != "shift":
		# The artifacts are a story key which remains usable during Silence.
		# Hold-attack players also invoke them by landing five hits instead.
		_resonate(s)
		return
	if a.duel:
		tip(a, "No powers in duels")
		return
	if not Catalog.IMPRINTS.has(id):
		tip(a, "No Imprint equipped")
		return
	if s.battle.imprint_cd > 0.0:
		tip(a, "Imprint recovers in %ds" % ceili(s.battle.imprint_cd))
		return
	if id in ["slam", "vine", "spore", "dive"] and absf(float(a.bx) - float(a.x)) > 224.0:
		tip(a, "Move closer")
		return
	if a.state == "shift":
		return
	var spec: Dictionary = Catalog.IMPRINTS[id]
	match id:
		"shield": s.battle.shield = 3
		"phase": a.iframes = 2.0
		"vine":
			a.snared = 3.0
			damage_boss(a, 1.25 * Catalog.damage(s), "Vine")
		"spore":
			a.venom = 10.0
			a.poison_tick = 0.0
		"slam":
			damage_boss(a, 3.2 * Catalog.damage(s), "Slam")
			a.expose = 3.0
		"dive":
			damage_boss(a, 1.8 * Catalog.damage(s), "Dive")
			a.iframes = 3.0
	s.sound("mark")
	s.battle.imprint_cd = float(spec.cd) * clampf(1.0 - s.mod("imprint"), 0.10, 1.0)
	tip(a, spec.name)
