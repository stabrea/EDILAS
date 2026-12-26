extends RefCounted

const State = preload("res://core/state.gd")
const Techniques = preload("res://combat/techniques.gd")
const Arsenal = preload("res://combat/arsenal.gd")
const Catalog = preload("res://combat/catalog.gd")
const Space = preload("res://combat/space.gd")
const Ward = preload("res://combat/sanctuary.gd")
const FX = preload("res://combat/effects.gd")

static func route(s: State) -> String:
	var location := "shadow_field" if s.mode == "shadow_field" else "field"
	if s.mode == "dungeon":
		var tier := int(s.flags.get("rift_tier", 0)) if s.place == "rift" else 0
		location = "%s/%d/%d" % [s.place,s.floor_no,tier]
	return "%s/%d/" % [location,s.cycle]

static func spawn_id(s: State, cell: Vector2i) -> String:
	return route(s) + "%d/%d" % [cell.x,cell.y]

static func create(s: State, id: String, p: Vector2, region: int, species: String, elite: String = "") -> Dictionary:
	var data: Array = Catalog.SPECIES[species]
	var titan := species in Catalog.TITANS
	var health := float(data[2]) * (1.8 if not elite.is_empty() else 1.0)
	health *= clampf(1.0 + s.mod("enemy_armor"),0.2,20.0)
	if s.mode == "dungeon" and s.place == "dungeon0":
		health *= 1.0 + clampf((s.floor_no - 5) * 0.055,0.0,6.0)
	health *= [0.8,1.0,1.15][s.difficulty]
	return {"id":id,"p":p,"home":p,"name":species,"kind":data[0],"role":data[1],"loot":data[4],
		"weak":data[3],"region":region,"hp":ceilf(health),"max_hp":ceilf(health),"elite":elite,
		"titan":titan,"dir":Vector2.DOWN,"moving":false,"active":false,"age":0.0,"hurt":0.0,
		"cd":0.55,"zones":[],"target":p,"line":false,"radius":0.0,"tell":0.0,"tell_total":0.0,
		"stun":0.0,"chill":0.0,"root":0.0,"expose":0.0,"poison":0.0,"venom_tick":0.0,
		"revived":false,"combo":0,"step":0,"side":1 if id.hash() % 2 == 0 else -1}

static func _titan(s: State, region: int, cell: Vector2i) -> bool:
	if s.mode != "field" or s.ending.is_empty() or region not in range(1,6):
		return false
	var b := s.battle
	if int(b.dormant.get(region, 0)) > s.day:
		return false
	if b.lairs.has(region) and s.blocked(b.lairs[region]):
		b.lairs.erase(region)
	if not b.lairs.has(region):
		if s.pos.distance_to(Vector2(cell)) < 5.0 or not Space.visible(s,s.pos,Vector2(cell)):
			return false
		for p: Vector2i in s.blocks:
			if cell.distance_squared_to(p) < 36:
				return false
		b.lairs[region] = cell
		s.notify("A Titan stirs nearby. Its trail is in your field guide.")
	return b.lairs[region] == cell

static func stream(s: State, points: Array[Vector2i]) -> void:
	var b := s.battle
	if s.mode == "room":
		return
	if b.last_day != s.day:
		for key: String in b.cleared.keys():
			if (key.begins_with("field/") or key.begins_with("shadow_field/")) and b.cleared[key] < s.day:
				b.cleared.erase(key)
		b.last_day = s.day
	var present: Dictionary = {}
	for index in range(b.mobs.size()-1,-1,-1):
		var mob: Dictionary = b.mobs[index]
		if s.mode in ["field", "shadow_field"] and s.pos.distance_squared_to(mob.home) > 20.0 * 20.0:
			b.mobs.remove_at(index)
		else:
			present[mob.id] = true
	for cell in points:
		var p := Vector2(cell)
		if s.mode in ["field", "shadow_field"] and s.pos.distance_squared_to(p) > 13.0 * 13.0:
			continue
		var id := spawn_id(s,cell)
		if present.has(id) or b.cleared.has(id) or s.blocked(cell):
			continue
		var region: int = s.region
		if s.mode == "field":
			region = int(s.tile(cell).get("region",s.region))
			if region > s.unlocked or (region == 6 and s.ending.is_empty()):
				continue
		var roll := ("%d.%s" % [s.seed_value,id]).hash()
		var table: Array = Catalog.HABITATS[region]
		var count := table.size()
		if region == 0 and s.minute >= 360 and s.minute < 1200:
			count -= 1
		var species: String = table[roll % count]
		if s.place == "rift":
			species = Techniques.rift_species(s,roll,points.find(cell))
		var elite := ""
		if _titan(s,region,cell):
			species = Catalog.TITANS[region]
		elif s.mode == "dungeon" and s.place == "dungeon0" and s.floor_no == 1:
			species = "Green Slime"
		elif s.mode == "dungeon" and s.place == "dungeon0" and s.floor_no in [2,3] and int(s.flags.get("mine_ruleset",0)) == 1 and points.find(cell) == 0:
			# Change only the first threat. Other spawns retain the original
			# deterministic Haven table, so their drops and IDs remain stable.
			species = "Spore Sprite" if s.floor_no == 2 else "Fungal Crawler"
		elif region > 0 or (s.mode == "dungeon" and s.floor_no > 5):
			var chance := 20 if s.place == "rift" or s.mark.get("pacts",{}).get("architect",0) else 5
			if (roll / 103) % 100 < chance:
				elite = Catalog.ELITES[(roll >> 17) % Catalog.ELITES.size()]
		var sentinel: bool = s.place == "strata" and s.tile(cell).get("sentinel",false)
		if sentinel:
			species = Techniques.SENTINELS[region][0]
			if s.floor_no % 5 == 0:
				elite = Techniques.SENTINELS[region][1]
		var body := create(s,id,p,region,species,elite)
		body.sentinel = sentinel
		b.mobs.append(body)
		present[id] = true

