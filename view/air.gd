extends RefCounted
## The light clock and particles are visual functions of the saved game clock.
## No RNG stream, tween or real-time timer is attached to this view.

const State = preload("res://core/state.gd")
const Grid = preload("res://view/grid.gd")
const MOTES := [Color("ffe7a8"), Color("c8ffa2"), Color("ff8852"), Color("99f3ed"),
		Color("fff0bf"), Color("c290fc"), Color("fff0ab")]
const LANTERN := Color("ffb946")
const TIDE := Color("5ce6d9")
const HAZE := Color("bac1d9")

var sun := Color.WHITE
var night := 0.0
var time := 0.0
var quiet := false
var _eye := Vector2.ZERO
var _glow: ImageTexture
var _iris: ImageTexture

func _init() -> void:
	var halo := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var mask := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var r := Vector2((x - 47.5) / 47.5, (y - 47.5) / 47.5).length_squared()
			var fade := maxf(0.0, 1.0 - r)
			halo.set_pixel(x, y, Color(Color.WHITE, fade * fade * fade * fade))
			mask.set_pixel(x, y, Color(Color.WHITE, smoothstep(0.18, 1.88, r)))
	_glow = ImageTexture.create_from_image(halo)
	_iris = ImageTexture.create_from_image(mask)

func update(s: State, reduced: bool, eye: Vector2) -> void:
	_eye = eye
	quiet = reduced
	time = 0.0 if quiet else s.elapsed
	if s.mode == "shadow_field":
		night = 0.72
		sun = Color("c9b5e3")
	elif s.mode == "dungeon":
		night = 0.84
		sun = Color("b8c1eb") if s.place != "shadow" else Color("c49ff0")
	elif s.mode == "room":
		night = 0.6
		sun = Color("ffe9cd")
	else:
		var fall := absf(s.minute - 750.0)
		night = smoothstep(300.0, 460.0, fall)
		var gold := smoothstep(185.0, 330.0, fall)
		sun = Color.WHITE.lerp(Color("ffe0bf"), gold).lerp(Color("8097dc"), night)
		if s.weather in ["rain", "storm", "fog"]:
			sun *= Color("c4d9f6") if s.weather == "storm" else Color("deebfa")
		elif s.weather == "snow":
			sun *= Color("e1eeff")
		var shade := clampf(float(s.flags.get("corruption", 0.0)), 0.0, 1.0)
		sun = sun.lerp(Color("b58eda"), 0.28 * shade)

func glow(c: CanvasItem, p: Vector2, radius: Vector2, ink: Color) -> void:
	c.draw_texture_rect(_glow, Rect2((p - radius).round(), radius * 2), false, ink)

func shadow(c: CanvasItem, p: Vector2, radius: float) -> void:
	var shift := Vector2(radius * 0.18, radius * 0.06)
	glow(c, p + shift, Vector2(radius, radius * 0.52), Color("190d29a8"))

func water(c: CanvasItem, grid: Grid, cells: Array[Grid.Entry]) -> void:
	if quiet:
		return
	for tile: Grid.Entry in cells:
		var k := tile.variant
		if tile.id == "water" and k % 3 == 1 and grid.rect.has_point(tile.foot):
			var phase := fposmod(time*0.37+float(k%13)/13.0,1.0)
			var crest := (tile.foot-grid.eye+Vector2(phase*11-6,(k%7)-3)).round()
			var color := Color(TIDE,0.14+0.40*sin(PI*phase))
			c.draw_polyline(PackedVector2Array([crest+Vector2(-8,1),crest+Vector2(-3,-1),crest+Vector2(3,-1),crest+Vector2(7,0)]),color)
		if k % 4 != 0 or not grid.rect.has_point(tile.foot):
			continue
		var beat := sin(time * 2.1 + k % 51)
		if beat <= 0.0:
			continue
		var p := tile.foot - grid.eye + Vector2((k % 13) - 6, (k % 9) - 4)
		var tint := Color(TIDE if tile.id == "water" else MOTES[tile.region], 0.62 * beat)
		c.draw_rect(Rect2(p, Vector2(2 + roundf(beat * 6.0), 1)), tint)
		c.draw_rect(Rect2(p + Vector2(4, 2), Vector2(3, 1)), tint)

