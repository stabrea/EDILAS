extends RefCounted
## Fine-line symbols and decorative soundings. Only the surveyed layer carries geography.
const Chart = preload("res://cartography/chart.gd")
const PALE := Color("f6edce")
const AZURE := Color("85c6e5")
const ROSE := Color("ffae92")
const SEA := Color("112a3b")
const LINE := Color("224052")

static var _paper_bounds := Rect2()
static var _paper_lines: Array[PackedVector2Array] = []
static var _paper_points := PackedVector2Array()

static func background(c: CanvasItem, bounds: Rect2) -> void:
	c.draw_rect(bounds, Chart.INK)
	# Godot redraws hidden controls when shown. Reuse the static geometry rather
	# than recomputing thousands of trigonometric samples on each opening.
	if bounds != _paper_bounds or _paper_lines.is_empty():
		_paper_bounds = bounds
		_paper_lines.clear()
		_paper_points.clear()
		for y: int in range(-40, int(bounds.end.y) + 40, 12):
			var points := PackedVector2Array()
			for x: int in range(0, int(bounds.end.x) + 16, 12):
				var drift := 20.0 * sin(x * 0.009 + y * 0.013) + 9.0 * cos(x * 0.019 - y * 0.006)
				points.append(Vector2(x, y + drift))
			_paper_lines.append(points)
		for n: int in 190:
			_paper_points.append(Vector2((n * 103 + n * n * 11) % int(bounds.size.x), (n * 23 + n * n * 37) % int(bounds.size.y)))
	for points: PackedVector2Array in _paper_lines:
		c.draw_polyline(points, Color(0.18, 0.33, 0.42, 0.24), 1.0, true)
	for n: int in 190:
		var p := _paper_points[n]
		if n % 14 == 0:
			c.draw_line(p - Vector2.UP * 3, p + Vector2.UP * 3, Color("476170"))
			c.draw_line(p - Vector2.RIGHT * 3, p + Vector2.RIGHT * 3, Color("476170"))
		else:
			c.draw_circle(p, 0.9, Color("284453"))
	for edge: int in range(0, int(bounds.end.x), 24):
		var h := 12 if edge % 120 == 0 else 5
		c.draw_line(Vector2(edge, 0), Vector2(edge, h), Color("846d50"))

static func compass(c: CanvasItem, p: Vector2, radius: float) -> void:
	c.draw_circle(p, radius, Color("0c1927e6"))
	c.draw_circle(p, radius, Color("9b8259"), false, 1.0, true)
	c.draw_circle(p, radius * 0.68, Color("406070"), false, 1.0, true)
	for i: int in 32:
		var d := Vector2.UP.rotated(TAU * i / 32.0)
		var major := i % 4 == 0
		c.draw_line(p + radius * 0.97 * d, p + radius * (0.81 if major else 0.92) * d, Chart.GOLD if major else Color("50667a"))
	for i: int in 8:
		var ray := Vector2.UP.rotated(i * TAU / 8.0)
		var w := ray.orthogonal() * radius / 7.0
		var tip := p + ray * radius * (0.76 if i % 2 == 0 else 0.49)
		if i % 2:
			w *= 0.47
		c.draw_colored_polygon(PackedVector2Array([tip, p + w, p]), ROSE if i == 0 else Chart.GOLD)
		c.draw_colored_polygon(PackedVector2Array([tip, p - w, p]), Color("93523f") if i == 0 else Color("705d44"))
	c.draw_circle(p, 3.0, Chart.INK)
	c.draw_circle(p, 1.5, PALE)

static func family(kind: String) -> String:
	match kind:
		"town", "flag": return "Towns"
		"npc": return "People"
		"room", "workbench", "furnace", "campfire", "well", "brew", "bed", "stove", "chest", "hearth", "market", "bar": return "Hearth"
		"dungeon", "rift", "shadow", "gate", "stairs", "exit": return "Passages"
		_: return "Relics"

static func color(kind: String) -> Color:
	match family(kind):
		"Towns": return Chart.MINT
		"People": return AZURE
		"Hearth": return Chart.GOLD
		"Passages": return ROSE
		_: return Color("d5baf1")

