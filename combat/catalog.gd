extends RefCounted

const State = preload("res://core/state.gd")
const Smith = preload("res://craft/smithy.gd")
const Gear = preload("res://craft/gear.gd")

# Units: world tiles, simulation seconds, stamina points. Arc is a cosine cutoff.
const WEAPONS := {
	"sword": {"name":"Pilgrim sword", "reach":1.95, "base":13.0, "cost":5.0, "windup":0.09, "recovery":0.26, "arc":0.18, "type":"slash",
		"detail":"A wide sweep. Every third cut repels the pack. At mastery 5 the finisher turns a full circle."},
	"hammer": {"name":"Quarry hammer", "reach":1.75, "base":32.0, "cost":13.0, "windup":0.26, "recovery":0.55, "arc":0.32, "type":"blunt",
		"detail":"Staggers and breaks guards. At mastery 5 leaves foes exposed for two seconds."},
	"bow": {"name":"Winter bow", "reach":7.0, "base":14.0, "cost":8.0, "windup":0.15, "recovery":0.39, "arc":0.98, "type":"pierce",
		"detail":"Frost arrows slow. Heavy shots freeze. At mastery 5 heavy shots pierce the whole line."},
	"staff": {"name":"Vesper staff", "reach":5.1, "base":16.0, "cost":10.0, "windup":0.21, "recovery":0.37, "arc":0.94, "type":"light",
		"detail":"Light jumps from the first foe to another within two tiles. At mastery 5 chains to a third."},
	"spear": {"name":"Hunting spear", "reach":3.1, "base":17.0, "cost":6.0, "windup":0.13, "recovery":0.34, "arc":0.90, "type":"pierce",
		"detail":"Thrust through a line. Extra damage past two tiles. At mastery 5 a tip hit refunds stamina."},
	"dagger": {"name":"Thorn knife", "reach":1.48, "base":8.0, "cost":3.0, "windup":0.05, "recovery":0.16, "arc":0.50, "type":"slash",
		"detail":"Backstabs deal double damage. Five strikes rupture the target, four at mastery 5."},
	"axe": {"name":"Feller’s axe", "reach":1.85, "base":22.0, "growth":1.6, "cost":9.0, "windup":0.19, "recovery":0.38, "arc":0.36, "type":"slash",
		"detail":"+50% against foes below 30% health. At mastery 5 each finishing blow refunds eight stamina."},
	"crossbow": {"name":"Rail crossbow", "reach":6.3, "base":30.0, "growth":1.9, "cost":12.0, "windup":0.07, "recovery":0.75, "arc":0.986, "type":"pierce",
		"detail":"Pin one target for 0.8s. At mastery 5 the bolt exposes its victim to follow-up damage."},
	"wand": {"name":"Flint wand", "reach":4.4, "base":7.0, "growth":0.61, "cost":4.0, "windup":0.05, "recovery":0.15, "arc":0.94, "type":"light",
		"detail":"Every third cast adds a twin spark. At mastery 5 it also restores three stamina."},
	"shield": {"name":"Briar buckler", "reach":1.46, "base":12.0, "growth":0.98, "cost":5.0, "windup":0.11, "recovery":0.28, "arc":0.45, "type":"blunt",
		"detail":"Bash and push. Parry for 50% longer. At mastery 5 bash exposed foes for +50%."},
	"throwing": {"name":"Fan knives", "reach":4.9, "base":10.0, "growth":0.9, "cost":7.0, "windup":0.09, "recovery":0.26, "arc":0.84, "type":"pierce",
		"detail":"Fan attack. +40% within 1.5 tiles. At mastery 5 that bonus reaches 2.5 tiles."},
	"whip": {"name":"Cinder whip", "reach":3.8, "base":15.0, "growth":1.1, "cost":6.0, "windup":0.14, "recovery":0.30, "arc":0.86, "type":"slash",
		"detail":"Pull a foe closer. At mastery 5 interrupt enemy windups from beyond two tiles."},
	"claws": {"name":"Burr claws", "reach":1.34, "base":6.0, "growth":0.55, "cost":3.0, "windup":0.05, "recovery":0.15, "arc":0.35, "type":"slash",
		"detail":"Stack bleeding for three seconds. At mastery 5 stack four wounds instead of two."},
	"scythe": {"name":"Reaper’s scythe", "reach":2.30, "base":20.0, "growth":1.55, "cost":12.0, "windup":0.22, "recovery":0.47, "arc":-0.48, "type":"slash",
		"detail":"Drain up to three health per target with a broad sweep. At mastery 5 drain up to five."},
	"gun": {"name":"Bell flintlock", "reach":7.8, "base":37.0, "growth":2.3, "cost":16.0, "windup":0.22, "recovery":0.76, "arc":0.991, "type":"pierce",
		"detail":"Pierce guards. At mastery 5 stand still to brace against recoil and expose your target."},
	"fists": {"name":"Pit gauntlets", "reach":1.20, "base":6.0, "growth":0.54, "cost":3.0, "windup":0.04, "recovery":0.14, "arc":0.48, "type":"blunt",
		"detail":"Every third punch stuns. At mastery 5 regain three stamina on stun."},
	"totem": {"name":"Echo totem", "reach":4.6, "base":13.0, "growth":0.95, "cost":10.0, "windup":0.17, "recovery":0.43, "arc":0.90, "type":"light",
		"detail":"Call a spirit to follow your strike. At mastery 5 the spirit strikes twice."},
	"dual": {"name":"Paired crescents", "reach":1.63, "base":10.0, "growth":0.72, "cost":4.0, "windup":0.06, "recovery":0.18, "arc":0.09, "type":"slash",
		"detail":"No guard. Reserve ten stamina for a quick roll. At mastery 5 a strike out of a roll gains 50% power."},
}

