extends RefCounted
## The attack preview and contact test consume the same frozen shape data.
## Secondary zones use a common hit policy. Overlap never multiplies a blow.
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")

const PACKS := [
	["Drowned One", "Death Knight", "Mummy Lord", "Skeleton Warrior"],
	["Rot Wolf", "Siren Singer", "Blighted Bear", "Fungal Crawler"],
	["Depth Lurker", "Corrupted Phoenix", "Ember Wolf", "Coral Golem"],
	["Temporal Anomaly", "Ash Wraith", "Mycelium Network", "Bone Construct"],
	["Phase Stalker", "Echo Copy", "Void Wraith", "Reality Eater"],
	["Null Being", "Garden Guardian", "Shepherd Sentinel", "Architect Construct"],
]
# Cartwheel sentinels by mining seam, paired with their own elite technique.
const SENTINELS := [
	["Green Slime","Shielded"],
	["Corrupted Ent","Vampiric"],
	["Corrupted Phoenix","Burning"],
	["Coral Golem","Juggernaut"],
	["Death Knight","Berserker"],
	["Null Being","Freezing"],
]
const TITAN_LORE := {
	"The Hollow": "The crown feeds the pack with each thorn bloom. Clear the small ones before the stem blooms.",
	"Molten Behemoth": "The fault opens along your line of approach. Step across it, then stay close during the outer quake.",
	"Deep Mother": "Tentacles sweep across the deck. Step towards her or away. Sideways is where the hooks fall.",
	"Time Devourer": "The clock has four hands. Stand between them. Do not let its single rewind surprise you.",
	"Reality Breaker": "It borrows your style and draws an X. Slip along one of the axes. Do not flee diagonally."
}
const TIPS := {
	"leap": "The creature commits to one patch of ground. Step out of the ring.",
	"shy": "It backs away first. Dodge across its charge when it turns.",
	"flank": "Circles to one side before charging. Sidestep the strip or catch it with a parry.",
	"charge": "Leave the marked lane. A well-timed guard opens a counter.",
	"ambush": "A short detection range lets you set up a heavy opening strike.",
	"ranged": "Closes to firing distance then backs away. Attack by bow, or run down its flank.",
	"slam": "The blow falls at its feet. Move outside the ring or roll through.",
	"rage": "Below two-fifths health it moves faster and warns for only half a second.",
	"support": "Its pulses heal nearby allies. Prioritize this one.",
	"drain": "Unguarded strikes restore its health. Keep a guard ready.",
	"guard": "Frontal light attacks glance off. Flank it, use a hammer or charge a heavy blow.",
	"rewind": "It heals once at low health. Its unguarded attacks slow you.",
	"mirror": "It mirrors your choice of melee or ranged. Switch weapons between its attacks."
}
const AFFIX_TIPS := {
	"Vampiric": "Recovers half the damage from unguarded blows.",
	"Berserker": "Wounds make its blows heavier.",
	"Shielded": "The first light hit is halved, opening a short damage window.",
	"Freezing": "Unguarded blows chill your stride for two seconds.",
	"Juggernaut": "Cannot be staggered by a hammer, frozen with arrows or shoved by a weapon.",
	"Burning": "Unguarded blows burn twelve stamina."
}

static func rift_species(s: State, roll: int, encounter: int) -> String:
	# Each floor mixes complementary melee and ranged roles. A low tier
	# cannot roll an endgame construct even if the selected burden is easy.
	var tier: int = s.flags.get("rift_tier",1)
	var limit := clampi(2 + floori(tier / 40.0),2,PACKS.size())
	var room := (s.seed_value + tier * 11 + s.floor_no) % limit
	if room < 0:
		room += limit
	var slot := 2 * (roll % 2) + (encounter % 2)
	return PACKS[room][slot]

static func extra_zones(s: State, mob: Dictionary) -> Array:
	var zones: Array = []
	var q: Vector2 = mob.target
	var axis: Vector2 = mob.dir
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var side := axis.orthogonal()
	match mob.name:
		"The Hollow":
			for v: Vector2 in [side,-side,axis,-axis]:
				zones.append([q+v*1.65,0.72])
		"Molten Behemoth":
			if mob.step % 2 == 1:
				for i in range(1,4):
					zones.append([q+axis*(1.5+i),0.82])
			else:
				# A safe pocket at the heart after the initial slam.
				mob.radius = 0.34
				for i in 8:
					zones.append([q+Vector2.from_angle(i*TAU/8.0)*2.35,0.93])
		"Deep Mother":
			for i: int in [-2,-1,1,2]:
				zones.append([q+side*(1.7*i),0.92])
		"Time Devourer":
			for i in 4:
				var arm := Vector2.from_angle(mob.step*0.4+i*PI/2)
				for factor in [1.4,2.8]:
					zones.append([q+arm*factor,0.67])
		"Reality Breaker":
			for v: Vector2 in [Vector2.ONE,Vector2(-1,1),Vector2(1,-1),-Vector2.ONE]:
				zones.append([q+v,0.71])
				zones.append([q+v*2.0,0.77])
	if s.place == "rift" and not mob.line:
		var burden: String = s.flags.get("beyond",{}).get("run",{}).get("risk","")
		match burden:
			"teeth":
				# Leave the direction of travel open. Punish lateral strafing.
				zones.append([q+side*1.3,0.62])
				zones.append([q-side*1.3,0.62])
			"tide":
				zones.append([q+axis*1.3,0.75])
				zones.append([q-axis*1.3,0.75])
			"stone":
				mob.radius += 0.42
			"blood":
				if s.hp < s.max_hp * 0.5:
					zones.append([q+side*mob.side*1.3,0.7])
			"wane":
				if s.stamina < s.max_stamina * 0.5:
					mob.radius += 0.5
	# Reject zones behind a wall. If the player builds during a warning,
	# _resolve still checks the current sightline at contact.
	var open: Array = []
	for zone: Array in zones:
		if Space.visible(s,mob.p,zone[0]):
			open.append(zone)
	return open
