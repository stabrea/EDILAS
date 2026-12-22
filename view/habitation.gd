extends RefCounted
## Read-only occupancy. These are views of the tavern/flag ledger, not
## independent NPC spawners. Serving, staffing and purchases remain with Social.

const State = preload("res://core/state.gd")
const Air = preload("res://view/air.gd")
const Grid = preload("res://view/grid.gd")
const Entry = Grid.Entry
const ROLES := {"wood":0, "ore":1, "carrot":2, "guard":3}
const POSTS := [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0), Vector2i(0,-1),
		Vector2i(1,1), Vector2i(-1,1), Vector2i(-1,-1), Vector2i(1,-1),
		Vector2i(0,2), Vector2i(2,0), Vector2i(-2,0), Vector2i(0,-2)]
const BANNERS := [Color("ab4251"), Color("ce8044"), Color("2f7777")]
const HEM := Color("fbd17a")
const SEATS := [Vector2i(-3,2), Vector2i(3,2), Vector2i(5,2)]
static var _supper: Texture2D

static func append_inn(s: State, grid: Grid, entries: Array[Grid.Entry]) -> void:
	var inn: Dictionary = s.social.get("inn", {})
	if inn.is_empty():
		return
	if s.cycle > 0 and s.chapter >= 3 and s.companion != "wanderer":
		var table := Vector2i(-5, 2)
		entries.append(Entry.new(Entry.Kind.NPC, grid.to_canvas(table) - Vector2(0, 4), table,
				"wanderer", s.region, {"moving":false}))
	if inn.table >= 0:
		# Each patron keeps the same physical place when service switches.
		var seats := SEATS
		var active_slot := clampi(int(inn.get("seat_slot",0)),0,seats.size()-1)
		var seat: Vector2i = seats[active_slot]
		entries.append(Entry.new(Entry.Kind.NPC, grid.to_canvas(seat) - Vector2(0,5), seat,
				"patron%d" % inn.table, s.region, {"moving":false}))
		for guest: Dictionary in inn.get("waiting",[]):
			var slot := clampi(int(guest.get("slot",0)),0,seats.size()-1)
			seat = seats[slot]
			entries.append(Entry.new(Entry.Kind.NPC, grid.to_canvas(seat) - Vector2(0,5), seat,
					"patron%d" % int(guest.patron), s.region, {"moving":false}))
	if inn.server in ["server", "cleaner"]:
		var post := Vector2i(-2 if inn.server == "server" else 2, -2)
		entries.append(Entry.new(Entry.Kind.NPC, grid.to_canvas(post), post, inn.server, s.region, {"moving":false}))

static func draw_diner(c: CanvasItem, e: Grid.Entry, reduced: bool) -> void:
	if _supper == null: _supper = load("res://actors/supper.png")
	var meal: Dictionary = e.data.dining
	var sip := str(meal.dish) in ["ale","tonic","ember_cordial"]
	var frame := 2 if reduced else floori(float(meal.age)*4.0)%8
	var row := int(meal.patron)*2+int(sip)
	c.draw_texture_rect_region(_supper,Rect2(e.foot-Vector2(24,44),Vector2(48,52)),Rect2(frame*48,row*52,48,52))

static func place_setting(c: CanvasItem, p: Vector2, dish: String, age: float, reduced: bool) -> void:
	var center := (p+Vector2(0,-13)).round()
	if dish in ["ale","tonic","ember_cordial"]:
		c.draw_rect(Rect2(center-Vector2(7,1),Vector2(14,3)),Color("#cea67a"))
		c.draw_rect(Rect2(center+Vector2(3,-5),Vector2(4,5)),Color("#85563f"))
		c.draw_line(center+Vector2(3,-5),center+Vector2(7,-5),Color("#eccc8b"))
	else:
		c.draw_rect(Rect2(center-Vector2(8,2),Vector2(16,4)),Color("#ddd6b7"))
		c.draw_rect(Rect2(center-Vector2(6,3),Vector2(12,4)),Color("#925331"))
		c.draw_rect(Rect2(center-Vector2(3,3),Vector2(4,2)),Color("#dbaf57"))
		c.draw_rect(Rect2(center+Vector2(2,-4),Vector2(2,2)),Color("#8dad60"))
		if not reduced:
			var steam := fmod(age*6,9)
			c.draw_line(center+Vector2(-3,-4-steam),center+Vector2(-1,-7-steam),Color("#faefd67a"),1)

