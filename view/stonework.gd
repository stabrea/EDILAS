extends RefCounted
## Friezes and inlaid floors sit entirely on the cached ground plane.
## Each kit has a distinct silhouette. None creates a false door or chest.

const Grid = preload("res://view/grid.gd")
const INK := Color("1b142e")
const JOINT := Color("45313b")
const WOOD := Color("834e39")
const OAK := Color("c88e59")
const BRASS := Color("ddaa63")
const NAIL := Color("cec5a7")
const IRON := Color("817886")
const GLOW := Color("ffda84")

static func detail(c: CanvasItem, cells: Dictionary[Vector2i, Grid.Entry], t: Grid.Entry) -> void:
	if t.id == "wall":
		if not _open(cells, t.cell + Vector2i.DOWN):
			return
		var phase := posmod(t.cell.x, 4)
		match t.region:
			0: _trestles(c, t.foot, phase)
			1: _rhizomes(c, t.foot, t.variant)
			2: _foundry(c, t.foot, phase)
			3: _shells(c, t.foot, phase)
			4: _bones(c, t.foot, phase)
			5: _stars(c, t.foot, t.variant)
			6: _ivory(c, t.foot, phase)
	elif t.id == "road" and t.region == 0:
		if _center(cells, t.cell, Vector2i.DOWN):
			_track(c, t.foot, Vector2.RIGHT, Vector2.DOWN)
		elif _center(cells, t.cell, Vector2i.RIGHT):
			_track(c, t.foot, Vector2.DOWN, Vector2.RIGHT)

static func _open(cells: Dictionary[Vector2i, Grid.Entry], p: Vector2i) -> bool:
	return cells.has(p) and cells[p].id != "wall"

static func _center(cells: Dictionary[Vector2i, Grid.Entry], p: Vector2i, axis: Vector2i) -> bool:
	# A track lies on the centerline of a three-cell passage. Testing both
	# banks keeps perpendicular half-rails from appearing beside a corridor.
	for d: Vector2i in [axis, -axis]:
		if not cells.has(p+d) or cells[p+d].id != "road" or _open(cells, p+d*2):
			return false
	return true

static func _trestles(c: CanvasItem, p: Vector2, phase: int) -> void:
	c.draw_rect(Rect2(p - Vector2(16, 14), Vector2(32, 7)), INK)
	c.draw_rect(Rect2(p - Vector2(16, 13), Vector2(32, 4)), WOOD)
	c.draw_line(p - Vector2(16, 12), p + Vector2(16, -12), OAK)
	if phase in [0, 3]:
		var x := -12 if phase == 0 else 12
		var near := p + Vector2(x, -10)
		var foot := p + Vector2(x, 12)
		var brace := near + Vector2(-x, 0)
		c.draw_line(foot, brace, JOINT, 6)
		c.draw_line(foot, brace, OAK, 2)
		c.draw_line(near, foot, INK, 9)
		c.draw_line(near, foot, WOOD, 6)
		c.draw_line(near - Vector2(2, 0), foot - Vector2(2, 0), OAK)
		c.draw_rect(Rect2(foot - Vector2(5, 3), Vector2(10, 6)), JOINT)
		c.draw_rect(Rect2(foot - Vector2(4, 3), Vector2(8, 1)), IRON)
		c.draw_rect(Rect2(near - Vector2(1, 0), Vector2(2, 2)), NAIL)
	elif phase == 1:
		_chain(c, p - Vector2(0, 10), 2)
		c.draw_rect(Rect2(p - Vector2(5, 1), Vector2(10, 12)), INK)
		c.draw_rect(Rect2(p - Vector2(4, 0), Vector2(8, 9)), OAK)
		c.draw_rect(Rect2(p + Vector2(-3, 2), Vector2(6, 6)), GLOW)
		c.draw_rect(Rect2(p + Vector2(-1, 2), Vector2(2, 5)), Color("fff7cc"))

static func _track(c: CanvasItem, p: Vector2, along: Vector2, across: Vector2) -> void:
	for i: int in [-11, 0, 11]:
		var middle := p + along * i
		c.draw_line(middle - across * 12, middle + across * 12, INK, 6)
		c.draw_line(middle - across * 11, middle + across * 11, WOOD, 4)
		c.draw_line(middle - across * 11 - along, middle + across * 11 - along, OAK)
	for i: int in [-7, 7]:
		var mid := p + across * i
		c.draw_line(mid - along * 16, mid + along * 16, INK, 4)
		c.draw_line(mid - along * 16, mid + along * 16, IRON, 2)
		for j: int in [-11, 11]:
			c.draw_rect(Rect2(mid + along * j - Vector2.ONE, Vector2(2, 2)), NAIL)

static func _chain(c: CanvasItem, p: Vector2, links: int) -> void:
	for i in links:
		var center := p + Vector2(0, i * 5)
		var wide := 2 if i % 2 else 1
		c.draw_rect(Rect2(center + Vector2(-wide - 1, -2), Vector2(wide * 2 + 3, 8)), INK)
		c.draw_rect(Rect2(center + Vector2(-wide, -1), Vector2(wide * 2 + 1, 6)), IRON, false, 1)
		c.draw_rect(Rect2(center - Vector2(wide, 0), Vector2(1, 2)), NAIL)

