extends RefCounted
## One simulation for the wilderness and indoor rooms.
## Commands have no references to the camera, nodes or Input singleton.

const State = preload("res://core/state.gd")
const Arsenal = preload("res://combat/arsenal.gd")
const Catalog = preload("res://combat/catalog.gd")
const Gear = preload("res://craft/gear.gd")
const Encounters = preload("res://combat/encounters.gd")
const FX = preload("res://combat/effects.gd")
const Techniques = preload("res://combat/techniques.gd")
const Space = preload("res://combat/space.gd")
const Swimming = preload("res://journey/swimming.gd")
const Lessons = preload("res://mark/attunement.gd")

func start(s: State) -> void:
	s.weapon = "sword"
	s.bag["sword"] = maxi(s.count("sword"),1)
	s.battle = {"cleared":{},"kills":0,"by_kind":{},"last_day":s.day,"sequence":0,
		"shield":0,"imprint_cd":0.0,"escrow":{},"coins":0,"lairs":{},"dormant":{},
		"tend":0.0,"heal_pending":false}
	enter(s)

func enter(s: State) -> void:
	preload("res://journey/stance.gd").reset(s)
	if s.has_meta(&"drill_strike"): s.remove_meta(&"drill_strike")
	if s.has_meta(&"drill_chain"): s.remove_meta(&"drill_chain")
	s.battle.merge({"mobs":[],"fx":[],"aggro":false,"stream":0.0,"moving":false,
		"swing":0.0,"swing_total":0.0,"windup":0.0,"windup_total":0.0,"heavy":false,"direction":s.facing,
		"roll":0.0,"roll_cd":0.0,"roll_dir":s.facing,"immune":0.0,"guard":false,
		"parry":0.0,"parry_cd":0.0,"hurt":0.0,"slow":0.0,"recover":0.0,
		"echo":0,"echo_time":0.0,"echo_spent":false,"chain":0,"chain_time":0.0,"attack_buffer":0.0,"heavy_buffer":false,
		"dodge_buffer":0.0,"dual_time":0.0,"companion":s.pos,"assist":1.2,"hint":0.0},true)

func cleared(s: State) -> bool:
	# The final rift chamber is explicitly empty. The shrine remains required.
	if s.place == "rift" and s.flags.get("rift_tier", 0) == 200 and s.floor_no == 3:
		return true
	var prefix := Encounters.route(s)
	for id: String in s.battle.cleared:
		if id.begins_with(prefix):
			return true
	return false

func move_safe(s: State, from: Vector2, delta: Vector2) -> Vector2:
	return Space.move_safe(s,from,delta)

func render_fx(canvas: CanvasItem, s: State, project: Callable) -> void:
	FX.draw(canvas,s,project)

func _tip(s: State, label: String) -> void:
	if s.battle.hint <= 0.0:
		s.battle.hint = 1.4
		FX.text(s,s.pos,label,FX.SUN)

func _next(s: State) -> void:
	var keys := Catalog.WEAPONS.keys()
	var index := keys.find(s.weapon)
	for i in range(1,keys.size()):
		var id: String = keys[(index+i)%keys.size()]
		if s.count(id) > 0:
			_equip(s,id)
			return
	_tip(s,"Forge a second weapon")

func _equip(s: State, id: String) -> void:
	var b := s.battle
	if b.swing > 0 or b.roll > 0 or b.hurt > 0:
		s.notify("Finish the move before switching.")
		return
	if id not in Catalog.WEAPONS or s.count(id) <= 0:
		s.notify("Keep this weapon in your pack to wield it.")
		return
	if s.weapon != id:
		b.echo = 0
		b.echo_time = 0.0
	Gear.select_weapon(s, id)
	b.chain = 0
	b.chain_time = 0.0
	b.attack_buffer = 0.0
	s.notify(Catalog.WEAPONS[id].name)
	s.sound("pick")

