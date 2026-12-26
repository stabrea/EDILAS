extends RefCounted
## Per-hit techniques and ongoing wounds. Game time advances these effects
## once per fixed step. Particle lifetimes never schedule a damage event.
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")
const Catalog = preload("res://combat/catalog.gd")
const FX = preload("res://combat/effects.gd")
const Ward = preload("res://combat/sanctuary.gd")

static func _refund(s: State, value: float) -> void:
	s.stamina = minf(s.stamina + value,s.max_stamina)

static func on_hit(s: State, mob: Dictionary, power: float, mastery: int) -> float:
	var b := s.battle
	var d := s.pos.distance_to(mob.p)
	var flexible: bool = mob.elite != "Juggernaut" and not mob.titan
	match s.weapon:
		"axe":
			if mob.hp < 0.30 * mob.max_hp:
				power *= 1.5
				FX.add(s,"burst",mob.p,mob.p,FX.WOUND,0.26,"",0.52)
		"crossbow":
			# Pin immobilizes a target without cancelling an already locked shot.
			mob.root = maxf(mob.root,0.8)
			if mastery >= 5:
				mob.expose = 1.4
		"wand":
			if b.chain == 3:
				power *= 1.75
				FX.add(s,"bolt",s.pos+Vector2(-0.2,0.26),mob.p,FX.SUN,0.22)
				if mastery >= 5:
					_refund(s,3.0)
		"shield":
			if mastery >= 5 and mob.expose > 0:
				power *= 1.5
		"throwing":
			if d <= (2.5 if mastery >= 5 else 1.5):
				power *= 1.4
			FX.add(s,"bolt",s.pos,mob.p,FX.SUN,0.18)
		"whip":
			if flexible:
				if d > 2.0 and mastery >= 5 and mob.tell > 0:
					mob.tell = 0.0
					mob.stun = 0.45
				if mob.tell <= 0 and d > 1.0:
					var pull := (s.pos - Vector2(mob.p)).limit_length(minf(1.0,d - 1.0))
					mob.p = Space.move_safe(s,mob.p,pull)
		"claws":
			if mob.get("bleed",0.0) <= 0.0:
				mob.wounds = 0
				mob.drip = 1.0
			mob.wounds = mini(4 if mastery >= 5 else 2, int(mob.wounds)+1)
			mob.bleed = 3.0
			mob.bleed_power = ceilf(power * 0.33)
		"scythe":
			var siphon := minf(5.0 if mastery >= 5 else 3.0,ceilf(minf(mob.hp,power) * 0.2))
			if s.hp < s.max_hp and siphon > 0.0:
				s.hp = minf(s.max_hp,s.hp+siphon)
				FX.add(s,"bolt",mob.p,s.pos,FX.ROOT,0.20)
		"gun":
			if mastery >= 5 and b.get("braced",false):
				mob.expose = 1.6
		"fists":
			if b.chain == 3 and flexible:
				mob.tell = 0.0
				mob.stun = 0.42
				if mastery >= 5:
					_refund(s,3.0)
		"totem":
			mob.spirit_count = 2 if mastery >= 5 else 1
			mob.spirit_wait = 0.23
			mob.spirit_power = roundf(power * 0.65)
			mob.spirit_from = s.pos
		"dual":
			if mastery >= 5 and b.get("roll_cut",false):
				power *= 1.5
	return power

static func tick(s: State, mob: Dictionary, dt: float) -> void:
	if mob.get("bleed",0.0) > 0.0:
		mob.bleed = maxf(0.0,mob.bleed-dt)
		mob.drip -= dt
		if mob.drip <= 0.000001:
			mob.drip += 1.0
			var wound: int = int(mob.wounds * mob.bleed_power)
			mob.hp -= wound
			FX.text(s,mob.p,"−%d" % wound,FX.WOUND)
			FX.add(s,"spark",mob.p,mob.p,FX.WOUND,0.2)
	if mob.get("spirit_count",0) <= 0 or mob.hp <= 0:
		return
	mob.spirit_wait -= dt
	if mob.spirit_wait > 0:
		return
	var at: Vector2 = mob.spirit_from
	if s.weapon != "totem" or not Ward.can_target(s,mob) or Ward.protected_at(s,at) or at.distance_to(mob.p) > float(Catalog.WEAPONS.totem.reach) or not Space.visible(s,at,mob.p):
		mob.spirit_count = 0
		return
	mob.spirit_count -= 1
	mob.spirit_wait = 0.23
	mob.hp -= mob.spirit_power
	mob.hurt = 0.16
	FX.add(s,"bolt",at,mob.p,FX.ROOT,0.19)
	FX.add(s,"spark",mob.p,mob.p,FX.ROOT,0.25)
	FX.text(s,mob.p,str(int(mob.spirit_power)),FX.ROOT)