static func echo(s: State) -> void:
	var b := s.battle
	var previous := int(b.get("echo",0))
	b.echo = mini(previous + 1,3)
	b.echo_time = 12.0
	if previous == 2:
		FX.text(s,s.pos,"Echo · Heavy ready", FX.ICE)
		s.sound("mark")

static func _victory(s: State, mob: Dictionary) -> void:
	var b := s.battle
	if b.cleared.has(mob.id):
		return
	b.cleared[mob.id] = s.day
	b.kills += 1
	if mob.get("weapon_kill",false):
		echo(s)
	b.by_kind[mob.name] = int(b.by_kind.get(mob.name,0)) + 1
	var bonus := 0.35 if s.place == "shadow" or s.mode == "shadow_field" else 0.0
	var drop_roll := float(("%d/%s/%d" % [s.seed_value,mob.id,s.day]).hash() % 10000) / 10000.0
	var amount := 3 if mob.titan else 2 if mob.elite != "" else 1
	var loot := {mob.loot:amount}
	if mob.elite != "" or mob.titan or drop_roll < 0.05 + bonus + s.mod("loot"):
		loot.essence = int(loot.get("essence",0)) + amount
	if mob.titan:
		b.dormant[mob.region] = s.day + 56
		b.lairs.erase(mob.region)
		if int(b.by_kind[mob.name]) == 1 and s.mark.has("resolve"):
			s.mark.resolve += 10
		loot.crystal = 3
		s.notify("%s sleeps for 56 days. Its memory wards you here." % mob.name)
	var coins := amount * (2 + int(mob.region))
	var pieces := PackedStringArray()
	for id: String in loot:
		pieces.append("+%d %s" % [loot[id],id])
	var receipt := "  ".join(pieces)
	if not s.trade({},loot,coins):
		for item: String in loot:
			b.escrow[item] = int(b.escrow.get(item,0)) + int(loot[item])
		b.coins += coins
		receipt = "Held in gear"
		s.notify("Pack full. Reclaim the haul in Gear.")
	else:
		receipt += "  +%dg" % coins
	s.award("combat", amount * (10 + 2 * int(mob.region)))
	s.sound("kill")
	FX.add(s,"burst",mob.p,mob.p,FX.SUN,0.34,"",0.8)
	FX.salvage(s,mob.p,receipt,loot.has("essence"))

static func reap(s: State) -> void:
	var b := s.battle
	for i in range(b.mobs.size()-1,-1,-1):
		var mob: Dictionary = b.mobs[i]
		if mob.hp > 0:
			continue
		if mob.name == "Corrupted Phoenix" and not mob.revived:
			mob.hp = mob.max_hp * 0.5
			mob.revived = true
			mob.weapon_kill = false
			mob.stun = 1.0
			mob.tell = 0.0
			FX.text(s,mob.p,"Reborn",FX.WOUND)
			continue
		b.mobs.remove_at(i)
		_victory(s,mob)

static func _walk(s: State, mob: Dictionary, delta: Vector2) -> void:
	if mob.root > 0 or mob.stun > 0 or delta.is_zero_approx():
		return
	var p: Vector2 = mob.p
	var next := Space.move_safe(s,p,delta)
	if next.is_equal_approx(p):
		next = Space.move_safe(s,p,delta.orthogonal() * float(mob.side))
		if next.is_equal_approx(p):
			mob.side *= -1
	if Ward.protected_at(s,next):
		return
	mob.p = next
	mob.moving = next != p