func _direction(s: State, aim: Vector2) -> Vector2:
	if not aim.is_zero_approx():
		return aim.normalized()
	var nearest := Space.nearest(s,s.pos,maxf(7.0,float(Catalog.WEAPONS[s.weapon].reach)),[],Lessons.can_target)
	if nearest and s.pos.distance_squared_to(nearest.p) > 0.001:
		return s.pos.direction_to(nearest.p)
	return s.facing.normalized() if not s.facing.is_zero_approx() else Vector2.RIGHT

func _begin(s: State, aim: Vector2) -> void:
	var b := s.battle
	var specs: Dictionary = Catalog.WEAPONS[s.weapon]
	var heavy: bool = b.heavy_buffer
	var empowered: bool = heavy and b.get("echo",0) == 3
	var cost: float = (specs.cost + (10.0 if heavy and not empowered else 0.0)) * Catalog.Smith.effort(s)
	if s.stamina < cost:
		_tip(s,"Catch your breath")
		return
	s.stamina -= cost
	Gear.wear_weapon(s)
	b.echo_spent = empowered
	if empowered:
		b.echo = 0
		b.echo_time = 0.0
		FX.add(s,"burst",s.pos,s.pos,FX.ICE,0.32,"",1.2)
	b.recover = 0.30
	b.attack_buffer = 0.0
	b.heavy_buffer = false
	b.heavy = heavy
	b.braced = not b.moving
	b.roll_cut = s.weapon == "dual" and b.get("dual_time",0.0) > 0
	b.dual_time = 0.0
	b.direction = _direction(s,aim)
	s.facing = b.direction
	b.windup = specs.windup + (0.16 if heavy else 0.0)
	b.windup_total = b.windup
	b.swing = b.windup + specs.recovery + (0.12 if heavy else 0.0)
	b.swing_total = b.swing
	b.sequence += 1
	b.chain = int(b.chain) % 3 + 1 if b.chain_time > 0 else 1
	b.chain_time = b.swing + 0.5
	s.sound("cast" if s.weapon in Catalog.MAGIC else "shoot" if s.weapon in Catalog.RANGED else "swing")

func _roll(s: State, move: Vector2) -> void:
	var b := s.battle
	if b.roll_cd > 0 or b.windup > 0:
		return
	if s.stamina < 10.0:
		_tip(s,"Need 10 stamina")
		return
	s.stamina -= 10.0
	b.swing = 0.0
	b.dodge_buffer = 0.0
	b.attack_buffer = 0.0
	b.roll = 0.20
	b.roll_cd = 0.30 if s.weapon == "dual" else 0.50
	b.dual_time = 0.54 if s.weapon == "dual" else 0.0
	b.recover = 0.30
	var safety := 0.16 * clampf(1.0 + s.mod("dodge"),0.6,1.75)
	if s.weapon == "dual":
		safety *= 1.4
	if s.flags.get("assist",false):
		safety += 0.1
	b.immune = maxf(b.immune,safety)
	b.roll_dir = s.facing if move.is_zero_approx() else move.normalized()
	s.facing = b.roll_dir
	s.sound("dodge")

