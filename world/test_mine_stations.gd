extends SceneTree
const State = preload("res://core/state.gd")
const Rooms = preload("res://world/rooms.gd")
var failures := 0
var checks := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL mine station ",label)
func _initialize() -> void:
	for seed_value: int in range(100):
		for floor_no: int in [2,3]:
			var s := State.new()
			s.mode = "dungeon"
			s.place = "dungeon0"
			s.region = 0
			s.floor_no = floor_no
			s.seed_value = seed_value
			s.flags.mine_ruleset = 1
			var r := Rooms.new(s)
			var expected := 3 if floor_no == 2 else 6
			var sites: Array = r.anchors.filter(func(a: Dictionary) -> bool: return a.kind == "mine_station")
			check(sites.size() == expected,"station count")
			if floor_no == 2 and sites.size() == 3:
				check(sites[0].p.x < sites[1].p.x and sites[1].p.x < sites[2].p.x,"valve names match horizontal placement")
			var seen: Dictionary = {}
			var frontier: Array[Vector2i] = [Vector2i(r.start)]
			seen[frontier[0]] = true
			var i := 0
			while i < frontier.size():
				var cell := frontier[i]
				i += 1
				for delta: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var q := cell + delta
					if not seen.has(q) and r.cells.has(q) and not r.cells[q].solid:
						seen[q] = true
						frontier.append(q)
			for site: Dictionary in sites:
				check(r.cells.has(site.p) and not r.cells[site.p].solid and seen.has(site.p),"station reachable")
				check(site.p not in r.hostiles,"no hostile exact overlap")
				check(r.anchors.filter(func(a: Dictionary) -> bool: return a.p == site.p).size() == 1,"no anchor overlap")
			s.flags.erase("mine_ruleset")
			var legacy := Rooms.new(s)
			check(legacy.anchors.all(func(a: Dictionary) -> bool: return a.kind != "mine_station"),"legacy no station")
			check(legacy.cells == r.cells and legacy.hostiles == r.hostiles,"geometry and spawns unchanged")
	print("MINE STATIONS ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