func fire(c: CanvasItem, p: Vector2, ink: Color, strength: float = 1.0, sparks: bool = false) -> void:
	var anchor := p + _eye
	var rhythm := 1.0 if quiet else 0.94 + 0.04 * sin(4.5 * time + anchor.x) + 0.02 * sin(7.0 * time + anchor.y)
	var light := strength * rhythm
	glow(c, p, Vector2(46, 42), Color(ink, (0.14 + night * 0.22) * light))
	glow(c, p, Vector2(14, 13), Color(ink.lightened(0.5), 0.34 * light))
	if not sparks or quiet:
		return
	for i in 3:
		var t := fposmod(time * 0.71 + i * 0.33, 1.0)
		var xy := p + Vector2(sin(t * 4.6 + i * 5.0) * 5.5 + t * 3.0, -t * 23)
		c.draw_rect(Rect2(xy.round(), Vector2.ONE), Color(ink.lightened(0.67), 1.0 - t))

func weather(c: CanvasItem, s: State, grid: Grid) -> void:
	var field := s.mode == "field"
	var shadow_field := s.mode == "shadow_field"
	var size := grid.size
	var vein := clampf(float(s.flags.get("corruption", 0.0)), 0.0, 1.0)
	var shade := Color("130f2a").lerp(Color("4e1d53"), vein * 0.48)
	shade.a = (0.24 + 0.26 * night) if field else 0.50 if shadow_field else 0.7 if s.mode == "dungeon" else 0.45
	c.draw_texture_rect(_iris, Rect2(Vector2.ZERO, size), false, shade)
	if field and s.weather in ["storm", "fog"]:
		var high := s.weather == "fog"
		for i in 7:
			var x := fposmod(i * 243.0 + time * 15.0 - grid.eye.x * 0.19, size.x * 1.7) - size.x * 0.35
			var y := fposmod(i * 83.0 - grid.eye.y * 0.17, size.y + 38) - 19
			glow(c, Vector2(x, y), Vector2(size.x * 0.61, size.y * 0.36),
					Color(HAZE, 0.205 if high else 0.076))
	if quiet:
		return
	if field and s.weather in ["rain", "storm"]:
		_rain(c, s.weather == "storm", grid)
		return
	if field and s.region == 0 and night < 0.25 and s.weather == "clear":
		var pass_time := fposmod(time+2.0,32.0)
		if pass_time < 6.0:
			for bird in 2:
				var perch := Vector2(lerpf(-30,size.x+32,pass_time/6.0)-bird*16, size.y*.22+bird*7+sin(pass_time*2)*3)
				var wing := roundf(3*sin(pass_time*12+bird))
				c.draw_polyline(PackedVector2Array([perch+Vector2(-5,wing),perch+Vector2(-2,-1),perch,perch+Vector2(3,-1),perch+Vector2(5,wing)]),Color("#342e3b"),1.5)
	var snow := field and s.weather == "snow"
	var count := 72 if snow else 24 if field or shadow_field else 11
	var shade_ink: Color = Color("d9b5ff") if shadow_field else MOTES[s.region] if s.mode != "room" else MOTES[0]
	if snow:
		shade_ink = Color("e7fbff")
	var flow := 28.0 if snow else -10.0 if s.region in [2, 3, 5] else 6.0
	for i in count:
		var u := time * (0.8 + (i % 6) * 0.12)
		var depth := 0.74 + (i % 5) * 0.11
		var x := i * 719.0 + 21.0 + u * 6.0 + sin(i + u * 0.77) * 11.0
		var y := i * 193.0 + u * flow + cos(i * 31.0 + u) * 6.0
		var p := _wrap(Vector2(x, y) - grid.eye * depth, size)
		var alpha := 0.28 + 0.4 * sin(i * 21.0 + u * 1.2)
		if alpha > 0.0:
			var wide := 2 if i % 5 == 0 else 1
			if not snow and night > 0.5 and i % 3 == 0:
				glow(c, p, Vector2(7, 7), Color(shade_ink, alpha * 0.44))
			c.draw_rect(Rect2(p, Vector2(wide, 1)), Color(shade_ink, alpha))