func _weapon_hit(s: State, mob: Dictionary, factor: float) -> void:
	var b := s.battle
	var specs: Dictionary = Catalog.WEAPONS[s.weapon]
	var mastery := Catalog.mastery(s)
	var thrust: Vector2 = mob.p - s.pos
	var rear: float = mob.dir.dot(thrust.normalized())
	var weak: bool = specs.type == mob.weak
	var crit_roll := ("%d/%d/%s" % [s.seed_value,b.sequence,mob.id]).hash() % 10000
	var crit := float(crit_roll) < 10000 * clampf(0.04+s.mod("crit"),0.0,0.85)
	var power := Catalog.damage(s,b.heavy) * factor
	if b.get("echo_spent",false):
		power *= 1.4
	if s.companion == "marcus" and s.weapon not in Catalog.MAGIC:
		power *= 1.10
	elif s.companion == "eldric" and s.weapon in Catalog.MAGIC:
		power *= 1.20
	if weak:
		power *= 1.25
	if rear > 0.65:
		power *= 2.0 if s.weapon == "dagger" else 1.5
	elif rear > -0.45:
		power *= 1.25
	if mob.expose > 0:
		power *= 1.30
	if b.by_kind.get(mob.name,0) >= 50:
		power *= 1.10
	if mob.role == "guard" and mob.tell <= 0 and mob.stun <= 0 and rear < -0.45 and s.weapon not in ["hammer","gun"] and not b.heavy:
		power *= 0.45
	if mob.elite == "Shielded" and s.weapon != "gun" and mob.hurt <= 0 and mob.expose <= 0 and not b.heavy:
		power *= 0.5
		mob.expose = 0.7
	var push := 0.5 if b.heavy else 0.0
	match s.weapon:
		"sword":
			if b.chain == 3:
				push += 0.82
				power *= 1.3
		"dagger":
			mob.combo += 1
			if mob.combo >= (4 if mastery >= 5 else 5):
				crit = true
				power *= 1.55
				mob.combo = 0
		"spear":
			if thrust.length() > 2.0:
				power *= 1.5
				if mastery >= 5:
					s.stamina = minf(s.stamina + 3.0,s.max_stamina)
		"hammer":
			if mob.elite != "Juggernaut" and not mob.titan:
				mob.stun = 0.42
				mob.tell = 0.0
			if mastery >= 5:
				mob.expose = 2.0
		"bow":
			mob.chill = 1.1
			if b.heavy and mob.elite != "Juggernaut" and not mob.titan:
				mob.stun = 0.75
				mob.tell = 0.0
				push = 0.0
		_:
			power = Arsenal.on_hit(s,mob,power,mastery)
			if s.weapon == "shield":
				push += 0.7
			elif s.weapon in ["whip","gun","totem","crossbow"]:
				push = 0.0
	if push > 0 and mob.elite != "Juggernaut" and not mob.titan and mob.tell <= 0:
		mob.p = Space.move_safe(s,mob.p,thrust.normalized() * push)
	if crit:
		power *= 1.55
	var tint := FX.ICE if weak else FX.SUN if crit else Color("fff2dc")
	var value := maxi(1,roundi(power))
	mob.hp -= value
	mob.weapon_kill = mob.hp <= 0
	if mob.weapon_kill and s.weapon == "axe" and mastery >= 5:
		s.stamina = minf(s.max_stamina,s.stamina + 8.0)
	mob.hurt = 0.16
	mob.active = true
	FX.text(s,mob.p,str(value) + ("!" if crit else " +" if weak else ""),tint)
	FX.contact(s,mob,thrust,tint,b.heavy,crit)
	s.sound("critical" if crit else "hit")