const RANGED := ["bow","staff","crossbow","wand","throwing","gun","totem"]
const MAGIC := ["staff","wand","totem"]

const IMPRINTS := {
	"vine":{"name":"Vine Eruption", "cd":90.0, "detail":"Bind enemies in a line for 3 seconds."},
	"spore":{"name":"Toxic Spore Cloud", "cd":120.0, "detail":"Poison nearby enemies for 10 seconds."},
	"shield":{"name":"Earth Shield", "cd":60.0, "detail":"Absorb the next three hits."},
	"slam":{"name":"Tentacle Slam", "cd":90.0, "detail":"Drive the pack back in a crushing wave."},
	"dive":{"name":"Sand Dive", "cd":120.0, "detail":"Strike nearby foes, then slip out of reach for 3 seconds."},
	"phase":{"name":"Phase Shift", "cd":45.0, "detail":"Pass unharmed through attacks for 2 seconds."},
}

static func mastery(s: State) -> int:
	return clampi(int(s.mark.get("mastery", {}).get(s.weapon, 1)), 1, 20)

static func damage(s: State, heavy: bool = false) -> float:
	var specs: Dictionary = WEAPONS.get(s.weapon, WEAPONS.sword)
	var base: float = float(specs.base) + float(specs.get("growth",1.2)) * (s.level - 1) + s.mod("damage")
	return maxf(1.0, base * (1.0 + s.mod("power")) * (1.85 if heavy else 1.0) * Gear.weapon_multiplier(s))