static func append_camp(s: State, grid: Grid, entries: Array[Grid.Entry],
		cells: Dictionary[Vector2i, Grid.Entry]) -> void:
	var sites: Dictionary = s.social.get("sites", {})
	for p: Vector2i in sites:
		if not cells.has(p) or "flag" not in s.blocks.get(p, []):
			continue
		var site: Dictionary = sites[p]
		var next := 0
		var index := 0
		for worker: String in site.workers:
			var role: int = ROLES.get(site.workers[worker], index % 4)
			index += 1
			while next < POSTS.size():
				var cell: Vector2i = p + POSTS[next]
				next += 1
				if not cells.has(cell) or cells[cell].data.solid or not cells[cell].data.object.is_empty():
					continue
				if s.blocks.has(cell) and s.blocks[cell] != ["floor"]:
					continue
				entries.append(Entry.new(Entry.Kind.NPC, grid.to_canvas(cell), cell, "worker%d" % role,
						s.region, {"moving":false}))
				break

static func details(c: CanvasItem, s: State, id: String, base: Vector2) -> void:
	if id == "bar" and s.place == "tavern":
		var used := int(s.social.get("inn", {}).get("dirty", 0))
		for i in mini(used, 3):
			var center := base - Vector2(9, 11 + i * 2)
			c.draw_rect(Rect2(center, Vector2(10, 3)), Color("613e46"))
			c.draw_rect(Rect2(center - Vector2(1, 0), Vector2(12, 2)), Color("fff1ce"))
			c.draw_rect(Rect2(center + Vector2(3, 0), Vector2(3, 1)), Color("a64b1b"))
		return
	var projects: Dictionary = s.social.get("projects", {})
	var festival := ((s.day - 1) % 28 + 1) in [4, 12, 18, 26]
	match id:
		"tavern":
			if projects.has("inn") or festival:
				_garland(c, base + Vector2(7,-13), base + Vector2(74,-46), 7)
		"home":
			if projects.has("pantry") or festival:
				_garland(c, base + Vector2(7,-8), base + Vector2(74,-41), 7)
		"town":
			if festival:
				_garland(c, base + Vector2(-77,-47), base + Vector2(-7,-12), 7)
		"furnace":
			if projects.has("kiln"):
				c.draw_rect(Rect2(base - Vector2(12, 28), Vector2(24,2)), HEM)
				c.draw_rect(Rect2(base - Vector2(14, 24), Vector2(2,13)), HEM)

static func _garland(c: CanvasItem, a: Vector2, b: Vector2, count: int) -> void:
	var previous := a
	for i in range(1, count + 1):
		var u := float(i) / float(count)
		var end := (a.lerp(b, u) + Vector2(0, sin(u * PI) * 9)).round()
		c.draw_line(previous, end, HEM)
		var triangle := PackedVector2Array([previous, (previous + end) * 0.5 + Vector2(0,10), end])
		c.draw_colored_polygon(triangle, BANNERS[i % BANNERS.size()])
		c.draw_line(previous, triangle[1], HEM)
		previous = end

## Changes earned in the Deep Strata are permanent visual changes to Haven.
static func restoration(c: CanvasItem, s: State, id: String, base: Vector2, air: Air) -> void:
	var repaired: Dictionary = s.flags.get("depths", {}).get("restored", {})
	match id:
		"shop":
			if repaired.has(1) and s.mode == "field":
				for i in 3:
					_planter(c, base + Vector2(-19 + i * 13, 36 + i * 3), i)
		"furnace":
			if repaired.has(2) and s.mode == "field":
				# A copper hood over the older brickwork.
				var cap := base - Vector2(0, 27)
				var metal := PackedVector2Array([cap + Vector2(-17, 0), cap + Vector2(-9, -7),
						cap + Vector2(9,-7), cap + Vector2(17,0), cap + Vector2(0,5)])
				c.draw_colored_polygon(metal, Color("b4603f"))
				c.draw_polyline(metal, Color("542735"), 2)
				c.draw_line(cap + Vector2(-14,0), cap + Vector2(12,0), HEM, 1)
				for i: int in [-8,0,8]:
					c.draw_rect(Rect2(cap + Vector2(i,-4), Vector2(2,2)), HEM)
		"bar":
			if repaired.has(3) and s.place == "tavern":
				var pot := base + Vector2(10, -14)
				c.draw_circle(pot, 7, Color("251933"))
				c.draw_circle(pot, 5, Color("6a505e"))
				c.draw_rect(Rect2(pot - Vector2(8, 6), Vector2(16, 3)), Color("251933"))
				c.draw_rect(Rect2(pot - Vector2(6, 6), Vector2(12, 1)), Color("f69e53"))
				air.smoke(c, pot - Vector2(0, 6), true)
		"well":
			if repaired.has(4) and s.mode == "field":
				for x: int in [-14, 14]:
					var point := base + Vector2(x, -22)
					c.draw_rect(Rect2(point - Vector2(3, 5), Vector2(7, 11)), Color("281831"))
					c.draw_rect(Rect2(point - Vector2(2, 4), Vector2(5, 8)), Color("ff8792"))
					c.draw_rect(Rect2(point - Vector2(1, 3), Vector2(2, 6)), Color("ffefdc"))
					air.fire(c, point, Color("ff9e91"), 1.4)
		"altar":
			if repaired.has(5) and s.mode == "field":
				for x: int in [-18, 18]:
					var at := base + Vector2(x, -40 + roundf(sin(air.time * 1.2 + x) * 2.0))
					c.draw_colored_polygon(PackedVector2Array([at + Vector2(0,-7), at + Vector2(4,0),
							at + Vector2(0,7), at + Vector2(-4,0)]), Color("83ebe9"))
					c.draw_line(at - Vector2(1,5), at + Vector2(1,4), Color.WHITE)
					air.fire(c, at, Air.TIDE, 1.25)

