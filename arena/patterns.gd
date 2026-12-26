extends RefCounted

## Attack geometry and authored encounter scores in 640 × 360 stage units.
## The simulation, telegraph and impact art share the same rectangles.
const GROUND := 283.0
const WIDTH := 796.0
const DUELS := ["marcus", "grimm", "steel", "wanderer", "herald"]
const FOES := {
	"slime": ["Slime King", 160, 11, 60, 50, "89d7b3"],
	"harvest": ["Harvest Horror", 330, 15, 47, 101, "ff944b"],
	"blight": ["Blight Mother", 570, 18, 66, 107, "d2bcff"],
	"stone": ["Stone Titan", 830, 22, 74, 109, "ff9561"],
	"kraken": ["Kraken", 1130, 24, 72, 97, "71e5de"],
	"wyrm": ["Sand Wyrm", 1420, 27, 65, 92, "ffcd8f"],
	"sovereign": ["Void Sovereign", 1880, 30, 55, 111, "b196fc"],
	"source": ["The Source", 2540, 34, 60, 129, "ffda7b"],
	"marcus": ["Marcus", 75, 7, 22, 38, "ebba75"],
	"grimm": ["Grimm", 225, 13, 22, 38, "ff9454"],
	"steel": ["Commander Steel", 330, 15, 22, 38, "c8e8f7"],
	"wanderer": ["The Wanderer", 430, 17, 22, 38, "afe1cf"],
	"herald": ["The Herald", 570, 19, 42, 89, "ff9d9a"],
}
# The Source mimics the equipped weapon, recites old dangers, extinguishes
# the sky, then forces the five artifacts into a single chord.
const MIRROR := {"sword":"blade", "bow":"volley", "spear":"pike", "dagger":"blink",
	"hammer":"maul", "staff":"prism", "axe":"hew", "crossbow":"quarrel", "wand":"pair",
	"shield":"bash", "throwing":"fan", "whip":"crack", "claws":"rend", "scythe":"reap",
	"gun":"pistol", "fists":"flurry", "totem":"idol", "dual":"paired"}
const WEAK := {"stone":Vector2(-3,-69), "kraken":Vector2(-5,-55),
	"wyrm":Vector2(-14,-68), "source":Vector2(-3,-66)}
const SEALS := ["Spore", "Shield", "Slam", "Dive", "Phase"]
const SIGILS := [Color("#b5e49e"), Color("#ff975c"), Color("#82e2e5"), Color("#f9da96"), Color("#b9a2ff")]
const SCORES := {
	"slime": [
		["bounce", "spit"], ["slimewave", "bounce", "spit"], ["spit", "bounce", "slimewave"]],
	"harvest": [
		["whip", "seeds", "effigies"], ["roots", "miasma", "whip"], ["seeds", "whip", "roots", "miasma"]],
	"blight": [
		["bloom", "snare", "wall"], ["acid", "rot", "snare"], ["breath", "scream", "wall", "rot"]],
	"stone": [
		["pound", "boulder", "quake"], ["split", "shards", "split"], ["quake", "forge", "pound"]],
	"kraken": [
		["tentacle", "geyser", "ink"], ["surge", "geyser", "tentacle"], ["eye", "tide", "surge"]],
	"wyrm": [
		["breach", "debris", "burrow"], ["sink", "burrow", "debris"], ["tail", "sand", "breach", "sink"]],
	"sovereign": [
		["tear", "thread", "fold"], ["echo", "fold", "tear"], ["erasure", "thread", "echo", "fold"]],
	"source": [
		["blade", "highcut", "blade"], ["roots", "tentacle", "burrow", "whip"],
		["erasure", "memory", "echo"], ["edict", "mandate", "breath", "scales"]],
	"marcus": [
		["cut", "lunge"], ["lunge", "highcut", "cut"], ["highcut", "cut", "lunge"]],
	"grimm": [
		["anvil", "cut"], ["forge", "lunge", "anvil"], ["anvil", "forge", "highcut"]],
	"steel": [
		["lunge", "highcut"], ["brace", "thrust", "lunge"], ["thrust", "highcut", "brace"]],
	"wanderer": [
		["step", "thrust"], ["echo", "lunge", "step"], ["cut", "echo", "step"]],
	"herald": [
		["verdict", "step", "thrust"], ["scales", "verdict", "fold"], ["echo", "verdict", "edict"]]
}

