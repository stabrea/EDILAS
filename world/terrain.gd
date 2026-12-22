extends RefCounted

# The Atlas is pure with respect to the campaign. Chunks cache the immutable base
# only. Depletion, warding, exploration and building belong to the live session.
const VERSION := 1
const SIDE := 16
const CACHE_LIMIT := 100
const CITIES := ["Haven • Community Hall", "Verdant Rest", "Ironhold", "Port Duskfall",
	"Grimwatch", "Sanctuary", "The Golden Terrace", "Ancient Greenhouse",
	"Dragon's Lair", "Ocean Temple", "Hall of Moving Shadows", "Last Caravan"]
const DUNGEONS := ["The Old Mines", "Corrupted Grove", "Scorched Wastes", "Sunken Temple",
	"Desert Tomb", "Shadow Rift", "The Final Pilgrimage", "Skull Cavern", "Blighted Marsh",
	"Frozen Depths", "Crystal Caverns", "Haunted Ruins", "Windswept Spire"]
const GATES := ["Harvest Horror", "Blight Mother", "Stone Titan", "Kraken", "Sand Wyrm",
	"Void Sovereign", "The Source"]
const MEMORIES := ["Willowbrook Graveyard", "The Split Cradle", "A Forge Gone Cold",
	"The Plumb Line", "Clock of Teeth", "The Unwritten Name", "The First Footprint"]

# Authored sidewalks. Reserve both destinations and the walk between them,
# even when the actor leaves, so building cannot trap a resident at dusk.
const ROUTINES := {
	"marcus": [Vector2i(-1, 1), Vector2i(-1, 3)],
	"martha": [Vector2i(4, -2), Vector2i(2, -2)],
	"lily": [Vector2i(-3, 4), Vector2i(-3, 2)],
	"thomas": [Vector2i(-10, -4), Vector2i(-7, -4)],
	"eldric": [Vector2i(-5, -4), Vector2i(-3, -4)],
	"garrett": [Vector2i(7, 0), Vector2i(5, 0)],
	"elena": [Vector2i(-3, -2), Vector2i(-1, -2)],
	"rosalind": [Vector2i(2, -6), Vector2i(2, -4)],
	"silas": [Vector2i(3, 5), Vector2i(3, 3)]
}

var seed_value: int
var anchors: Array[Dictionary] = []
var residents: Array[Dictionary] = []
var chunks: Dictionary = {}
var _roads: Dictionary = {}
var _safe: Dictionary = {}
var _road_y: Dictionary = {}
var _landscape: Dictionary = {}
var _clearing: Dictionary = {}
var _solids: Dictionary = {}
var _props: Dictionary = {}
var _water: Dictionary = {}
var _noise := FastNoiseLite.new()
var _spawn_cache: Dictionary = {}

func _init(world_seed: int) -> void:
	seed_value = world_seed
	_noise.seed = world_seed & 0x7fffffff
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.058
	_noise.fractal_octaves = 2
	_haven()
	_pilgrimage()
	_detours()
	_landmarks()