static func _rhizomes(c: CanvasItem, p: Vector2, k: int) -> void:
	for i in 3:
		var code := k >> (i * 5)
		var amount := 6 + (code & 15)
		var swing := 1 if code & 16 else -1
		var a := p + Vector2(i * 11 - 12 + posmod(code, 3), -13)
		var b := a + Vector2(2 * swing, 5)
		var y := int(amount * 0.6)
		var end := a + Vector2(-swing, amount + 4)
		var path := PackedVector2Array([a, b, b + Vector2(-swing * 3, y), end])
		c.draw_polyline(path, INK, 4)
		c.draw_polyline(path, Color("567346"), 2)
		for j in range(0, amount, 5):
			var side := swing if j % 2 == 0 else -swing
			var tip := b + Vector2(side, j)
			c.draw_line(tip, tip + Vector2(4*side,-2), Color("1f342d"), 4)
			c.draw_line(tip, tip + Vector2(4*side,-2), Color("77984c"), 2)
			c.draw_rect(Rect2(tip + Vector2(3*side,-3), Vector2(2, 1)), Color("add465"))
		if amount > 15:
			c.draw_rect(Rect2(end - Vector2(2, 0), Vector2(5, 3)), Color("a3c453"))
			c.draw_rect(Rect2(end - Vector2(1, 0), Vector2(2, 4)), Color("eeffbe"))

static func _foundry(c: CanvasItem, p: Vector2, phase: int) -> void:
	c.draw_rect(Rect2(p - Vector2(16, 9), Vector2(32, 5)), Color("672d3d"))
	c.draw_rect(Rect2(p - Vector2(16, 8), Vector2(32, 2)), Color("ff8440"))
	for i in range(-12, 16, 8):
		c.draw_rect(Rect2(p + Vector2(i,-11), Vector2(4, 10)), INK)
		c.draw_rect(Rect2(p + Vector2(i,-11), Vector2(1, 9)), BRASS)
	if phase == 1:
		_chain(c, p + Vector2(-4, -10), 5)
	elif phase == 2:
		_chain(c, p + Vector2(9, -13), 3)

static func _shells(c: CanvasItem, p: Vector2, phase: int) -> void:
	for j in 2:
		var a := p + Vector2(-16, 7 + j * 4)
		c.draw_line(a, a + Vector2(32,0), Color("41a5ae9f"), 2)
	if phase == 1:
		return
	var base := p + Vector2(0, 5)
	for i in range(-3, 4):
		var tip := base + Vector2(i * 4, -17 + absi(i) * 3)
		c.draw_line(base, tip, INK, 5)
		c.draw_line(base, tip, Color("d0929a"), 2)
		c.draw_rect(Rect2(tip - Vector2.ONE, Vector2(2, 3)), Color("ffe0c6"))
	c.draw_rect(Rect2(base - Vector2(4, 0), Vector2(8, 3)), Color("6eaaad"))

static func _bones(c: CanvasItem, p: Vector2, phase: int) -> void:
	var a := p + Vector2(-16, -9)
	c.draw_line(a, a + Vector2(32,0), INK, 6)
	c.draw_line(a, a + Vector2(32,0), OAK, 3)
	for i in 4:
		var top := a + Vector2(3 + i * 8, 0)
		var tip := top + Vector2(3, 20 - absi(phase * 4 + i - 7) * 2)
		var rib := PackedVector2Array([top, top + Vector2(-2, 6), tip])
		c.draw_polyline(rib, JOINT, 5)
		c.draw_polyline(rib, Color("d4ad75"), 3)
		c.draw_line(top, top + Vector2(-2,6), Color("ffebc8"))

static func _stars(c: CanvasItem, p: Vector2, k: int) -> void:
	var path := PackedVector2Array([p - Vector2(16,0)])
	for i in 3:
		path.append(p + Vector2(i * 10 - 10, ((k >> (i*4)) & 15) - 8))
	path.append(p + Vector2(16,0))
	c.draw_polyline(path, Color("5c488a"))
	for i in range(1, 4):
		c.draw_rect(Rect2(path[i] - Vector2(2,2), Vector2(5,5)), Color("6738a9"))
		c.draw_rect(Rect2(path[i] - Vector2(0,2), Vector2(1,5)), Color("e9bcff"))
		c.draw_rect(Rect2(path[i] - Vector2(2,0), Vector2(5,1)), Color("e9bcff"))

static func _ivory(c: CanvasItem, p: Vector2, phase: int) -> void:
	var side := 1 if phase % 2 == 0 else -1
	var path := PackedVector2Array([p + Vector2(-16*side,13), p + Vector2(-16*side,1),
			p + Vector2(-12*side,-6), p + Vector2(-3*side,-12), p + Vector2(16*side,-12)])
	c.draw_polyline(path, INK, 8)
	c.draw_polyline(path, BRASS, 6)
	c.draw_polyline(path, Color("fff0cf"), 3)
	c.draw_rect(Rect2(p + Vector2(-14 * side - 2,0),Vector2(4,16)), BRASS)
