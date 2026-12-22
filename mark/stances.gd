extends RefCounted
## Weapon stances are modifiers of the equipped weapon. The same function is
## consumed by field, dungeon and duel combat. Tick and rendering never grant XP.
const State = preload("res://core/state.gd")
const RANGED := ["bow", "crossbow", "throwing", "gun"]
const ARCANE := ["staff", "wand", "totem"]
const NAMES := {"throwing":"Throwing weapons","dual":"Dual wield"}
const SCALING := {"bow":"Agility","staff":"Intelligence","melee":"Strength"}

static func attribute(weapon: String) -> String:
	if weapon in RANGED:
		return "bow"
	if weapon in ARCANE:
		return "staff"
	return "melee"

static func title(weapon: String) -> String:
	return NAMES.get(weapon,weapon.capitalize())

static func gain(s: State, style: String, key: String) -> float:
	match style:
		"sword1": return 0.15 if key=="dodge" else 0.0
		"sword2": return 0.10 if key=="power" else 0.0
		"bow1": return 0.12 if key=="speed" else 0.0
		"bow2": return 0.10 if key=="crit" else 0.0
		"hammer1": return 0.12 if key=="guard" else 0.0
		"hammer2": return 0.25 if key=="haste" else 0.0
		"staff1": return 0.15 if key=="imprint" else 0.0
		"staff2": return 0.20 if key=="resistance" else 0.0
		"spear1": return 0.15 if key=="guard" and s.stamina>s.max_stamina*0.5 else 0.0
		"spear2": return 0.10 if key=="speed" else 0.0
		"dagger1": return 0.20 if key=="dodge" else 0.0
		"dagger2": return 0.15 if key=="power" and s.hp<s.max_hp*0.5 else 0.0
		"axe1": return 0.25 if key=="power" and s.stamina<s.max_stamina*0.5 else 0.0
		"crossbow1": return 0.20 if key=="crit" and s.stamina>=s.max_stamina*0.75 else 0.0
		"crossbow2": return 0.4 if key=="haste" and s.stamina<s.max_stamina*0.5 else 0.0
		"wand2": return 3.0 if key=="damage" and s.battle.get("imprint_cd",0.0)>0.0 else 0.0
		"shield1":
			if key=="armor":
				return 4.0
			if key=="speed":
				return -0.08
		"shield2": return 4.0 if key=="damage" and s.hp>=s.max_hp*0.75 else 0.0
		"throwing1":
			if key=="speed":
				return 0.18
			if key=="guard":
				return -0.07
		"throwing2": return 0.20 if key=="loot" else 0.0
		"whip1": return 0.2 if key=="dodge" and s.stamina>=s.max_stamina*0.5 else 0.0
		"whip2":
			if s.stamina<s.max_stamina*0.5:
				if key=="guard":
					return 0.12
				if key=="crit":
					return 0.12
		"claws1":
			if key=="crit":
				return 0.16
			if key=="armor":
				return -2.0
		"claws2": return 0.25 if key=="speed" and s.hp<s.max_hp*0.5 else 0.0
		"scythe2": return 0.24 if key=="power" and (s.minute<360 or s.minute>=1200) else 0.0
		"gun1":
			if key=="power":
				return 0.18
			if key=="haste":
				return -0.12
		"gun2": return 0.20 if key=="guard" and s.stamina<s.max_stamina*0.6 else 0.0
		"fists1": return 0.16 if key=="crit" and s.hp>=s.max_hp*0.9 else 0.0
		"fists2": return 6.0 if key=="stamina" else 0.0
		"totem1": return 0.18 if key=="power" and not s.companion.is_empty() else 0.0
		"totem2": return 0.20 if key=="imprint" and s.companion.is_empty() else 0.0
		"dual1":
			if key=="dodge":
				return 0.25
			if key=="power":
				return -0.05
		"dual2": return 0.18 if key=="power" and s.stamina>=s.max_stamina*0.65 else 0.0
	return 0.0

static func victory(s: State, style: String) -> void:
	match style:
		"axe2":
			s.stamina=minf(s.max_stamina,s.stamina+12.0)
		"wand1":
			s.battle.imprint_cd=maxf(0.0,float(s.battle.get("imprint_cd",0.0))-4.0)
		"scythe1":
			if s.hp>0.0 and not s.mark.pacts.has("blood"):
				s.hp=minf(s.max_hp,s.hp+5.0)
