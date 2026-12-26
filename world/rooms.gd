extends RefCounted

# Top-down rooms use the same actor feet and integer cells as the overworld.
# Layouts carry geometry and interaction points only, never a second inventory.
const State = preload("res://core/state.gd")
const Crossings = preload("res://world/crossings.gd")
const FLOOR_STYLES := [
	# Rooms on a three by three lattice, north-west = 0. Branches share their
	# first node with the path. The five mine floors teach different routes.
	[[6, 7, 8], [7, 4]],                      # Weigh house
	[[6, 3, 4, 1, 2], [3, 0]],                # Flooded mill
	[[6, 3, 0, 1, 2, 5, 8], [1, 4, 3]],       # Broken winch
	[[6, 7, 4, 3, 0, 1, 2], [7, 8]],          # Lantern road
	[[6, 3, 4, 5, 2], [5, 8]],                # King's seam
	[[6, 7, 8, 5, 4, 1, 2], [4, 3, 0]],
	[[6, 3, 4, 7, 8, 5, 2], [3, 0, 1, 4]],
	[[6, 3, 0, 1, 4, 5, 2], [4, 7, 8, 5]],
	[[6, 7, 4, 5, 2, 1, 0], [5, 8, 7]],
	[[6, 3, 4, 1, 2, 5, 8], [4, 7, 8]]
]
const SHRINES := ["Counterweight", "Blight roots", "Bellows", "Diving bell",
	"Hourglass", "Looking glass", "Last examination"]
var cells: Dictionary = {}
var anchors: Array[Dictionary] = []
var hostiles: Array[Vector2i] = []
var start := Vector2(0,3)
# Rebuilt with the floor. Both vectors point from a landing into its approach.
var entry_passage := Vector2i.ZERO
var stair_passage := Vector2i.ZERO
var wall: Dictionary
var region: int
var _rng := RandomNumberGenerator.new()
var _mirror := false
var _turn := false
var _include_alcoves := true

func _init(s: State, include_alcoves: bool = true) -> void:
	region = s.region
	_include_alcoves = include_alcoves
	wall = _cell("wall", true, true)
	if s.mode == "room":
		_interior(s.place)
		if s.place=="home" and s.flags.get("southbank",false):
			cells[preload("res://journey/waterworks.gd").BASIN_CELL].solid=true
	elif s.mode == "dungeon":
		_rng.seed = (s.seed_value ^ (int(s.place.hash()) * 991) ^ (s.floor_no * 541)
			^ (s.cycle * 577) ^ (int(s.flags.get("rift_tier", 1)) * 37 if s.place == "rift" else 0))
		_dungeon(s)
		if preload("res://world/mine_walk.gd").first(s):
			preload("res://world/mine_walk.gd").add_path(self)

func _cell(ground: String, solid: bool, safe: bool = false) -> Dictionary:
	return {"region": region, "ground": ground, "object": "", "solid": solid, "protected": safe}

func _floor(p: Vector2i, safe: bool = false, ground: String = "stone") -> void:
	cells[p] = _cell(ground, false, safe)

func _prop(p: Vector2i, prop: String, solid: bool = true) -> void:
	var cell: Dictionary = cells[p]
	cell.object = prop
	cell.solid = solid

func _place(id: String, p: Vector2i, title: String, walkable: bool = false, kind: String = "") -> void:
	anchors.append({"id": id, "kind": id if kind == "" else kind, "p":p,
		"region":region, "name":title, "art": id})
	var cell: Dictionary = cells[p]
	cell.solid = not walkable
	cell.object = ""