static func _resolve(s: State, mob: Dictionary) -> void:
	var b := s.battle
	var p: Vector2 = mob.p
	var target: Vector2 = mob.target
	if not Ward.can_target(s,mob):
		Ward.cancel(mob)
		return
	# A rooted charger cannot traverse its windup lane. A stationary
	# ranged foe may still fire its already locked shot.
	if mob.line and mob.root > 0.0:
		mob.line = false
		mob.zones.clear()
		mob.radius = 0.0
		return
	var warded := s.mode == "field" and (Ward.warded(s,p) or Ward.warded(s,s.pos))
	var loc := Geometry2D.get_closest_point_to_segment(s.pos,p,target) if mob.line else target
	var contact: bool = loc.distance_to(s.pos) <= mob.radius
	for zone: Array in mob.get("zones",[]):
		if s.pos.distance_to(zone[0]) <= zone[1]:
			contact = true
		FX.add(s,"burst",zone[0],zone[0],FX.WOUND,0.25,"",zone[1])
	contact = contact and Space.visible(s,p,s.pos)
	if mob.line:
		var stop := Space.move_safe(s,p,target - p)
		if not Ward.protected_at(s,stop):
			mob.p = stop
	else:
		FX.add(s,"bolt", p, target, FX.WOUND, 0.14, "hostile")
	FX.add(s,"burst",target,p,FX.WOUND,0.21,"",mob.radius)
	if mob.role == "support":
		for ally: Dictionary in b.mobs:
			if ally.id != mob.id and p.distance_squared_to(ally.p) <= 16 and ally.hp > 0 and Space.visible(s,p,ally.p):
				ally.hp = minf(ally.max_hp, ally.hp + 0.12 * ally.max_hp)
				FX.add(s,"bolt",p,ally.p,FX.ROOT,0.32)
	if not contact or b.immune > 0 or s.hp <= 0:
		return
	if b.guard and b.parry > 0:
		echo(s)
		mob.stun = 1.1
		mob.expose = 1.7
		s.sound("parry")
		s.stamina = minf(s.max_stamina,s.stamina + 6.0)
		FX.text(s,s.pos,"Parry", FX.SUN)
		return
	if b.shield > 0:
		b.shield -= 1
		b.immune = 0.45
		s.sound("block")
		FX.text(s,s.pos,"Ward",FX.ICE)
		return
	var power: float = 8.0 + 4.4 * mob.region
	power *= [0.42,1.0,1.38][s.difficulty]
	power *= (1.6 if mob.titan else 1.25 if mob.elite != "" else 1.0)
	if mob.elite == "Berserker":
		power *= 2.0 - mob.hp / mob.max_hp
	power *= clampf(1.0 + s.mod("enemy_power"),0.1,8.0)
	if warded:
		power *= Ward.ATTACK_SCALE
	var resistance := s.mod("guard")
	if b.by_kind.has(Catalog.TITANS[mob.region]):
		resistance += 0.16
	var hit := maxf(1.0, (power - s.mod("armor")) * clampf(1.0 - resistance,0.2,2.0))
	var blocked: bool = b.guard and s.stamina >= 3.0
	if blocked:
		s.stamina -= 3.0
		hit *= 0.18
		s.sound("block")
	else:
		if not warded and (mob.elite == "Freezing" or mob.role == "rewind"):
			b.slow = 2.0
		if not warded and mob.elite == "Burning":
			s.stamina = maxf(0,s.stamina - 12.0)
		s.sound("hurt")
		b.hurt = 0.20
		FX.injury(s,p)
		if not b.heavy and b.windup > 0:
			b.windup = 0.0
			b.swing = 0.0
		if s.companion == "elena" and b.tend <= 0:
			b.tend = 8.0
			b.heal_pending = true
	hit = minf(s.hp,maxf(1.0,roundf(hit)))
	if not blocked and not warded and (mob.elite == "Vampiric" or mob.role == "drain"):
		mob.hp = minf(mob.max_hp, mob.hp + hit * 0.5)
	s.hp = maxf(0.0,s.hp - hit)
	b.immune = 0.6
	FX.text(s,s.pos,"−%d" % int(hit),FX.WOUND)