func _haven() -> void:
	# The southern strip is buildable. Roads and NPC routes are protected.
	_clear(Rect2i(-13, -9, 23, 21))
	_lane(Vector2i(-11, -2), Vector2i(9, -2))
	_lane(Vector2i(-2, -3), Vector2i(-2, 5))
	_lane(Vector2i(0, -2), Vector2i(0, 5))
	_lane(Vector2i(-5, 2), Vector2i(3, 2))
	_lane(Vector2i(4, -2), Vector2i(4, 5))
	_lane(Vector2i(-11, -4), Vector2i(-11, -2))
	_lane(Vector2i(-6, -4), Vector2i(-6, -2))
	_lane(Vector2i(1, -1), Vector2i(8, -1))
	_lane(Vector2i(8, -1), Vector2i(8, 0))
	_lane(Vector2i(-1, -3), Vector2i(-1, -2))
	_safe[Vector2i.ZERO] = true
	_poi("town0", "town", Vector2i(-11, -6), 0, CITIES[0], true)
	_poi("home", "room", Vector2i(-5, 0), 0, "Grandmother’s farmhouse", true)
	_poi("tavern", "room", Vector2i(-1, -5), 0, "The Rusty Tankard", true)
	_poi("shop", "room", Vector2i(4, -4), 0, "Martha’s provisions", true)
	_poi("well", "well", Vector2i(3, 1), 0, "Standing stones • Well")
	_poi("altar", "altar", Vector2i(-6, -5), 0, "Eldric’s altar")
	_poi("workbench", "workbench", Vector2i(-4, 4), 0, "Joiner’s bench")
	_poi("campfire", "campfire", Vector2i(-1, 4), 0, "Common fire")
	_poi("furnace", "furnace", Vector2i(7, -1), 0, "Garrett’s forge")
	for id: String in ROUTINES:
		var path: Array = ROUTINES[id]
		_lane(path[0], path[1], false)
		var person := {"id": id, "kind": "npc", "art": id, "p": path[0],
			"region": 0, "name": id.capitalize()}
		anchors.append(person)
		residents.append(person)
	# The millpond, timberline and rocky cut stay reachable on every seed.
	for y: int in range(5, 12):
		for x: int in range(1, 9):
			var p := Vector2i(x, y)
			if Vector2(x - 4.5, (y - 8.0) * 1.3).length() < 3.25:
				_water[p] = true
				_safe[p] = true
	_props[Vector2i(4, 6)] = "fish"
	_props[Vector2i(7, 8)] = "fish"
	_props[Vector2i(2, 9)] = "fish"
	for x: int in [-9, -7, -5, 0, 3, 6]:
		_props[Vector2i(x, -8)] = "tree"
	for p: Vector2i in [Vector2i(-10, 0), Vector2i(-9, 2), Vector2i(-12, 2),
			Vector2i(8, 3), Vector2i(9, 5)]:
		_props[p] = "ore"
	for p: Vector2i in [Vector2i(-8, 1), Vector2i(-8, 4), Vector2i(6, 5), Vector2i(1, -7)]:
		_props[p] = "herb"
	for p: Vector2i in [Vector2i(-7, 4), Vector2i(-9, -3), Vector2i(1, 6), Vector2i(6, 2)]:
		_props[p] = "bush"
	for p: Vector2i in [Vector2i(-9, 4), Vector2i(-10, 6), Vector2i(-9, 9),
			Vector2i(8, -4), Vector2i(6, -7), Vector2i(7, 4), Vector2i(9, 8)]:
		_props[p] = "tree"
	for p: Vector2i in [Vector2i(-7, -2), Vector2i(-3, -3), Vector2i(1, 2),
			Vector2i(5, -1), Vector2i(-6, 3), Vector2i(1, -6)]:
		_lamp(p)

func _pilgrimage() -> void:
	_road()
	for i: int in 7:
		var x := i * 34
		var side := 1 if i % 2 == 1 else -1
		if i > 0:
			var city := Vector2i(x + 2, -4)
			_spur(city, true)
			_poi("town%d" % i, "town", city, i, CITIES[i], true)
			_lamp(Vector2i(x + 4, -2))
		var cave := Vector2i(x + 14, side * 6)
		var ruin := Vector2i(x + 11, -side * 10)
		var gate := Vector2i(x + 24, -2)
		_spur(cave)
		_spur(ruin)
		_spur(gate)
		_poi("dungeon%d" % i, "dungeon", cave, i, DUNGEONS[i])
		_poi("ruin%d" % i, "ruin", ruin, i, MEMORIES[i])
		_poi("gate%d" % i, "gate", gate, i, GATES[i])
		_lamp(Vector2i(x + 23, 2))
		_lamp(Vector2i(x + 25, 2))