func _interior(place: String) -> void:
	if Crossings.STOPS.has(place):
		if place in ["skyline","rainmarket"]:
			for p:Vector2i in preload("res://pilgrimage3d/district_streets.gd").cells(place=="rainmarket"):
				_floor(p,true,"road")
		if place in ["moon_walk","starport"]:
			# Sparse lunar floor. Only the expedition equipment and anchors
			# need their own cells. The same default feeds collision and maps.
			if place=="moon_walk":wall=_cell("stone",false,true)
			var coast:=preload("res://world/stellar_shore.gd")
			for y:int in range(-21,22):
				for x:int in range(-21,22):
					if coast.walkable(Vector2i(x,y),place=="moon_walk"):_floor(Vector2i(x,y),true)
		for y in range(-4,5):
			for x in range(-6,7):
				_floor(Vector2i(x,y),true)
		_place("exit",Vector2i(0,4),"Return to the shuttle" if place=="moon_walk" else "Return to farmhouse" if place=="bathhouse" else "Return to Haven",true)
		for i in Crossings.TARGETS.size():
			var entry: Array = Crossings.STOPS[place][i]
			_place(entry[0],Crossings.TARGETS[i],entry[1],false,"district")
		if place=="skyline":
			for x in range(-6,5):_floor(Vector2i(x,-6),true,"road")
			for id:String in Crossings.Transit.STOPS:
				var lane:int=Crossings.Transit.STOPS[id]
				_floor(Vector2i(lane,-5),true,"road")
				_place(id,Vector2i(lane,-6),"Ride tram",true,"district")
		if place=="starport":
			var berth:Array=Crossings.STOPS[place][Crossings.TARGETS.size()]
			_place(berth[0],Vector2i(20,0),berth[1],true,"district")
		if place=="moon_walk":
			for i:int in Crossings.MoonWalk.SITES.size():
				var point:Vector2i=Crossings.MoonWalk.SITES[i]
				var site:Array=Crossings.STOPS[place][Crossings.TARGETS.size()+i]
				_floor(point,true)
				_place(site[0],point,site[1],true,"district")
		return
	for y: int in range(-5, 6):
		for x: int in range(-7, 8):
			if (absi(x) == 7 and absi(y) > 3) or (absi(x) > 5 and y == -5):
				continue
			_floor(Vector2i(x,y), true, "road" if absi(x) <= 1 else "stone")
	_place("exit", Vector2i(0,5), "Return outside", true)
	_prop(Vector2i(-2,4), "lamp")
	_prop(Vector2i(2,4), "lamp")
	match place:
		"home":
			_place("washdoor",Vector2i(-7,-1),"Cedar washroom",true)
			_place("hearth", Vector2i(0,-4), "Grandmother’s fireplace")
			_place("bed", Vector2i(-5, -3), "Patchwork bed")
			_place("stove", Vector2i(4, -3), "Kitchen stove")
			_place("chest", Vector2i(-5, 1), "Cedar chest")
			_place("workbench", Vector2i(5, 2), "Window bench")
			_prop(Vector2i(-3, -4), "lamp")
			_prop(Vector2i(2, -4), "crate")
			_prop(Vector2i(2, 0), "table")
		"tavern":
			_place("harold", Vector2i(0,-3), "Harold", true, "npc")
			_place("bar", Vector2i(0,-1), "Taproom counter")
			_place("stove", Vector2i(5,-3), "Harold’s range")
			_place("brew", Vector2i(-5,-3), "Ale cask")
			for x: int in [-2,-1,1,2]:
				_prop(Vector2i(x,-1), "table")
			for x: int in [-5,-3,3,5]:
				_prop(Vector2i(x,2), "table")
			_prop(Vector2i(-3,-4), "lamp")
			_prop(Vector2i(3,-4), "lamp")
		_:
			_place("market", Vector2i(0,-2), "Provisions counter")
			for x: int in [-5,5]:
				for y: int in [-3,-2,1,2]:
					_prop(Vector2i(x,y), "crate")
			_prop(Vector2i(3,-3), "lamp")
			_prop(Vector2i(-3,-3), "lamp")

func _center(idx: int) -> Vector2i:
	@warning_ignore("integer_division")
	var p := Vector2i((idx % 3 - 1) * 11, (idx / 3 - 1) * 8)
	if _mirror:
		p.x *= -1
	if _turn:
		p.y *= -1
	return p