# Each encounter names a silhouette, maneuver and supply to carry back home.
# Explicit stat rows avoid procedural difficulty spikes on a required path.
const HABITATS := [
	["Green Slime", "Corrupted Rabbit", "Wild Wolf", "Corrupted Deer", "Night Crawler"],
	["Fungal Crawler", "Spore Sprite", "Rot Wolf", "Corrupted Ent", "Poison Toad", "Blighted Bear", "Mycelium Network"],
	["Fire Imp", "Magma Slime", "Ash Wraith", "Lava Crawler", "Ember Wolf", "Corrupted Phoenix"],
	["Drowned One", "Coral Golem", "Siren Singer", "Depth Lurker", "Abyssal Jellyfish", "Leviathan Spawn"],
	["Skeleton Warrior", "Sand Wraith", "Bone Construct", "Temporal Anomaly", "Mummy Lord", "Death Knight"],
	["Phase Stalker", "Void Wraith", "Dimension Crawler", "Reality Eater", "Echo Copy", "Null Being"],
	["Garden Guardian", "Shepherd Sentinel", "Architect Construct"],
]
const TITANS := ["", "The Hollow", "Molten Behemoth", "Deep Mother", "Time Devourer", "Reality Breaker", ""]
const ELITES := ["Vampiric", "Berserker", "Shielded", "Freezing", "Juggernaut", "Burning"]
# Silhouette, behavior, maximum HP, weakness, guaranteed salvage.
const SPECIES := {
	"Green Slime": ["slime", "leap", 15, "slash", "herb"],
	"Corrupted Rabbit": ["wolf", "shy", 20, "pierce", "meat"],
	"Wild Wolf": ["wolf", "flank", 35, "slash", "hide"],
	"Corrupted Deer": ["wolf", "charge", 50, "pierce", "meat"],
	"Night Crawler": ["crawler", "ambush", 45, "light", "crystal"],
	"Fungal Crawler": ["crawler", "leap", 40, "slash", "herb"],
	"Spore Sprite": ["sprite", "ranged", 25, "pierce", "crystal"],
	"Rot Wolf": ["wolf", "flank", 60, "slash", "hide"],
	"Corrupted Ent": ["guardian", "slam", 120, "slash", "wood"],
	"Poison Toad": ["slime", "ranged", 45, "pierce", "herb"],
	"Blighted Bear": ["wolf", "rage", 150, "pierce", "hide"],
	"Mycelium Network": ["guardian", "support", 80, "slash", "essence"],
	"Fire Imp": ["sprite", "ranged", 55, "pierce", "ore"],
	"Magma Slime": ["slime", "leap", 70, "blunt", "ore"],
	"Ash Wraith": ["wraith", "drain", 50, "light", "essence"],
	"Lava Crawler": ["crawler", "ambush", 90, "blunt", "ore"],
	"Ember Wolf": ["wolf", "flank", 85, "slash", "hide"],
	"Corrupted Phoenix": ["sprite", "ranged", 150, "pierce", "essence"],
	"Drowned One": ["knight", "drain", 100, "light", "fish"],
	"Coral Golem": ["golem", "guard", 180, "blunt", "crystal"],
	"Siren Singer": ["sprite", "ranged", 70, "pierce", "fish"],
	"Depth Lurker": ["crawler", "ambush", 120, "light", "fish"],
	"Abyssal Jellyfish": ["slime", "slam", 60, "pierce", "crystal"],
	"Leviathan Spawn": ["wolf", "charge", 250, "slash", "essence"],
	"Skeleton Warrior": ["knight", "guard", 110, "blunt", "iron"],
	"Sand Wraith": ["wraith", "drain", 80, "light", "crystal"],
	"Bone Construct": ["golem", "ranged", 220, "blunt", "ore"],
	"Temporal Anomaly": ["sprite", "rewind", 100, "light", "essence"],
	"Mummy Lord": ["wraith", "support", 180, "slash", "crystal"],
	"Death Knight": ["knight", "rage", 300, "blunt", "essence"],
	"Phase Stalker": ["wolf", "ambush", 130, "light", "hide"],
	"Void Wraith": ["wraith", "drain", 100, "light", "essence"],
	"Dimension Crawler": ["crawler", "flank", 170, "pierce", "crystal"],
	"Reality Eater": ["guardian", "slam", 250, "light", "essence"],
	"Echo Copy": ["knight", "mirror", 180, "blunt", "crystal"],
	"Null Being": ["golem", "guard", 400, "blunt", "essence"],
	"Garden Guardian": ["guardian", "support", 300, "slash", "seed"],
	"Shepherd Sentinel": ["knight", "mirror", 350, "blunt", "essence"],
	"Architect Construct": ["golem", "slam", 500, "light", "essence"],
	"The Hollow": ["guardian", "support", 1600, "slash", "essence"],
	"Molten Behemoth": ["golem", "slam", 2000, "blunt", "essence"],
	"Deep Mother": ["crawler", "ranged", 1800, "pierce", "essence"],
	"Time Devourer": ["wraith", "rewind", 2200, "light", "essence"],
	"Reality Breaker": ["guardian", "mirror", 3000, "light", "essence"],
}

# A species' field-guide grade stays legible after damage, difficulty changes
# and temporary effects. Special encounters can raise the displayed threat.
const THREAT := ["E","D","C","B","A","S"]
const THRESHOLDS := [30,60,120,260,800]

static func threat_grade(species: String, elite: bool = false, sentinel: bool = false) -> String:
	if not SPECIES.has(species):
		return "?"
	var hp := int(SPECIES[species][2])
	var grade := 0
	for limit: int in THRESHOLDS:
		if hp<limit: break
		grade += 1
	# A sentinel already carries an elite trait. Count the stronger modifier once.
	grade += 2 if sentinel else int(elite)
	return THREAT[mini(grade,THREAT.size()-1)]