func _impact(s: State) -> void:
	var b := s.battle
	var specs: Dictionary = Catalog.WEAPONS[s.weapon]
	var line: Vector2 = b.direction
	var spin: bool = s.weapon == "sword" and b.chain == 3 and Catalog.mastery(s) >= 5
	var single: bool = s.weapon in ["staff","gun","wand","crossbow","whip","totem"] or (s.weapon == "bow" and not (b.heavy and Catalog.mastery(s) >= 5))
	var target: Dictionary = {}
	var nearest: float = specs.reach
	if s.mode=="room" and s.place=="academy":
		var mannequin := Vector2(-4,-2)
		var reach := mannequin-s.pos
		if reach.length()<=nearest and (spin or line.dot(reach.normalized())>=float(specs.arc)):
			s.set_meta(&"drill_strike",s.elapsed)
			var combo := int(s.get_meta(&"drill_chain",0))
			combo = (combo+1 if combo<2 else 1) if not b.heavy else (3 if combo==2 else 0)
			s.set_meta(&"drill_chain",combo%3)
			FX.add(s,"spark",mannequin,mannequin,FX.SUN,0.22)
			s.sound("hit")
			FX.text(s,mannequin,["Light first","Light again","Heavy next","Well struck"][combo],FX.SUN)
			if combo==3 and s.flags.get("crossing_practice",0)!=s.day:
				s.flags.crossing_practice=s.day
				s.award("combat",8)
				s.notify("Tavi records a clean sequence. +8 combat XP.")
	for mob: Dictionary in b.mobs:
		var diff: Vector2 = mob.p - s.pos
		var distance := diff.length()
		if distance > specs.reach or not Lessons.can_target(s,mob) or not Space.visible(s,s.pos,mob.p):
			continue
		if not spin and distance > 0.23 and line.dot(diff.normalized()) < specs.arc:
			continue
		if single:
			if distance <= nearest:
				target = mob
				nearest = distance
		else:
			_weapon_hit(s,mob,1.0)
	var tip: Vector2 = s.pos + line * float(specs.reach)
	if s.weapon in Catalog.RANGED or s.weapon in ["spear","whip"]:
		var end: Vector2 = target.p if target else tip
		if not target and not Space.visible(s,s.pos,end):
			end = s.pos
			for i in ceili(10.0 * specs.reach):
				var next := s.pos + line * ((i+1) * 0.1)
				if not Space.visible(s,s.pos,next):
					break
				end = next
		if s.weapon == "throwing":
			var fan := acos(float(specs.arc))
			for angle: float in [-fan,0.0,fan]:
				var tip_dir := line.rotated(angle)
				var fan_tip: Vector2 = s.pos + tip_dir * minf(1.2,float(specs.reach))
				if Space.visible(s,s.pos,fan_tip):
					FX.add(s,"bolt",s.pos,fan_tip,FX.SUN,0.14)
		else:
			FX.add(s,"bolt",s.pos,end,FX.ICE if s.weapon in Catalog.MAGIC or s.weapon=="bow" else FX.SUN,0.16,s.weapon)
	else:
		FX.add(s,"arc",s.pos,tip,FX.ICE if b.get("echo_spent",false) else FX.SUN,0.17,"spin" if spin else s.weapon,specs.reach)
	if target:
		_weapon_hit(s,target,1.0)
		if s.weapon == "staff":
			var hit := [target.id]
			for i in (2 if Catalog.mastery(s) >= 5 else 1):
				var other := Space.nearest(s,target.p,2.0,hit,Lessons.can_target)
				if not other:
					break
				hit.append(other.id)
				FX.add(s,"bolt",target.p,other.p,FX.ICE,0.24)
				_weapon_hit(s,other,0.7)
				target = other
	if s.weapon == "gun" and not (Catalog.mastery(s) >= 5 and b.get("braced",false)):
		s.pos = move_safe(s,s.pos,-line * 0.35)

func _imprint(s: State, aim: Vector2) -> void:
	if Lessons.invoke(s):
		return
	var b := s.battle
	var id: String = s.mark.get("imprint","")
	if not Catalog.IMPRINTS.has(id):
		_tip(s,"Equip an Imprint in the Mark")
		return
	if b.imprint_cd > 0:
		_tip(s,"%ds to recharge" % ceili(b.imprint_cd))
		return
	var spec: Dictionary = Catalog.IMPRINTS[id]
	if id == "shield" and b.shield >= 3:
		_tip(s,"Shield still full")
		return
	# Find valid contacts before spending the charge. Dive can always
	# grant immunity, even without a nearby foe.
	var targets: Array[Dictionary] = []
	if id in ["vine","slam","dive","spore"]:
		var line := _direction(s,aim) if id == "vine" else Vector2.ZERO
		for mob: Dictionary in b.mobs:
			if not Lessons.can_target(s,mob):continue
			var d: Vector2 = mob.p - s.pos
			if d.length() > (6.0 if id == "vine" else 4.0) or not Space.visible(s,s.pos,mob.p):
				continue
			if id == "vine" and (d.dot(line) < 0 or absf(line.cross(d)) > 0.95):
				continue
			targets.append(mob)
		if targets.is_empty() and id != "dive":
			_tip(s,"No foe in reach")
			return
	# Wand stance reads the cooldown while calculating the first hit.
	b.imprint_cd = spec.cd * clampf(1.0-s.mod("imprint"),0.5,1.0)
	if id == "shield":
		b.shield = 3
	elif id == "phase":
		b.immune = maxf(b.immune,2.0)
	elif id == "dive":
		b.immune = maxf(b.immune,3.0)
	for mob: Dictionary in targets:
		match id:
			"vine":
				mob.root = 3.0
				mob.tell = 0.0
				mob.hp -= Catalog.damage(s)
			"slam":
				mob.tell = 0.0
				mob.p = Space.move_safe(s,mob.p,s.pos.direction_to(mob.p) * 2.3)
				mob.hp -= Catalog.damage(s,true) * 1.5
			"dive":
				mob.hp -= Catalog.damage(s,true)
			"spore":
				mob.poison = 10.0
				mob.venom_tick = 0.0
		mob.active = true
		mob.hurt = 0.16
		FX.add(s,"spark",mob.p,mob.p,FX.ROOT,0.32)
	FX.text(s,s.pos,spec.name,FX.ROOT)
	FX.add(s,"burst",s.pos,s.pos,FX.ROOT,0.38,"",4.0 if id in ["slam","spore","dive"] else 1.0)
	s.sound("cast")