static func marker(c: CanvasItem, pos: Vector2, kind: String, radius: float, selected: bool, objective: bool, pinned: bool, rumor: bool) -> void:
	var ink := color(kind)
	var r := radius
	c.draw_circle(pos + Vector2(0, 2), r + 2.0, Color(0, 0, 0, 0.35))
	c.draw_circle(pos, r, Chart.INK)
	if rumor:
		for i: int in 5:
			c.draw_arc(pos, r, i * TAU / 5.0, (i + 0.6) * TAU / 5.0, 10, ink, 2.0, true)
	else:
		c.draw_circle(pos, r, ink, false, 1.5, true)
	if selected or objective:
		var col := Chart.GOLD if objective else PALE
		for i: int in 4:
			var axis := Vector2.RIGHT.rotated(i * PI * 0.5)
			var cap := pos + axis * (r + 7)
			var left := pos + axis * (r + 1.5) + axis.orthogonal() * 5
			var right := left - axis.orthogonal() * 10
			c.draw_polyline(PackedVector2Array([left, cap, right]), Chart.INK, 5.0, true)
			c.draw_polyline(PackedVector2Array([left, cap, right]), col, 2.0, true)
	if pinned:
		var p := pos - Vector2(0, r)
		c.draw_line(p, p + Vector2(0, -15), PALE, 2.0)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -15), p + Vector2(13, -11), p + Vector2(0, -7)]), ROSE)
	_glyph(c, pos, kind, r / 14.0, ink)

static func _glyph(c: CanvasItem, p: Vector2, kind: String, scale: float, col: Color) -> void:
	c.draw_set_transform(p, 0.0, Vector2.ONE * scale)
	match kind:
		"town":
			_stroke(c, [-7,7, -7,-6, -4,-6, -4,-3, -1,-3, -1,-6, 1,-6, 1,-3, 4,-3, 4,-6, 7,-6, 7,7], col)
			_stroke(c, [-2,7, -2,2, 0,1, 2,2, 2,7], col)
		"room", "bed":
			_stroke(c, [-8,0, 0,-7, 8,0], col)
			_stroke(c, [-5,0, -5,6, 5,6, 5,0], col)
			_stroke(c, [0,2, 0,6], col)
		"npc":
			c.draw_circle(Vector2(0, -4), 3, col)
			_stroke(c, [-6,6, -4,2, 0,1, 4,2, 6,6], col)
		"dungeon", "rift", "shadow":
			_stroke(c, [-8,5, -5,-4, 0,-7, 5,-4, 8,5, 4,5, 2,0, -2,0, -4,5, -8,5], col)
		"gate":
			_stroke(c, [-7,-7, 6,6], col)
			_stroke(c, [7,-7, -6,6], col)
			_stroke(c, [-6,1, -1,6], col)
			_stroke(c, [6,1, 1,6], col)
		"stairs":
			_stroke(c, [-7,5, -3,5, -3,1, 1,1, 1,-3, 5,-3, 5,-7], col)
		"exit":
			_stroke(c, [-6,1, 0,-5, 6,1], col)
			_stroke(c, [0,-4, 0,7], col)
		"furnace", "campfire", "hearth", "stove":
			_stroke(c, [-2,7, -6,3, -5,-3, -3,-1, 0,-8, 6,1, 5,5, 2,7, 0,3, -2,7], col)
		"workbench", "brew", "bar", "market":
			_stroke(c, [-7,6, 4,-6], col)
			_stroke(c, [-1,-7, 7,1], col)
		"well":
			_stroke(c, [0,-8, 5,1, 4,5, 0,7, -4,5, -5,1, 0,-8], col)
		"ledger":
			_stroke(c, [-5,6,-5,-7,5,-7,5,6,-5,6], col)
			_stroke(c, [-2,-3,3,-3], col)
			_stroke(c, [-2,1,3,1], col)
		"landmark":
			_stroke(c, [-9,5,-3,-6,0,0,4,-4,9,5,-9,5], col)
			c.draw_circle(Vector2(5,-7),1.7,col)
		"flag":
			_stroke(c, [-4,7, -4,-7, 7,-3, -4,0], col)
		"treasure", "chest":
			_stroke(c, [-7,-5, 7,-5, 7,5, -7,5, -7,-5], col)
			_stroke(c, [-7,-1, 7,-1], col)
			_stroke(c, [0,-2, 0,2], col)
		_:
			_stroke(c, [0,-8, 6,0, 0,8, -6,0, 0,-8], col)
			c.draw_circle(Vector2.ZERO, 1.8, col)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func _stroke(c: CanvasItem, points: Array, col: Color) -> void:
	var poly := PackedVector2Array()
	for i: int in range(0, points.size(), 2):
		poly.append(Vector2(points[i], points[i + 1]))
	c.draw_polyline(poly, col, 2.0, true)

static func pilgrim(c: CanvasItem, p: Vector2, d: Vector2) -> void:
	var u := d.normalized() if d.length_squared() > 0.0 else Vector2.UP
	var v := u.orthogonal()
	c.draw_circle(p, 15.0, Chart.INK)
	c.draw_circle(p, 15.0, Color.WHITE, false, 1.25, true)
	var head := p + u * 19.0
	c.draw_colored_polygon(PackedVector2Array([head, p - u * 9 + v * 8, p - u * 5, p - u * 9 - v * 8]), Color.WHITE)
	c.draw_colored_polygon(PackedVector2Array([head, p - u * 5, p - u * 9 - v * 8]), Chart.MINT)
