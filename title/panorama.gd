extends Node2D
## The Last Chimney. An illustrated view of Haven, drawn in local pixel coordinates.
## The title controls live on the parent UI layer. This node never receives input.

const VIEW: Texture2D = preload("res://title/haven.png")
const WIND: Texture2D = preload("res://title/wind.png")
const ART_SIZE := Vector2(896, 512)
const DESIGN_SIZE := Vector2(640, 360)
const BLEED := (ART_SIZE - DESIGN_SIZE) * 0.5
# Keep the authored coordinates of the moving details. A wider crop reveals
# enough forest for the title and leaves the scarf clear of the menu.
const FRAME_SIZE := DESIGN_SIZE * (ART_SIZE.x / (1.28 * DESIGN_SIZE.x))
const ECLIPSE := Vector2(483, 84)
const EMBER := Color("#ffb959")
const CREAM := Color("#fff0b7")
const MOTH_HOMES: Array[Vector2] = [Vector2(390, 186), Vector2(301, 249), Vector2(435, 295)]
const MILL := Rect2(511, 180, 64, 64)
const SCARF := Rect2(254, 184, 96, 54)
const CELL_SIZE := Vector2(160, 64)
const CELS: int = 24
const PANORAMA_FPS := 30
const MILL_FPS := 10
const SCARF_FPS := 15

var reduced: bool = false:
	set(value):
		if value == reduced:
			return
		reduced = value
		_sync_motion()

var _elapsed: float = 0.0
var _last_frame: int = -1
var _glow := GradientTexture2D.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glow.width = 32
	_glow.height = 32
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(0.5, 0)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	_glow.gradient = gradient
	get_viewport().size_changed.connect(queue_redraw)
	visibility_changed.connect(_sync_motion)
	_sync_motion()


func _sync_motion() -> void:
	set_process(is_visible_in_tree() and not reduced)
	queue_redraw()


func _process(delta: float) -> void:
	if reduced or not is_visible_in_tree():
		return
	_elapsed += minf(delta, 0.1)
	var frame: int = floori(_elapsed * PANORAMA_FPS)
	if frame != _last_frame:
		_last_frame = frame
		queue_redraw()


static func fit(viewport_size: Vector2) -> Transform2D:
	# Keep the full composition when possible. Reveal additional painted forest and
	# sky on expanded displays before cropping into the cinematic safe area.
	var cover: float = maxf((viewport_size.x + 2.0) / ART_SIZE.x, (viewport_size.y + 2.0) / ART_SIZE.y)
	var zoom: float = maxf(cover, minf(viewport_size.x / FRAME_SIZE.x, viewport_size.y / FRAME_SIZE.y))
	var origin: Vector2 = ((viewport_size - DESIGN_SIZE * zoom) * 0.5).round()
	return Transform2D(0, Vector2.ONE * zoom, 0, origin)


func _draw() -> void:
	draw_set_transform_matrix(fit(get_viewport_rect().size))
	draw_texture(VIEW, -BLEED)
	if reduced:
		return
	var t: float = _elapsed
	draw_texture_rect_region(WIND, MILL, wind_region(MILL))
	draw_texture_rect_region(WIND, SCARF, wind_region(SCARF))
	_sky(t)
	_sparks(t)
	for i in MOTH_HOMES.size():
		_moth(MOTH_HOMES[i], t + i * 4.19)


func wind_region(target: Rect2) -> Rect2:
	# One cel holds both paintings. Advance the heavier sails once every
	# three panorama frames and the cloth every two, avoiding uneven steps.
	var speed := MILL_FPS if target == MILL else SCARF_FPS
	var idx := 0 if reduced else floori(_elapsed * speed) % CELS
	var origin := Vector2(idx % 4, floorf(idx / 4.0)) * CELL_SIZE
	if target == SCARF:
		origin.x += MILL.size.x
	return Rect2(origin, target.size)


func _light(center: Vector2, radius: float, tint: Color, strength: float) -> void:
	draw_texture_rect(_glow, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
			false, Color(tint, strength))


func _sky(t: float) -> void:
	_light(ECLIPSE + Vector2(0, -16), 25, EMBER, 0.12 + 0.07 * sin(t * 1.46))
	for i in 4:
		var a: float = t * 0.099 + i * TAU / 4.0
		var r := Vector2.from_angle(a)
		var p: Vector2 = (ECLIPSE + r * 55).round()
		var f: float = clampf((120.0 - p.y) / 19.0, 0.0, 1.0)
		var pulse: float = (0.6 + 0.4 * sin(t * 2.6 + i * 8.0)) * f
		_light(p, 13.0, Color("#ffde67"), pulse * 0.78)
		_pixel(p, -3, 0, 7, 1, Color(CREAM, pulse * 0.65))
		_pixel(p, 0, -5, 1, 11, Color(CREAM, pulse * 0.87))
	# A distant flock crosses the low sky, never the menu.
	for i in 6:
		var time: float = fposmod(t + 4.0, 31.0)
		var u: float = time * 12.0 - i * 5
		if u < 0.0 or u > 206.0:
			continue
		var p: Vector2 = Vector2(366 + u, 121 - u * 0.15 + sin(i * 4.6) * 7.0 + sin(t * 2.3 + i)).round()
		var wing: int = roundi(sin(t * 7.2 + i * 4.0))
		var opacity: float = clampf(minf(u / 29.0, (206.0 - u) / 29.0), 0.0, 1.0)
		var ink := Color(0.105, 0.12, 0.18, opacity * 0.9)
		_pixel(p, -1, 0, 3, 1, ink)
		for k: int in [-1, 1]:
			_pixel(p, 2 * k, wing, 1, 1, ink)


func _sparks(t: float) -> void:
	for i in 44:
		var phase: float = fposmod(i * 0.618034 + t * (0.04 + (i % 5) * 0.012), 1.0)
		var x: float = 268 + (i * 79) % 388 - phase * 34 + 5.0 * sin(t * 1.4 + i)
		var y: float = 392 - (i * 29) % 97 - phase * 187 + 4.0 * sin(t * 2.1 + i)
		var p: Vector2 = Vector2(x, y).round()
		var alpha: float = sin(PI * phase) * (0.82 + 0.18 * sin(t * 3.2 + i))
		if i % 4 == 0:
			_light(p, 5, EMBER, alpha * 0.62)
		_pixel(p, 0, 0, 1, 2 if i % 6 == 0 else 1, Color(EMBER, alpha))


func _moth(here: Vector2, t: float) -> void:
	var p: Vector2 = (here + Vector2(11 * cos(t * 1.4) + 4 * sin(t * 3), 6 * sin(t * 2.1) + 3 * cos(t * 3.1))).round()
	var beat: float = sin(t * 22.0)
	var h: int = 1 if beat > 0.2 else 2
	var w: int = 1 if beat < -0.3 else 2
	_light(p, 10.0, EMBER, 0.5 + beat * 0.13)
	_pixel(p, -w, -h, w, h, EMBER)
	_pixel(p, 1, -h, w, h, EMBER)
	_pixel(p, -1, 0, 3, 1, CREAM)
	_pixel(p, 0, 1, 1, 1, EMBER)


func _pixel(p: Vector2, x: int, y: int, w: int, h: int, tint: Color) -> void:
	draw_rect(Rect2(p.x + x, p.y + y, w, h), tint)