func _friend(s: State, dt: float) -> void:
	var b := s.battle
	if s.companion == "":
		b.companion = s.pos
		return
	var origin: Vector2 = b.companion
	var delta := s.pos - origin
	if delta.length() > 5.5 or not Space.fits(s,origin):
		b.companion = s.pos
	else:
		b.companion = preload("res://community/party_intent.gd").escort(s,origin,dt)
	if s.companion == "elena" and b.heal_pending and b.tend <= 0 and s.hp > 0:
		s.hp = minf(s.max_hp,s.hp + 5.0)
		b.heal_pending = false
		FX.text(s,s.pos,"+5",FX.ROOT)
	if b.assist > 0:
		return
	b.assist = 0.18
	var target := preload("res://community/party_intent.gd").strike_target(s)
	if target:
		b.assist = 2.2
		target.hp -= 4 + s.level * 0.65
		target.hurt = 0.14
		FX.add(s,"bolt",b.companion,target.p,FX.ROOT,0.18)

# A bank crossing can happen midway through a heavy attack. Close all
# hand-dependent windows before enemies resolve the tick; keep the cost paid.
static func _free_hands(b: Dictionary) -> void:
	b.roll = 0.0
	b.dodge_buffer = 0.0
	b.attack_buffer = 0.0
	b.heavy_buffer = false
	b.windup = 0.0
	b.swing = 0.0
	b.guard = false
	b.parry = 0.0
	b.dual_time = 0.0