func _rain(c: CanvasItem, hard: bool, grid: Grid) -> void:
	var speed := 215.0 if hard else 155.0
	for i in (124 if hard else 74):
		var speed_scale := 0.7 + float(i % 6) * 0.08
		var drift := Vector2(-0.28 if hard else -0.22, 1.0)
		var p := Vector2(i * 143 + 17, i * 81 - 63) + drift * time * speed * speed_scale
		p = _wrap(p - grid.eye * speed_scale, grid.size)
		var arc := p + drift * (10.0 if hard else 7.0) * speed_scale
		c.draw_line(p, arc.round(), Color(HAZE, 0.37 if hard else 0.25))

func _wrap(q: Vector2, size: Vector2) -> Vector2:
	return Vector2(fposmod(q.x, size.x), fposmod(q.y, size.y)).round()

## Roofs, chimney stacks and pane anchors are read from the geometry of
## art/atelier/structures.mjs. Keep drift bounded near the roof silhouette.
func house(c: CanvasItem, p: Vector2, id: String, blessed: bool) -> void:
	var inn := id == "tavern"
	var strength := 0.52 + 0.76 * night + (0.22 if blessed else 0.0)
	fire(c, p + Vector2(-59, -5), LANTERN, strength)
	if inn:
		fire(c, p + Vector2(7, 19), LANTERN, strength)
	if night > 0.1:
		var windows: Array[Vector2] = [Vector2(-13,15), Vector2(-67,-12)]
		if id != "shop":
			windows.append_array([Vector2(13,15), Vector2(67,-12)])
		for offset in windows:
			glow(c, p + offset, Vector2(22, 21), Color(LANTERN, night * 0.41))
			glow(c, p + offset, Vector2(9, 11), Color("fff0b6", night * 0.52))
	if id != "shop":
		smoke(c, p + (Vector2(17, -81) if inn else Vector2(-31, -95)), inn)

func smoke(c: CanvasItem, p: Vector2, hot: bool) -> void:
	if quiet:
		return
	for i in 6:
		var t := fposmod(time * 0.28 + float(i) / 6.0, 1.0)
		var center := p + Vector2(t * (12.0 + 7.0 * sin(time * 0.64 + i)), -t * 39.0)
		var width := 9.0 + 19.0 * t
		glow(c, center, Vector2(width, width * 0.87), Color("e2d4d4",
				(1.0 - t) * (0.30 if hot else 0.18)))

## Faint leaves and lights mark the same radius that the ward protects.
func wards(c: CanvasItem, s: State, grid: Grid) -> void:
	var circles: Dictionary = s.flags.get("eco", {}).get("wards", {})
	for p: Vector2i in circles:
		if int(circles[p]) <= s.day or not grid.rect.grow(244).has_point(grid.raw(p)):
			continue
		var base := grid.to_canvas(p)
		glow(c, base, Vector2(228, 114), Color(TIDE, 0.13))
		for i in 26:
			var angle := i * TAU / 26.0
			var point := (base + grid.raw(Vector2.from_angle(angle) * 5.0)).round()
			var light := 0.45 + 0.28 * sin(time * 1.5 + angle * 4.0)
			c.draw_rect(Rect2(point, Vector2(3, 1)), Color(TIDE, light))
			if i % 2 == 0:
				c.draw_rect(Rect2(point + Vector2.ONE, Vector2(1, 2)), Color(TIDE, light))
		c.draw_line(base, base - Vector2(1,7), TIDE, 2)
		c.draw_rect(Rect2(base - Vector2(6,9), Vector2(5,3)), TIDE)
		c.draw_rect(Rect2(base + Vector2(1,-6), Vector2(5,3)), Color("bfffd8"))