# Name, geometry vocabulary, seconds of tell, active and recovery, response.
# A pattern never spawns unrelated hurt zones after the warning is visible.
const MOVES := {
	"blade": ["Your sword", "low", 0.91, 0.17, 1.25, "Jump the arc"],
	"pike": ["Your spear", "blow", 0.93, 0.16, 1.32, "Evade the thrust"],
	"volley": ["Your bow", "rain", 1.13, 0.20, 1.28, "Leave the arrows"],
	"blink": ["Your dagger", "dash", 0.83, 0.17, 1.34, "Jump the rush"],
	"maul": ["Your hammer", "drop", 1.21, 0.23, 1.29, "Move off the mark"],
	"prism": ["Your staff", "high", 1.10, 0.30, 1.29, "Duck under the light"],
	"hew": ["Your axe", "blow", 1.05, 0.21, 1.45, "Jump the blade"],
	"quarrel": ["Your crossbow", "high", 0.89, 0.22, 1.28, "Duck under the bolt"],
	"pair": ["Your wand", "twins", 0.93, 0.18, 1.20, "Leave the lines"],
	"bash": ["Your shield", "dash", 0.96, 0.23, 1.31, "Jump the charge"],
	"fan": ["Your knives", "trident", 1.13, 0.17, 1.23, "Step into a gap"],
	"crack": ["Your whip", "pull", 0.88, 0.18, 1.16, "Move off the mark"],
	"rend": ["Your claws", "warp", 0.87, 0.19, 1.32, "Step aside"],
	"reap": ["Your scythe", "burst", 1.04, 0.22, 1.34, "Leave the ring"],
	"pistol": ["Your gun", "high", 0.89, 0.13, 1.48, "Duck under the shot"],
	"flurry": ["Your fists", "leap", 1.03, 0.20, 1.31, "Leave the mark"],
	"idol": ["Your totem", "mirror", 1.11, 0.22, 1.24, "Jump both blades"],
	"paired": ["Your twin blades", "low", 0.79, 0.19, 1.21, "Jump the slash"],
	"bounce": ["Royal bounce", "leap", 1.15, 0.17, 1.80, "Step aside"],
	"spit": ["Glass spit", "rain", 1.20, 0.19, 1.35, "Leave the lines"],
	"slimewave": ["Crown ripple", "low", 0.98, 0.18, 1.55, "Jump the wave"],
	"whip": ["Vine whip", "low", 0.91, 0.18, 1.30, "Jump the vines"],
	"seeds": ["Bitter seeds", "rain", 1.16, 0.21, 1.45, "Leave the lines"],
	"effigies": ["Straw sentries", "twins", 1.10, 0.24, 1.48, "Move between them"],
	"roots": ["Bindweed", "trident", 1.05, 0.26, 1.36, "Step into a gap"],
	"miasma": ["Spore cloud", "bank", 1.30, 0.50, 1.18, "Go to clear air"],
	"bloom": ["Spore burst", "burst", 1.22, 0.24, 1.45, "Leave the ring"],
	"snare": ["Tendril grip", "pull", 0.93, 0.20, 1.40, "Move off the mark"],
	"wall": ["Mycelium", "twins", 1.06, 0.35, 1.33, "Leave the lines"],
	"acid": ["Acid rain", "rain", 1.19, 0.25, 1.26, "Find a dry lane"],
	"rot": ["Toxic floor", "flood", 1.05, 0.46, 1.38, "Jump or take the ledge"],
	"breath": ["Last breath", "pocket", 1.48, 0.52, 1.55, "Enter the amber gap"],
	"scream": ["Grief cry", "cry", 1.10, 0.14, 1.50, "Roll or parry"],
	"pound": ["Basalt fist", "blow", 1.20, 0.19, 1.69, "Jump or roll"],
	"boulder": ["Quarry stone", "drop", 1.12, 0.18, 1.47, "Run clear"],
	"quake": ["Fault line", "low", 0.96, 0.24, 1.61, "Jump the crack"],
	"split": ["Three hammers", "trident", 1.13, 0.26, 1.39, "Step into a gap"],
	"shards": ["Splinter rain", "rain", 0.94, 0.24, 1.29, "Find a dry lane"],
	"forge": ["Coals", "flood", 1.20, 0.35, 1.52, "Jump or take the ledge"],
	"tentacle": ["Sucker lash", "twins", 1.04, 0.27, 1.32, "Evade the arms"],
	"geyser": ["Salt columns", "trident", 1.16, 0.22, 1.34, "Step into a gap"],
	"ink": ["Ink wash", "bank", 1.31, 0.46, 1.26, "Move out of the ink"],
	"surge": ["Rising tide", "flood", 1.25, 0.51, 1.36, "Jump or take the ledge"],
	"eye": ["Eye beam", "high", 0.87, 0.28, 1.14, "Duck on deck"],
	"tide": ["Keel sweep", "low", 0.87, 0.23, 1.26, "Leap over the arm"],
	"breach": ["Sand breach", "erupt", 1.12, 0.25, 1.50, "Leave the trail"],
	"debris": ["Skull fall", "rain", 0.99, 0.19, 1.22, "Find a dry lane"],
	"burrow": ["Burrow", "erupt", 1.02, 0.22, 1.46, "Leave the trail"],
	"sink": ["Quicksand", "flood", 1.10, 0.44, 1.32, "Jump or take the ledge"],
	"tail": ["Tail sweep", "low", 0.86, 0.21, 1.25, "Jump the tail"],
	"sand": ["Sandstorm", "high", 1.00, 0.44, 1.39, "Duck on the sand"],
	"tear": ["Reality tear", "drop", 1.13, 0.32, 1.36, "Leave the rift"],
	"thread": ["Thread pull", "pull", 0.92, 0.19, 1.31, "Move off the mark"],
	"fold": ["Dimension fold", "warp", 0.96, 0.18, 1.36, "Escape the fold"],
	"echo": ["Split timeline", "mirror", 1.24, 0.20, 1.43, "Jump both blades"],
	"erasure": ["Erasure", "pocket", 1.37, 0.42, 1.19, "Enter the amber gap"],
	"mandate": ["Mandate", "high", 0.92, 0.33, 1.21, "Duck under the light"],
	"scales": ["The scales", "twins", 0.97, 0.24, 1.23, "Evade the pillars"],
	"edict": ["Final edict", "cry", 0.92, 0.13, 1.32, "Roll or parry"],
	"memory": ["Remembrance", "past", 1.15, 0.28, 1.49, "Leave both memories"],
	"cut": ["Low cut", "blow", 0.98, 0.16, 1.47, "Jump or parry"],
	"lunge": ["Lunge", "dash", 0.95, 0.21, 1.36, "Jump or parry"],
	"highcut": ["High cut", "high", 0.88, 0.19, 1.28, "Duck on the ground"],
	"anvil": ["Anvil drop", "leap", 1.03, 0.19, 1.33, "Step aside"],
	"brace": ["Shield rush", "dash", 0.86, 0.24, 1.24, "Jump or parry"],
	"thrust": ["Pike thrust", "blow", 0.78, 0.16, 1.17, "Jump or parry"],
	"step": ["Ghost step", "warp", 0.91, 0.16, 1.29, "Leave the marks"],
	"verdict": ["Verdict", "bank", 1.30, 0.27, 1.26, "Find sanctuary"],
}