static func _think(s: State, mob: Dictionary, dt: float, available: bool, fury: float) -> void:
	mob.age += dt
	mob.moving = false
	for key: String in ["cd","hurt","stun","root","chill","expose"]:
		mob[key] = maxf(0.0,mob[key] - dt)
	if mob.hp > 0 and Ward.retreat(s,mob,dt):
		return
	Arsenal.tick(s,mob,dt)
	if mob.poison > 0:
		mob.poison = maxf(0.0,mob.poison - dt)
		mob.venom_tick -= dt
		if mob.venom_tick <= 0:
			mob.hp -= ceilf(mob.max_hp * 0.042)
			mob.venom_tick += 1.0
			FX.add(s,"spark",mob.p,mob.p,FX.ROOT,0.17)
	if mob.stun > 0 or mob.hp <= 0:
		mob.tell = 0.0
		return
	var p: Vector2 = mob.p
	var dist := p.distance_to(s.pos)
	var role: String = mob.role
	var safe := Ward.protected_at(s,s.pos)
	var tether: float = 9.0 if mob.titan else 7.5
	if safe or s.pos.distance_to(mob.home) > tether or dist > 8.0:
		if mob.active or mob.tell > 0:
			Ward.cancel(mob)
		if dist < 12.0 and p.distance_squared_to(mob.home) > 0.04:
			_walk(s,mob,p.direction_to(mob.home) * dt * 1.8)
		return
	if not mob.active:
		var detect := 3.2 if role == "ambush" else 5.2
		if not mob.titan:
			detect *= preload("res://journey/stance.gd").notice(s)
		if not available or dist > detect or not Space.visible(s,p,s.pos):
			if mob.titan:
				var patrol: Vector2 = mob.home + Vector2.from_angle(mob.age * 0.33) * 1.8
				_walk(s,mob,p.direction_to(patrol) * dt * 0.68)
			return
		mob.active = true
	if mob.tell > 0:
		mob.tell = maxf(0,mob.tell - dt)
		if mob.tell <= 0:
			_resolve(s,mob)
			mob.cd = 1.2 / fury if not mob.titan else 0.8 / fury
		return
	if role == "rewind" and mob.hp < 0.4 * mob.max_hp and not mob.revived:
		mob.revived = true
		mob.hp += mob.max_hp * 0.25
		FX.text(s,mob.p,"Rewind", FX.ICE)
	if role == "mirror":
		role = "ranged" if s.weapon in Catalog.RANGED else "charge"
	var ranged := role in ["ranged","support","rewind"]
	var fast := role in ["charge","flank","shy","ambush"]
	var direction := p.direction_to(s.pos)
	var speed := 2.55 if fast else 1.75
	speed *= fury * (0.5 if mob.chill > 0.0 else 1.0)
	if mob.get("warded",false):
		speed *= 0.5
	var rage: bool = role == "rage" and mob.hp < mob.max_hp * 0.4
	if rage:
		speed *= 1.4
	var reach := 4.9 if ranged else 3.1 if fast else 1.95 if role == "slam" else 1.24
	mob.dir = direction
	if dist <= reach and mob.cd <= 0 and Space.visible(s,p,s.pos):
		mob.step += 1
		mob.line = fast and dist > 0.12
		mob.target = s.pos if role != "slam" else p
		mob.radius = 0.56 if mob.line else 1.98 if role == "slam" else 0.82
		if mob.titan:
			mob.radius *= 1.26
		mob.zones = Techniques.extra_zones(s,mob)
		mob.tell_total = (0.99 if role == "slam" else 0.75) / minf(fury,1.3)
		if rage:
			mob.tell_total = 0.5
		if mob.titan:
			mob.tell_total = maxf(1.15,mob.tell_total)
		elif not mob.zones.is_empty() or mob.radius > 1.0:
			mob.tell_total = maxf(0.85,mob.tell_total)
		if s.difficulty == 0:
			mob.tell_total += 0.35
		if mob.get("warded",false):
			mob.tell_total += 0.4
		mob.tell = mob.tell_total
		# Use the same world-space right vector as movement. Front and rear
		# have no lateral bearing. A small dead band prevents pan flicker.
		var grid := Vector2(1,-1).normalized() if s.mode in ["field","shadow_field"] else Vector2.RIGHT
		var right: Vector2 = s.get_meta(&"listener_right",grid)
		var lateral := s.pos.direction_to(p).dot(right)
		s.sound("warning" if absf(lateral)<0.09 else "warning:L" if lateral<0 else "warning:R")
		return
	if role == "shy" and mob.age < 1.3:
		direction *= -1
	elif ranged and dist < 2.5:
		direction *= -1
	elif role == "flank" and dist > reach:
		direction = direction.rotated(0.52 * mob.side)
	elif dist <= reach * 0.82 and mob.cd > 0:
		return
	_walk(s,mob,direction * dt * speed)

static func tick(s: State, dt: float) -> void:
	var b := s.battle
	var attackers := 0
	for mob: Dictionary in b.mobs:
		if mob.hp > 0 and mob.active:
			attackers += 1
	var fury := clampf(1.0 + s.mod("fury"),0.35,2.5)
	for mob: Dictionary in b.mobs:
		if mob.hp <= 0:continue
		var active: bool = mob.active
		_think(s,mob,dt,attackers < 3,fury)
		attackers += int(mob.hp > 0 and mob.active) - int(active)
	reap(s)
	# A defeat may remove the last attacker or revive a Phoenix.
	b.aggro = b.mobs.any(func(mob:Dictionary)->bool:return mob.active)