func _detours() -> void:
	# Optional sites never sit on the road into a later chapter. Their
	# region is explicit so map markers and travel cannot skip a gate.
	for i: int in range(1,6):
		var town := Vector2i(34 * i + 8, 14)
		_spur(town, true)
		_poi("town%d" % (6 + i), "town", town, i, CITIES[6 + i], true)
		_lamp(town + Vector2i(2, 2))
	for i: int in 6:
		var cave := Vector2i(34 * i + 18, -13)
		_spur(cave)
		_poi("dungeon%d" % (7 + i), "dungeon", cave, i, DUNGEONS[7 + i])
	for i: int in [3,5]:
		var breach := Vector2i(34 * i + 21, 8)
		var kind := "rift" if i == 3 else "shadow"
		_spur(breach)
		_poi(kind, kind, breach, i, "The Moving Rift" if i == 3 else "Shadow World")

# Crossings, causeways and orchards mark the roads between town and gate.
# Protect the through-line at y=0 as a shortcut even where the pavement bends.
const CURVES := [
	[0,0,0,-1,-2,1,0,0,0,0],
	[0,0,2,3,2,-1,0,-1,0,0],
	[0,0,-2,-3,0,2,0,1,0,0],
	[0,0,1,1,3,3,0,0,0,0],
	[0,0,2,-1,-2,0,0,2,0,0],
	[0,0,-3,0,3,0,0,-2,0,0],
	[0,0,0,0,0,0,0,0,0,0]
]

func _road() -> void:
	_lane(Vector2i(8,0), Vector2i(234,0), false)
	for x: int in range(8,235):
		var shape: Array = CURVES[floori(x / 34.0)]
		var t := (x % 34) * 0.25
		var idx := floori(t)
		var y := roundi(lerpf(shape[idx], shape[idx+1], t - idx))
		_road_y[x] = y
		_lane(Vector2i(x,y), Vector2i(x,y+1))

func _landmarks() -> void:
	# Rotwood's fruiting ring and a split avenue of trees.
	for dx: int in range(-4,5):
		for dy: int in range(-4,5):
			var r := dx * dx + dy * dy
			var p := Vector2i(47 + dx, -5 + dy)
			if r >= 7 and r <= 11 and p not in _safe:
				_props[p] = "mushroom"
			elif r <= 3 and p not in _safe:
				_landscape[p] = "water"
	for x: int in [38,40,43,46,49,51,53]:
		var p := Vector2i(x, int(_road_y[x]) + 3)
		if p not in _safe:
			_props[p] = "tree"
	# The red seam snakes under the causeway by Ironhold.
	for y: int in range(-11,12):
		var x := 79 + roundi(2.0 * sin(y * 0.46))
		for offset: int in [0,1]:
			var p := Vector2i(x+offset, y)
			if p not in _safe:
				_landscape[p] = "hazard"
		if y % 3 == 1 and Vector2i(x-2,y) not in _safe:
			_props[Vector2i(x-2,y)] = "ore"
	# The flooded customs yard, split by three piers.
	for x: int in range(107,124):
		for y: int in range(-6,8):
			var p := Vector2i(x,y)
			if p in _safe or x in [109,115,121]:
				continue
			if x + y < 105 or x + y > 127:
				continue
			_landscape[p] = "water"
			if (x * 5 + y) % 19 == 0:
				_props[p] = "fish"
	for x: int in [109,115,121]:
		_lamp(Vector2i(x,-4))
	# Two exposed ribs across the sand. The corridor behind them is open.
	for i: int in 5:
		for side: int in [-1,1]:
			var p := Vector2i(143 + i * 3, side * (5 - absi(2-i)))
			if p not in _safe:
				_props[p] = "tree" if i % 2 == 0 else "ore"
	# At the edge of the Void the terrain fractures along straight faults.
	for x: int in range(175,191):
		for y: int in range(-8,9):
			var p := Vector2i(x,y)
			if p in _safe or p in _clearing:
				continue
			if posmod(x-y,7) <= 1:
				_landscape[p] = "hazard"
			elif posmod(x + 3*y, 11) == 1:
				_props[p] = "mushroom"
	# Paradise repeats with unsettling exactness.
	_clear(Rect2i(208,-8,21,17))
	for x: int in range(210,228,3):
		for y: int in [-6,-3,4,7]:
			var p := Vector2i(x,y)
			if p not in _safe:
				_props[p] = "tree" if y in [-6,7] else "bush"