static func threshold(a: Dictionary) -> float:
	if a.duel:
		return 0.0
	if a.id == "source":
		return maxf(0.0, 1.0 - 0.25 * a.phase)
	return 0.70 if a.phase == 1 else (0.30 if a.phase == 2 else 0.0)

static func exposed(a: Dictionary) -> bool:
	return WEAK.has(a.id) and a.phase >= 3 and a.state == "rest" and (
		a.id != "source" or (a.phase == 4 and a.seals == 5))

static func weak_point(a: Dictionary) -> Vector2:
	var offset: Vector2 = WEAK[a.id]
	return Vector2(a.bx - offset.x * a.face_boss, GROUND - float(a.lift) + offset.y)

static func reflected(a: Dictionary) -> bool:
	return a.id == "sovereign" and a.phase == 3 and a.state not in ["shift", "death"]

static func bounds(a: Dictionary) -> Vector2:
	var inset := 20.0
	if a.duel:
		inset += 108.0
	if a.id in ["harvest", "herald"]:
		inset += (int(a.phase) - 1) * 42.0
	return Vector2(inset, WIDTH - inset)

static func timing(a: Dictionary, difficulty: int) -> Vector3:
	var def: Array = MOVES[a.move]
	var speed := 1.0 - (float(a.phase) - 1.0) * 0.07
	var aid := 1.26 if difficulty == 0 else (0.94 if difficulty == 2 else 1.0)
	# Tall barriers and long runs keep their guaranteed travel time.
	var tell := maxf(0.60, float(def[2]) * speed * aid)
	if def[1] in ["pocket", "bank", "burst", "drop", "leap", "erupt"]:
		tell = maxf(tell, 1.03)
	return Vector3(tell, float(def[3]), maxf(1.0, float(def[4]) * aid * speed))