func tick(s: State, dt: float, spawns: Array[Vector2i], input: Dictionary) -> void:
	if dt <= 0 or s.hp <= 0 or s.mode == "arena":
		return
	var b := s.battle
	if s.count(s.weapon) < 1 or s.weapon not in Catalog.WEAPONS:
		Gear.select_weapon(s, "sword")
		b.windup = 0.0
		b.swing = 0.0
	FX.tick(s,dt)
	b.dual_time = maxf(0.0,float(b.get("dual_time",0.0))-dt)
	b.echo_time = maxf(0.0,float(b.get("echo_time",0.0))-dt)
	if b.echo_time <= 0:
		b.echo = 0
	for key: String in ["swing","roll","roll_cd","parry","parry_cd","hurt","immune","recover","stream",
			"slow","chain_time","imprint_cd","tend","assist","hint","attack_buffer","dodge_buffer"]:
		b[key] = 0.0 if b[key] <= dt + 0.000001 else b[key] - dt
	if b.stream <= 0:
		Encounters.stream(s,spawns)
		b.stream = 0.20
	var move: Vector2 = Vector2(input.get("move",Vector2.ZERO)).limit_length(1.0)
	var swimming := Swimming.active(s)
	if swimming:
		_free_hands(b)
	var aim: Vector2 = input.get("aim",Vector2.ZERO)
	if b.windup > 0:
		if not move.is_zero_approx():
			b.braced = false
		b.windup = maxf(0.0,b.windup - dt)
		if b.windup <= 0:
			_impact(s)
	if input.get("switch",false):
		_next(s)
	if not swimming and (input.get("heavy",false) or input.get("attack",false)):
		if b.attack_buffer <= 0:
			b.heavy_buffer = false
		b.attack_buffer = 0.15
		if input.get("heavy",false):
			b.heavy_buffer = true
	if not swimming and input.get("dodge",false):
		b.dodge_buffer = 0.20
	if b.dodge_buffer > 0:
		_roll(s,move)
	var guarding: bool = not swimming and input.get("guard",false) and b.roll <= 0 and b.windup <= 0
	if guarding and s.weapon == "dual":
		guarding = false
		_tip(s,"Roll with paired blades")
	if guarding and not b.guard and b.parry_cd <= 0:
		b.parry = 0.144 if s.companion == "garrett" else 0.12
		if s.weapon == "shield":
			b.parry *= 1.5
		if s.flags.get("assist",false):
			b.parry *= 2.0
		b.parry_cd = 0.40
		s.facing = _direction(s,aim)
	b.guard = guarding
	if b.roll <= 0:
		if not swimming and input.get("imprint",false) and b.windup <= 0:
			_imprint(s,aim)
		elif not guarding and b.attack_buffer > 0 and b.swing <= 0 and b.hurt <= 0:
			_begin(s,aim)
		if b.swing <= 0 and not guarding and not move.is_zero_approx():
			s.facing = move.normalized()
	preload("res://journey/stance.gd").step(s,dt,input)
	if b.recover <= 0 and b.swing <= 0:
		var regen := maxf(1.0,22.0 + s.mod("stamina")) * clampf(1.0 + s.mod("haste"),0.4,3.0)
		regen *= 1.1 if s.companion == "lily" else 1.0
		s.stamina = minf(s.max_stamina,s.stamina + regen * dt * (0.35 if guarding else 1.0))
	var previous := s.pos
	if b.roll > 0:
		s.pos = move_safe(s,s.pos,b.roll_dir * dt * 10.25)
	elif not move.is_zero_approx():
		var speed := Swimming.speed(s) if swimming else 4.10 * clampf(1.0+s.mod("speed"),0.5,2.0)
		speed *= preload("res://community/stable.gd").pace(s)
		speed *= preload("res://journey/stance.gd").pace(s)
		speed *= 0.53 if guarding or b.windup > 0 else 1.0
		if b.slow > 0:
			speed *= 0.65
		s.pos = Space.move_safe(s,s.pos,move * dt * speed,true)
	b.moving = not previous.is_equal_approx(s.pos)
	if b.moving and not swimming and Swimming.active(s):
		_free_hands(b)
		Swimming.entered(s)
		preload("res://journey/stance.gd").reset(s)
	_friend(s,dt)
	Encounters.tick(s,dt)

