extends RefCounted
## Nell’s hand lamp. The five brass sockets light as each crew signs a statement.
## Paint once per number of witnesses. All marks are also described in text.
const N := 58
const INK := Color("120f20")
const RUST := Color("68343c")
const COPPER := Color("bb6440")
const HONEY := Color("edac61")
const LEMON := Color("ffde8e")
const FIRE := Color("fff7c2")
const BLUE := Color("25404f")
var _cache: Dictionary[int,Texture2D] = {}

func get_lamp(witnesses: int) -> Texture2D:
	var level := clampi(witnesses,0,5)
	if not _cache.has(level):
		_cache[level] = ImageTexture.create_from_image(_paint(level))
	return _cache[level]

func _bar(img: Image,x: int,y: int,w: int,h: int,col: Color) -> void:
	img.fill_rect(Rect2i(x,y,w,h),col)

func _crown(img: Image,y: int,w: int) -> void:
	_bar(img,29-w,y,w*2,4,INK)
	_bar(img,30-w,y+1,w*2-2,2,COPPER)
	_bar(img,31-w,y+1,w+2,1,LEMON)
	_bar(img,28+w-5,y+1,4,2,RUST)
	_bar(img,31-w,y+1,3,1,FIRE)

func _paint(level: int) -> Image:
	var img := Image.create(N,N,false,Image.FORMAT_RGBA8)
	var c := Vector2(28.5,29.0)
	for y: int in N:
		for x: int in N:
			var d := c.distance_to(Vector2(x,y))
			if d < 28.5:
				var shade := BLUE if d > 27 else INK
				if d < 26:
					shade = INK.lerp(Color("c35831"),clampf(1.12-d/25,0,1))
				img.set_pixel(x,y,shade)
			var handle := Vector2(28.5,11.5).distance_to(Vector2(x,y))
			if absf(handle-6.5)<2:
				img.set_pixel(x,y,INK if absf(handle-6.5)>1 else (HONEY if x+y<40 else COPPER))
	for i: int in 20:
		var p := Vector2i((c + Vector2.UP.rotated(TAU*i/20.0)*24.0).round())
		img.set_pixelv(p,HONEY if i%5==0 else COPPER)
	_bar(img,23,11,12,6,INK)
	_bar(img,24,12,10,4,COPPER)
	_bar(img,24,12,6,2,HONEY)
	_bar(img,26,13,2,2,INK)
	_bar(img,30,13,2,2,INK)
	for j: int in 5:
		var w := 7+j
		_bar(img,29-w,16+j,w*2,1,INK)
		_bar(img,31-w,16+j,w*2-4,1,RUST)
		_bar(img,31-w,16+j,w-1,1,HONEY if j<=1 else COPPER)
	_bar(img,18,21,22,20,INK)
	_bar(img,19,22,20,18,COPPER)
	_bar(img,20,23,18,17,INK)
	for y: int in range(23,40):
		for x: int in range(21,37):
			var d := Vector2(x,y).distance_to(Vector2(29,35))
			var glow := COPPER.lerp(LEMON,clampf(1.0-d/11,0.0,1.0))
			img.set_pixel(x,y,glow)
	for j: int in 13:
		var dx := 28 + roundi(sin(j*0.55)*0.95)
		var w := maxi(0,roundi(4.0*sin(PI*float(j)/14.0)))
		_bar(img,dx-w,38-j,w*2+1,1,FIRE)
	for x: int in [23,34]:
		_bar(img,x,23,1,17,RUST)
	_bar(img,18,21,1,19,HONEY)
	_crown(img,19,13)
	_crown(img,39,12)
	_bar(img,19,43,20,3,INK)
	_bar(img,20,43,18,2,RUST)
	_bar(img,20,43,10,1,COPPER)
	_crown(img,45,12)
	for i: int in 5:
		var x := 17 + i*6
		var y := 51 if i in [1,2,3] else 50
		var lit := i < level
		_bar(img,x-2,y-1,5,3,INK)
		_bar(img,x-1,y-2,3,5,INK)
		_bar(img,x-1,y-1,3,3,HONEY if lit else BLUE)
		img.set_pixel(x,y,FIRE if lit else INK)
	return img