static func ledges(a: Dictionary) -> Array[Rect2]:
	var y := 226.0
	var width := 84.0
	if (a.duel and a.id != "herald") or (a.id == "source" and a.phase == 3):
		return []
	match a.id:
		"kraken": y -= 10.0 * (int(a.phase) - 1)
		"sovereign": width -= 14.0 * (int(a.phase) - 1)
		"wyrm": y -= 8.0
		"herald": width = 52.0
	var inset := 168.0
	if a.id in ["herald","harvest","sovereign"]:
		inset += 36.0 * (int(a.phase) - 1)
	var pads: Array[Rect2] = []
	if (int(a.get("erased", 0)) & 1) == 0:
		pads.append(Rect2(inset - width / 2.0, y, width, 9))
	if (int(a.get("erased", 0)) & 2) == 0:
		pads.append(Rect2(WIDTH - inset - width / 2.0, y, width, 9))
	return pads

static func _column(center: float, width: float, height: float = 184.0) -> Rect2:
	return Rect2(center - width / 2.0, GROUND - height, width, height)

static func aim(a: Dictionary) -> void:
	var kind: String = MOVES[a.move][1]
	var x: float = a.x
	var b: float = a.bx
	var limit := bounds(a)
	var direction := signf(x - b) if absf(x - b) > 1.0 else 1.0
	var zones: Array[Rect2] = []
	a.target = b
	a.origin = b
	a.face_boss = int(direction)
	a.pocket = 0.0
	match kind:
		"low": zones.append(Rect2(0, GROUND - 28, WIDTH, 28))
		"high": zones.append(Rect2(0, GROUND - 188, WIDTH, 165))
		"cry": zones.append(Rect2(0, GROUND - 220, WIDTH, 220))
		"flood": zones.append(Rect2(0, GROUND - 34, WIDTH, 34))
		"bank":
			if x < WIDTH / 2.0:
				zones.append(Rect2(0.0, GROUND - 200.0, x + 80.0, 200.0))
			else:
				zones.append(Rect2(x - 80.0, GROUND - 200.0, WIDTH - x + 80.0, 200.0))
		"pocket":
			var safe := clampf(x - direction * 100.0, limit.x + 54.0, limit.y - 54.0)
			zones.append(Rect2(0, GROUND - 220, safe - 52, 220))
			zones.append(Rect2(safe + 52, GROUND - 220, WIDTH - safe - 52, 220))
			a.pocket = safe
		"burst": zones.append(_column(b, 184.0, 133.0))
		"rain", "trident":
			var spacing := 106.0 if kind == "rain" else 134.0
			for j: int in [-1, 0, 1]:
				zones.append(_column(x + j * spacing, 43.0 if kind == "rain" else 60.0))
		"twins":
			zones.append(_column(x, 65.0))
			# Do not nearly overlap the first pillar.
			var other := x - direction * 138 if absf(x - b) < 110.0 else b
			zones.append(_column(other, 60.0))
		"past":
			zones.append(_column(x, 73.0))
			zones.append(_column(float(a.memory), 73.0))
		"drop": zones.append(_column(x, 129.0))
		"pull": zones.append(_column(x, 79.0, 131.0))
		"blow":
			var reach := 162.0 if a.id == "stone" else 114.0
			zones.append(_column(b + direction * (reach - 24.0) / 2.0, reach + 24.0, 45.0))
		"leap", "warp", "erupt":
			a.target = clampf(x, 173.0, WIDTH - 173.0)
			# The clamped landing is what the player sees at both arena edges.
			zones.append(_column(a.target, 122.0, 184.0 if kind == "erupt" else 106.0))
		"dash", "mirror":
			a.target = clampf(x + direction * 60.0, 173.0, WIDTH - 173.0)
			var left := minf(b, x) - 60.0
			zones.append(Rect2(left, GROUND - 38.0, absf(b - x) + 120.0, 38.0))
			if kind == "mirror":
				zones.append(Rect2(WIDTH - left - absf(b - x) - 120.0, GROUND - 38.0, absf(b - x) + 120.0, 38.0))
	a.memory = x
	a.zones = zones