static func _planter(c: CanvasItem, p: Vector2, index: int) -> void:
	c.draw_rect(Rect2(p - Vector2(6,3),Vector2(13,6)), Color("503135"))
	c.draw_rect(Rect2(p - Vector2(6,3),Vector2(13,1)), Color("dd924a"))
	for x: int in [-4,-1,2,4]:
		var h := 6 + posmod(index + x, 4)
		var tip := p + Vector2(x + 1, -h)
		c.draw_line(p + Vector2(x, -4), tip, Color("8bc06d"), 2)
		c.draw_rect(Rect2(tip,Vector2(2,2)), Color("ffe5c4") if x > 0 else Color("f4808a"))

const PENNANT := [Color("437651"), Color("5a4374"), Color("ad4536"), Color("207384"),
		Color("985438"), Color("473e82"), Color("318577")]

## Seven wall pennants, one for each region served. Pair a unique silhouette
## with each color so the earned symbols are readable in reduced color.
static func pennants(c: CanvasItem, s: State, grid: Grid) -> void:
	var earned: Dictionary = s.social.get("inn", {}).get("pennants", {})
	for i in 7:
		if not earned.has(i):
			continue
		var p := grid.to_canvas(Vector2(-8 if i < 4 else 8, i * 2 - 3 if i < 4 else (i-4)*2 - 2))
		var point := PackedVector2Array([p + Vector2(-9,-12), p + Vector2(9,-12), p + Vector2(9,7),
				p + Vector2(0,14), p + Vector2(-9,7), p + Vector2(-9,-12)])
		c.draw_colored_polygon(point.slice(0, 5), PENNANT[i])
		c.draw_polyline(point, Color("21182e"), 3.0)
		c.draw_polyline(point, HEM)
		c.draw_rect(Rect2(p - Vector2(12, 13), Vector2(24, 3)), Color("362333"))
		c.draw_rect(Rect2(p - Vector2(12, 12), Vector2(24, 1)), HEM)
		for side: int in [-1,1]:
			c.draw_rect(Rect2(p + Vector2(side*10 - 1,-13),Vector2(3,3)), HEM)
		var mark: Array = [
			["...#...",".#.#.#.",".#.#.#.","..###..","#..#..#",".#####.","...#..."],
			[".....##","...##.#","..##.##",".##.##.",".#.##..",".###...","#......"],
			["...#...","...##..",".#.###.",".#####.","###.###","#.###.#",".#####."],
			[".......","....##.","...#..#","..#.#..","##..#..","..##...",".#...##"],
			[".#...#.","##.#.##",".#####.","...#...",".#####.","##.#.##",".#...#."],
			["...#...","..#.#..",".#.....","#..#..#",".....#.","..#.#..","...#..."],
			[".#.#.#.","..###..",".#####.","#######",".#####.","..###..",".#.#.#."]
		][i]
		for y in 7:
			for x in 7:
				if mark[y][x] == "#":
					c.draw_rect(Rect2(p + Vector2(2*x-7,2*y-8), Vector2(2,2)), HEM)