func _room(idx: int) -> void:
	var c := _center(idx)
	var half_width := _rng.randi_range(3, 4)
	var open_edges := _rng.randi_range(0, 1) == 1
	for dy: int in range(-3,4):
		for dx: int in range(-half_width, half_width + 1):
			if not open_edges and absi(dx) + absi(dy) == half_width + 3:
				continue
			_floor(c + Vector2i(dx,dy), idx == 6, "grass" if region == 1 else "stone")
	# Safe approach sides keep stairs, puzzle, treasure and spawns disjoint.
	if idx == 6:
		_prop(c + Vector2i(-2,-2), "lamp")
	else:
		_prop(c + Vector2i(-2,-2), "ore" if region % 2 == 0 else "mushroom", region % 2 == 0)
		if region in [2, 3, 4, 5, 6]:
			cells[c + Vector2i(2,2)] = _cell("water" if region == 3 else "hazard", true)
		else:
			_prop(c + Vector2i(2,2), "herb", false)

func _connect(route: Array) -> void:
	for i: int in range(1, route.size()):
		var p := _center(route[i-1])
		var end := _center(route[i])
		var direction := (end - p).sign()
		var shoulder := Vector2i(-direction.y, direction.x)
		while p != end:
			for side: int in [-1,0,1]:
				var q := p + shoulder * side
				if not cells.has(q):
					_floor(q, false, "road")
			p += direction

func _dungeon(s: State) -> void:
	var mine := s.place == "dungeon0" and s.floor_no <= 5
	var style := s.floor_no - 1 if mine else (region * 3 + s.floor_no + _rng.randi_range(0,4)) % FLOOR_STYLES.size()
	var path: Array = FLOOR_STYLES[style][0]
	var branch: Array = FLOOR_STYLES[style][1]
	_mirror = not mine and (s.place == "shadow" or _rng.randi_range(0,1) == 1)
	_turn = not mine and (_rng.randi_range(0,1) == 1)
	var secret := mine and s.floor_no == 5 and bool(s.flags.get("ritual", false))
	var carved: Dictionary = {}
	for idx: int in path + branch + ([0] if secret else []):
		if not carved.has(idx):
			_room(idx)
			carved[idx] = true
	_connect(path)
	_connect(branch)
	var entry := _center(6)
	start = Vector2(entry)
	entry_passage = (_center(path[1])-entry).sign()
	stair_passage = (_center(path[-2])-_center(path[-1])).sign()
	_place("exit", entry + Vector2i(0,2), "Retreat to daylight", true)
	_place("stairs", _center(path.back()), "Beyond the seal", true)
	@warning_ignore("integer_division")
	var mid := _center(path[path.size() / 2])
	_place("shrine", mid + Vector2i(1,-1), SHRINES[region])
	_place("treasure", _center(branch[1]), "Pilgrim’s cache")
	if secret:
		_connect([3, 0])
		_place("spirit", _center(0), "The Ancient Spirit")
	if _include_alcoves and not mine:
		_alcove(s, carved)
	if s.place == "rift" and s.floor_no == 3 and int(s.flags.get("rift_tier", 1)) == 200:
		return
	for i: int in range(1, path.size()):
		if hostiles.size() >= 4:
			break
		var idx: int = path[i] if i < 4 else path.back()
		hostiles.append(_center(idx) + Vector2i(-1,1))
	if s.floor_no > 1:
		hostiles.append(_center(branch[1]) + Vector2i(1,1))
	_mine_stations(s, mid)