func _clear(rect: Rect2i) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			_clearing[Vector2i(x,y)] = true

func _lamp(p: Vector2i) -> void:
	_props[p] = "lamp"
	_solids[p] = true
	_safe[p] = true

func _spur(pos: Vector2i, building: bool = false) -> void:
	var approach := pos + Vector2i.DOWN * (2 if building else 0)
	var x := pos.x - 3 if building and pos.y > 0 else pos.x
	var start := Vector2i(x, _road_y.get(x, 0))
	_lane(start, Vector2i(x,approach.y))
	_lane(Vector2i(x,approach.y), approach)

func _lane(start: Vector2i, end: Vector2i, paved: bool = true) -> void:
	var p := start
	while true:
		if paved:
			_roads[p] = true
		_safe[p] = true
		_clearing[p + Vector2i.RIGHT] = true
		_clearing[p + Vector2i.LEFT] = true
		_clearing[p + Vector2i.UP] = true
		_clearing[p + Vector2i.DOWN] = true
		if p == end:
			break
		if p.x != end.x:
			p.x += signi(end.x - p.x)
		else:
			p.y += signi(end.y - p.y)

func _poi(id: String, kind: String, p: Vector2i, region: int, title: String, building: bool = false) -> void:
	anchors.append({"id": id, "kind": kind, "art": id if kind == "room" else kind,
		"p": p, "region": region, "name": title})
	var radius := 1 if building else 0
	for dx: int in range(-radius - 1, radius + 2):
		for dy: int in range(-radius - 1, radius + 2):
			var cell := p + Vector2i(dx,dy)
			_safe[cell] = true
			if absi(dx) <= radius and absi(dy) <= radius:
				_solids[cell] = true

func schedule(minute: int) -> void:
	# Walk the duty change in 1-minute steps. Position is a pure clock query,
	# so sleeping, restoring and leaving the map all lead to identical schedules.
	for person: Dictionary in residents:
		var route: Array = ROUTINES[person.id]
		var night := minute < 360 or minute >= 1080
		var origin: Vector2i = route[0 if night else 1]
		var target: Vector2i = route[1 if night else 0]
		var step := (minute + 360) % 720 + 1
		var dx := clampi(target.x - origin.x, -step, step)
		step = maxi(step - absi(dx), 0)
		person.p = origin + Vector2i(dx, clampi(target.y - origin.y, -step, step))

func region_at(p: Vector2i) -> int:
	# Haven is the cartographer's zero. The final journey folds back to the
	# Architects' origin. ±2.5 cells of coastline cannot cross a gate anchor.
	var distance := Vector2(p).length()
	if distance > 201.0:
		return 6
	var coast := distance + 2.5 * _noise.get_noise_2d(p.x * 0.67, p.y * 0.67)
	return clampi(1 + floori((coast - 28.0) / 34.0), 0, 6)

func _hash(p: Vector2i, salt: int = 0) -> int:
	# Two rounds of bounded integer mixing. No global or frame-dependent RNG.
	var h := (seed_value ^ (p.x * 73856093) ^ (p.y * 19349663) ^ salt) & 0x7fffffff
	h = (((h >> 16) ^ h) * 0x45d9f3b) & 0x7fffffff
	h = (((h >> 16) ^ h) * 0x45d9f3b) & 0x7fffffff
	return h ^ (h >> 16)