func panel(s: State, page: String) -> Dictionary:
	var rows: Array = []
	var b := s.battle
	if page == "tactics":
		rows.append(s.row("back","Return to gear"))
		for title: String in Techniques.AFFIX_TIPS:
			rows.append(s.row("affix:"+title,title,Techniques.AFFIX_TIPS[title]))
		var help := "Parry as a ring closes, or leave the cross before it lands. Hold guard for a weaker block. A well-timed roll cancels recovery after a strike.\n\nEach parry or weapon kill lights one Echo. Light three to make your next heavy strike cost the same as a light one and hit 40% harder. Echo fades after 12 seconds, a weapon change or leaving the area."
		return {"title":"Timing and elite traits","body":help,"rows":rows}
	if page.begins_with("entry:"):
		var species := page.get_slice(":",1)
		if species in b.by_kind and species in Catalog.SPECIES:
			var style: String = Catalog.SPECIES[species][1]
			var lore: String = Techniques.TITAN_LORE.get(species,Techniques.TIPS.get(style,""))
			if species in Catalog.TITANS:
				lore += "\n\nIts memory reduces damage from this region’s creatures by 16 percentage points."
			return {"title":species,"body":"Base threat "+Catalog.threat_grade(species)+"  ·  "+lore,"rows":[s.row("back","Return to field guide")]}
	if page == "guide":
		for name: String in b.by_kind:
			var data: Array = Catalog.SPECIES[name]
			var count: int = b.by_kind[name]
			var evidence := "Weakness at 3 victories"
			if count >= 3:
				evidence = "Weak to %s  (+25%%)" % data[3]
			if count >= 50:
				evidence += "  ·  Mastered (+10%)"
			rows.append(s.row("page:entry:" + name,"%s  ·  Threat %s  ·  %d" % [name,Catalog.threat_grade(name),count],"%s  ·  %s  ·  Drops %s" % [str(data[1]).capitalize(),evidence,data[4]]))
		for region: int in b.lairs:
			rows.append(s.row("track:"+str(region),Catalog.TITANS[region],"Last trail  %s" % str(b.lairs[region])))
		rows.append(s.row("back","Return to gear"))
		return {"title":"Field guide","body":"%d defeated  ·  Threat E to S. Elites rise one grade, sentinels two. A cross marks the next strike. Retreat beyond the patrol. Select a creature for tactics." % b.kills,"rows":rows}
	for item: String in b.escrow:
		rows.append(s.row("claim:"+item,"Recover %s  ×%d" % [item,b.escrow[item]],"Kept safe when your pack was full. Collect one at a time."))
	for id: String in Catalog.WEAPONS:
		if s.count(id) < 1:
			continue
		var specs: Dictionary = Catalog.WEAPONS[id]
		var label: String = specs.name + ("  ·  In hand" if id == s.weapon else "")
		var desc := "%s  ·  %.1f reach  ·  %.1f stamina. %s" % [str(specs.type).capitalize(),specs.reach,float(specs.cost) * Catalog.Smith.effort_for(s,id),specs.detail]
		var selected := Catalog.Smith.specialty_for(s,id)
		if selected != "":
			desc += "  ·  " + Catalog.Smith.SPECIALTIES[selected][0] + ": " + Catalog.Smith.SPECIALTIES[selected][3]
		rows.append(s.row("equip:"+id,label,desc,id))
	rows.append(s.row("page:tactics","Timing and elite traits","Parry and defeat foes to charge your Heavy strike."))
	rows.append(s.row("page:guide","Field guide","Enemy weaknesses, salvage and Titan trails."))
	rows.append(s.row("go:mark:sheet","The Mark","Mastery, stances and Imprints."))
	rows.append(s.row("go:craft:recipes","At the forge","Make new weapons and armor."))
	var stats := "Hit %d  ·  Heavy %d  ·  Mastery %d/20" % [roundi(Catalog.damage(s)),roundi(Catalog.damage(s,true)),Catalog.mastery(s)]
	var imprint: String = s.mark.get("imprint","")
	if not Lessons.equipped(s).is_empty():
		stats += "\n" + Lessons.status(s)
	elif Catalog.IMPRINTS.has(imprint):
		var spec: Dictionary = Catalog.IMPRINTS[imprint]
		stats += "\n%s  ·  %s  %s" % [spec.name,"Ready" if b.imprint_cd <= 0 else "%ds" % ceili(b.imprint_cd),spec.detail]
	return {"title":"Gear","body":stats,"rows":rows}

func act(s: State, action: String) -> String:
	var key := action.get_slice(":",1)
	match action.get_slice(":",0):
		"equip":
			_equip(s,key)
		"claim":
			var units := int(s.battle.escrow.get(key,0))
			if units > 0 and s.trade({},{key:1},s.battle.coins):
				s.battle.coins = 0
				if units == 1:
					s.battle.escrow.erase(key)
				else:
					s.battle.escrow[key] -= 1
				s.notify("Recovered one " + key + ".")
			else:
				s.notify("Make room in your pack.")
		"affix":
			if key in Techniques.AFFIX_TIPS:
				s.notify(Techniques.AFFIX_TIPS[key])
		"track":
			if s.battle.lairs.has(int(key)):
				s.notify("Last trail  " + str(s.battle.lairs[int(key)]))
	return ""
