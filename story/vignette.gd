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
	if not CELS.has(id) and id not in ["well","well_first"]:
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
	custom_minimum_size.y = 104 if id in ["dawn","well","well_first"] else 144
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
	var scale_xy := size / Vector2(W,H)
	if _scene in ["well","well_first"]:
		draw_set_transform(Vector2.ZERO,0,scale_xy)
		_well()
		draw_set_transform(Vector2.ZERO)
	else:
		var height := minf(float(H),W*size.y/maxf(1.0,size.x))
		var image := Rect2(0,CELS.find(_scene)*H+(H-height)*0.5,W,height)
		draw_texture_rect_region(_atlas,box,image)
	if not _reduced and _scene not in ["well","well_first"]:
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


# A view down into the bucket. Keep the two dark windows visible when
# motion is reduced. The stone ring is still unlit on a well-first route.
func _well() -> void:
	var lit := _scene=="well"
	var t := 3.0 if _reduced else _beat
	var dim := Color("#13202c")
	draw_rect(Rect2(0,0,W,H),dim)
	# The gate and torch are upside down in the water.
	draw_texture_rect_region(_atlas,Rect2(0,H,W,-H),Rect2(0,0,W,H),Color("#6297a599"))
	for i: int in 16:
		var y := float(i*5)
		draw_line(Vector2(0,y),Vector2(W,y),Color("#0920325f"),2)
		var x := fposmod(i*127.5+5*sin(t*1.2+i),W)
		draw_line(Vector2(x,y),Vector2(x+15,y),Color("#94fce468"),1)
	var center := Vector2(180,36)
	for side: int in [-1,1]:
		var p := center+Vector2(17*side,0)
		for i: int in 3:
			var at := center+Vector2(side*(46+47*i),6*side if i%2==0 else -8*side)
			var door := at+Vector2(0,8)
			var active := lit and (i<2 or t<(1.45 if side==1 else 2.35))
			var ink := GOLD if active else Color("#799497")
			draw_line(p,door,Color("#163e49"),4)
			draw_line(p,door,Color("#80f8ed") if active else ink,1)
			if active and not _reduced:
				draw_circle(p.lerp(door,fposmod(t*.75-i*.25,1.0)),1.7,TEAL)
			draw_rect(Rect2(at-Vector2(8,3),Vector2(16,12)),dim)
			draw_rect(Rect2(at-Vector2(8,3),Vector2(16,12)),ink,false,1)
			var roof := PackedVector2Array([at+Vector2(-11,-2),at+Vector2(0,-11),at+Vector2(11,-2)])
			draw_colored_polygon(roof,dim)
			draw_polyline(roof,ink,1.5)
			for w: int in [-1,1]:
				draw_rect(Rect2(at+Vector2(w*4-1,1),Vector2(3,4)),GLOW if active else dim)
			p = door
	draw_circle(center,18,dim)
	draw_arc(center,17,0,TAU,40,GOLD,1.5)
	draw_arc(center,14,0,TAU,40,TEAL,1)
	var jewel := PackedVector2Array([center+Vector2(0,-11),center+Vector2(7,2),center+Vector2(0,10),center+Vector2(-7,2)])
	draw_colored_polygon(jewel,TEAL)
	draw_line(center+Vector2(0,-8),center+Vector2(1,8),GOLD if lit else dim,2)
