extends Control
## Each plate is a 360 x 72 panorama. Animate only the foreground flecks,
## the passing birds and the small lights. The composition is time-independent.
const W := 360
const H := 72
const CELS := ["dawn","altar","gate","paradise","sacrifice","ascension","forge","harbor","grove","bone","rift","letter"]
const GOLD := Color("#ffe9a0")
const GLOW := Color("#ffb44c")
const TEAL := Color("#affff7")
const PATH := "res://story/bookplates.png"
var _atlas: Texture2D
var _scene := ""
var _reduced := false
var _beat := 0.0

func setup(id: String, reduced: bool) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	size_flags_horizontal = SIZE_EXPAND_FILL
	clip_contents = true
	_reduced = reduced
	_scene = id
	if not CELS.has(id):
		hide()
		return
	if ResourceLoader.exists(PATH):
		_atlas = load(PATH) as Texture2D
	elif FileAccess.file_exists(PATH):
		var source := Image.load_from_file(PATH)
		if source != null:
			_atlas = ImageTexture.create_from_image(source)
	if _atlas == null:
		hide()
		return
	custom_minimum_size.y = 144
	set_process(not reduced)

func _ready() -> void:
	# Godot enables an overridden _process on tree entry, after setup.
	set_process(not _reduced and _atlas != null)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var before := floori(_beat * 15)
	_beat += minf(delta, 0.1)
	if floori(_beat * 15) != before:
		queue_redraw()

func _draw() -> void:
	if _atlas == null:
		return
	var box := Rect2(Vector2.ZERO,size)
	draw_texture_rect_region(_atlas,box,Rect2(0,CELS.find(_scene)*H,W,H))
	var scale_xy := size / Vector2(W,H)
	if not _reduced:
		draw_set_transform(Vector2.ZERO,0,scale_xy)
		_drift()
		draw_set_transform(Vector2.ZERO)
	draw_rect(box,Color("#987749"),false,1)
	for point: Vector2 in [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]:
		var u := 1 if point.x == 0 else -1
		var v := 1 if point.y == 0 else -1
		draw_line(point,point+Vector2(13*u,0),GOLD,2)
		draw_line(point,point+Vector2(0,7*v),GOLD,2)

func _drift() -> void:
	var t := floorf(_beat * 15) / 15.0
	var falls := _scene in ["dawn","grove","paradise","bone"]
	var cold := _scene in ["dawn","rift","harbor","grove"]
	for i: int in 34:
		var phase := fposmod(0.618*i + t*(0.056 + 0.018*(i % 4)),1.0)
		var p := Vector2(fposmod(83.0*i + 15.0*phase + sin(phase*9+i)*3.0,W), (phase if falls else 1.0-phase)*H)
		var alpha := sin(PI*phase) * (0.4 + 0.4*absf(sin(i + t*1.45)))
		var color := TEAL if cold else (GLOW if i % 3 == 0 else GOLD)
		draw_rect(Rect2(p.round(), Vector2(1,1)), Color(color,alpha))
	if _scene in ["paradise","sacrifice","harbor","bone"]:
		for i: int in 4:
			var x := fposmod(t*9.0,400.0) - 6.0*i
			var y := 16.0 + 4.0*sin(x*0.03) + absf(float(i-2))*3.0
			var k := roundi(sin(t*7.0 + i))
			var ink := Color("#34314c")
			draw_rect(Rect2(roundf(x),roundf(y),2,1),ink)
			draw_rect(Rect2(roundf(x)-1,roundf(y)+k,1,1),ink)
			draw_rect(Rect2(roundf(x)+2,roundf(y)+k,1,1),ink)
	if _scene == "altar":
		for i: int in 3:
			var origin := Vector2(140 + i*40, 29)
			var color: Color = [GLOW,TEAL,GOLD][i]
			for j: int in 6:
				var p := origin + Vector2.from_angle(t*0.6 + TAU*j/6.0)*10.0
				draw_rect(Rect2(p.round(),Vector2.ONE),Color(color,0.68))