func terrain(p: Vector2i) -> Dictionary:
	var region := region_at(p)
	var road := _roads.has(p)
	var fixed := _safe.has(p)
	var ground := "road" if road else "grass"
	var prop: String = _props.get(p, "")
	if _water.has(p):
		ground = "water"
	elif p in _landscape:
		ground = _landscape[p]
	elif not fixed and not _clearing.has(p) and prop.is_empty():
		var field := _noise.get_noise_2d(p.x + 117, p.y - 285)
		var roll := _hash(p) % 1000
		if field < _floodline(region):
			ground = "water" if region in [0, 1, 3, 6] else "hazard"
			if ground == "water" and roll < 96:
				prop = "fish"
		else:
			if field > 0.32 or (region in [2, 4, 5] and field > -0.1):
				ground = "stone"
			prop = _flora(region, ground, roll, field)
	var solid := _solids.has(p) or ground in ["wall", "water", "hazard"] or prop in ["tree", "ore"]
	return {"region": region, "ground": ground, "object": prop,
		"solid": solid, "protected": fixed or _props.has(p)}

func _floodline(region: int) -> float:
	match region:
		1: return -0.43
		2: return -0.31
		3: return -0.14
		4: return -0.52
		5: return -0.22
		6: return -0.40
	return -0.35

func _flora(region: int, ground: String, roll: int, field: float) -> String:
	if ground == "stone":
		if roll < 135: return "ore"
		if roll < 163: return "mushroom" if region != 2 else "herb"
	elif region in [2, 4, 5]:
		if roll < 29: return "tree"
		if roll < 61: return "ore"
		if roll < 94: return "mushroom"
		if roll < 117: return "herb"
	else:
		if roll < (155 if region == 1 else 80) and field >= -0.16: return "tree"
		if roll < 96: return "bush"
		if roll < (185 if region == 1 else 128): return "mushroom"
		if roll < 167: return "herb"
	return ""

func tile(p: Vector2i) -> Dictionary:
	# Arithmetic shifts and low bits keep -1 in chunk -1, offset 15.
	var chunk := Vector2i(p.x >> 4, p.y >> 4)
	var cells: Array = chunks.get(chunk, [])
	if cells.is_empty():
		if chunks.size() >= CACHE_LIMIT:
			chunks.erase(chunks.keys()[0])
		for y: int in SIDE:
			for x: int in SIDE:
				cells.append(terrain(chunk * SIDE + Vector2i(x,y)))
		chunks[chunk] = cells
	return cells[(p.y & 15) * SIDE + (p.x & 15)]

func _spawnable(p: Vector2i) -> bool:
	if p.length_squared() <= 144 or _safe.has(p) or _clearing.has(p):
		return false
	for site: Dictionary in anchors:
		if p.distance_squared_to(site.p) < (49.0 if site.kind == "town" else 16.0):
			return false
	if p.x in _road_y and absi(p.y - _road_y[p.x]) < 4:
		return false
	return not terrain(p).solid

func combat_spawns(near: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var center := Vector2i(near.x >> 3, near.y >> 3)
	for y: int in range(-2, 3):
		for x: int in range(-2, 3):
			var cell := center + Vector2i(x,y)
			if not _spawn_cache.has(cell):
				if _spawn_cache.size() >= 256:
					_spawn_cache.erase(_spawn_cache.keys()[0])
				var roll := _hash(cell, 983)
				var p := cell * 8 + Vector2i(2 + roll % 5, 2 + ((roll >> 5) % 5))
				var pack: Array[Vector2i] = []
				if _spawnable(p):
					pack.append(p)
					if roll % 7 == 0 and _spawnable(p + Vector2i(1, 1)):
						pack.append(p + Vector2i(1, 1))
					if roll % 21 == 0 and _spawnable(p + Vector2i(-1, 1)):
						pack.append(p + Vector2i(-1, 1))
				_spawn_cache[cell] = pack
			result.append_array(_spawn_cache[cell])
	return result