func _mine_stations(s: State, mid: Vector2i) -> void:
	if s.place != "dungeon0" or s.floor_no not in [2,3] or s.flags.get("mine_ruleset",0) != 1:
		return
	var key := "shrine/%d/%s/%d/0" % [s.cycle,s.place,s.floor_no]
	if s.flags.has(key) and not s.flags.has(key + "/rule"):
		return
	var expected_rule := 1 if s.floor_no == 2 else 3
	if s.flags.has(key + "/rule") and s.flags[key + "/rule"] != expected_rule:
		return
	for anchor: Dictionary in anchors:
		if anchor.id == "shrine":
			anchor.name = "Drainage valves" if s.floor_no == 2 else "Flooded lift"
	var ids: Array = ["mine_valve_0","mine_valve_1","mine_valve_2"] if s.floor_no == 2 else ["mine_tank_fill_small","mine_tank_fill_big","mine_tank_empty_small","mine_tank_empty_big","mine_tank_small_to_big","mine_tank_big_to_small"]
	var names: Array = ["Left valve","Middle valve","Right valve"] if s.floor_no == 2 else ["Fill little tank","Fill big tank","Empty little tank","Empty big tank","Pour little to big","Pour big to little"]
	# Flood-fill existing walkable cells, without modifying geometry or RNG.
	var reached: Dictionary = {Vector2i(start):true}
	var queue: Array[Vector2i] = [Vector2i(start)]
	var cursor := 0
	while cursor < queue.size():
		var p := queue[cursor]
		cursor += 1
		for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q := p + d
			if cells.has(q) and not cells[q].solid and not reached.has(q):
				reached[q] = true
				queue.append(q)
	var occupied: Dictionary = {}
	for a: Dictionary in anchors:
		occupied[a.p] = true
	for p: Vector2i in hostiles:
		occupied[p] = true
	var candidates: Array[Vector2i] = []
	for dy: int in range(-3,4):
		for dx: int in range(-3,4):
			var p := mid + Vector2i(dx,dy)
			if reached.has(p) and not occupied.has(p) and cells[p].object == "":
				candidates.append(p)
	# Spread stations across the chamber, then prefer the outer ring.
	candidates.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
		var aa := absi(a.x-mid.x) + absi(a.y-mid.y)
		var bb := absi(b.x-mid.x) + absi(b.y-mid.y)
		return aa > bb if aa != bb else (a.y < b.y if a.y != b.y else a.x < b.x))
	if s.floor_no == 2 and candidates.size() >= 3:
		# Left, middle and right refer to the room's horizontal layout.
		var ordered := candidates.duplicate()
		ordered.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
			return a.x < b.x if a.x != b.x else a.y < b.y)
		var left: Vector2i = ordered.front()
		var right: Vector2i = ordered.back()
		var middle := left
		var middle_distance := 1000000
		for candidate: Vector2i in ordered:
			if candidate == left or candidate == right:
				continue
			var distance := absi(candidate.x-mid.x)
			if distance < middle_distance:
				middle = candidate
				middle_distance = distance
		candidates.clear()
		candidates.append_array([left,middle,right])
	for i: int in mini(ids.size(),candidates.size()):
		anchors.append({"id":ids[i],"kind":"mine_station","p":candidates[i],"region":region,
			"name":names[i],"art":"workbench","station_number":i+1})

# Extra passages only open formerly solid space. Existing cells and anchors are
# never rewritten, so a character saved in an earlier layout remains safe.
# Selection uses a separate hash and does not advance the floor's RNG.
func _alcove(s: State, carved: Dictionary) -> void:
	var candidates: Array[Vector2i] = []
	for target: int in 9:
		if carved.has(target) or cells.has(_center(target)):
			continue
		for source: int in 9:
			if not carved.has(source):
				continue
			@warning_ignore("integer_division")
			var distance: int = absi(target % 3 - source % 3) + absi(target / 3 - source / 3)
			if distance == 1:
				candidates.append(Vector2i(target, source))
	if candidates.is_empty():
		return
	var roll := ("alcove/%d/%s/%d/%d/%d" % [s.seed_value, s.place, s.floor_no,
		s.cycle, int(s.flags.get("rift_tier", 1)) if s.place == "rift" else 0]).hash()
	var choice: Vector2i = candidates[posmod(roll, candidates.size())]
	var center := _center(choice.x)
	# Protect existing corridors if they graze the new chamber.
	for y: int in range(-2, 3):
		for x: int in range(-2, 3):
			var p := center + Vector2i(x, y)
			if not cells.has(p):
				_floor(p, false, "grass" if region == 1 else "stone")
	_connect([choice.y, choice.x])
	# A small resource pocket rewards exploration without adding a new claim
	# format. Existing gathering, depletion and inventory rules apply.
	_prop(center, "ore" if region in [0, 2, 4] else "mushroom", region in [0, 2, 4])
