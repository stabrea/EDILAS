extends SceneTree
## Compatibility checks compare the original generator path with the additive
## pocket enabled. No file saves or global random state are used.
const State = preload("res://core/state.gd")
const Rooms = preload("res://world/rooms.gd")
const DIR := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
var checks := 0
var failures := 0
var pockets := 0
var no_space := 0
var regions: Dictionary = {}

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20:
			printerr(message)

func _initialize() -> void:
	var s := State.new()
	s.mode = "dungeon"
	for seed: int in 100:
		s.seed_value = seed * 4903 - 51597
		for region: int in 7:
			s.region = region
			for floor_no: int in range(1, 5):
				s.floor_no = floor_no
				s.place = ["dungeon1", "dungeon2", "dungeon3", "dungeon4", "dungeon5", "shadow", "rift"][region]
				s.flags.rift_tier = 1 + (seed * 17 + floor_no) % 201
				_verify(s)
	# The first five Old Mines floors, including the hidden chamber, are unchanged.
	s.place = "dungeon0"
	s.region = 0
	for floor_no: int in range(1, 6):
		s.floor_no = floor_no
		s.flags.ritual = true
		var old := Rooms.new(s, false)
		var now := Rooms.new(s)
		check(old.cells == now.cells and old.anchors == now.anchors and old.hostiles == now.hostiles, "opening mine changed")
	print("ALCOVES layouts=2800 pockets=", pockets, " full=", no_space,
		" regions=", regions.size(), " checks=", checks, " failures=", failures)
	quit(int(failures > 0))

func _verify(s: State) -> void:
	var old := Rooms.new(s, false)
	var now := Rooms.new(s)
	var again := Rooms.new(s)
	var where := "%s seed=%d floor=%d tier=%d" % [s.place, s.seed_value, s.floor_no, s.flags.rift_tier]
	check(old.anchors == now.anchors and old.hostiles == now.hostiles and old.start == now.start, "moved anchors or spawns " + where)
	check(now.cells == again.cells, "nondeterministic " + where)
	for p: Vector2i in old.cells:
		check(now.cells.has(p) and old.cells[p] == now.cells[p], "existing cell changed %s %s" % [p, where])
	var new_resources: Array[Vector2i] = []
	for p: Vector2i in now.cells:
		if not old.cells.has(p) and now.cells[p].object in ["ore", "mushroom"]:
			new_resources.append(p)
	check(new_resources.size() <= 1, "too many pocket resources " + where)
	if new_resources.is_empty():
		no_space += 1
		return
	pockets += 1
	regions[s.region] = true
	var seen := {Vector2i(now.start): true}
	var queue: Array[Vector2i] = [Vector2i(now.start)]
	var k := 0
	while k < queue.size():
		var at := queue[k]
		k += 1
		for dir: Vector2i in DIR:
			var p := at + dir
			if not seen.has(p) and now.cells.has(p) and not now.cells[p].solid:
				seen[p] = true
				queue.append(p)
	var reachable := false
	for dir: Vector2i in DIR:
		if seen.has(new_resources[0] + dir):
			reachable = true
	check(reachable, "unreachable pocket " + where)
