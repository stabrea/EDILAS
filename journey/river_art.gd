extends RefCounted
## Original pixel miniatures for the river notes. Drawn at half the display
## size from the current species and line tension, never stored in a save.
const PALETTES := {
	# back, scales, belly, fin, stripe, light
	"trout": ["365052","7ba185","f1d599","d97846","b34537","ffe4ac"],
	"pike": ["294e3d","5a8153","dcd18b","827842","e6cb69","ffe5a2"],
	"lantern": ["9e3b34","ed8a39","fff1c3","b8312e","fff3cf","fff49c"],
	"glass": ["215080","52cfda","e4fbfb","2161ae","895bb7","fffcd2"],
	"sun": ["9f5629","e99c2e","fff0b0","d96a23","e35122","fff9b2"]
}
const DARK := Color("#071920")
const PEARL := Color("#ffedc9")
const COPPER := Color("#c09154")
const MINT := Color("#a6e6c9")
const SIZE := 58
var _cache: Dictionary = {}
var _im: Image

func sigil(id: String, tension: int = 0) -> Texture2D:
	var key := id + "/" + str(tension)
	if _cache.has(key):
		return _cache[key]
	_im = Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	_pond(id)
	if PALETTES.has(id):
		_fish(id)
	else:
		_float()
	if tension > 0:
		_meter(tension)
	_frame()
	_cache[key] = ImageTexture.create_from_image(_im)
	return _cache[key]

func _put(x: int,y: int,c: Color) -> void:
	if x >= 0 and x < SIZE and y >= 0 and y < SIZE:
		_im.set_pixel(x,y,c)

func _line(a: Vector2i, b: Vector2i, c: Color) -> void:
	var steps := maxi(absi(b.x-a.x),absi(b.y-a.y))
	if steps == 0:
		_put(a.x,a.y,c)
		return
	for i: int in steps+1:
		var p := Vector2(a).lerp(Vector2(b),float(i)/steps).round()
		_put(int(p.x),int(p.y),c)

func _pond(id: String) -> void:
	var sky := Color("#2c7b80") if id != "sun" else Color("#837554")
	var deep := Color("#081f2c")
	var beam := Color("#62bcc0") if id != "sun" else Color("#e7ca68")
	for y: int in SIZE:
		for x: int in SIZE:
			var depth := float(y)/SIZE
			var trace := posmod(3*x+y,49)
			var ink := sky.lerp(deep,floorf(depth * 10) * 0.1)
			if trace < 10 or trace == 15:
				ink = ink.lerp(beam,0.33 * (1.0-depth))
			if (x*137+y*67)%83==0:
				ink = ink.lightened(0.18)
			_put(x,y,ink)
	for i: int in 21:
		var x := 2 + posmod(i*13,52)
		var y := 3 + posmod(i*17,9)
		_im.fill_rect(Rect2i(x,y,1+i%4,1),Color("#8fd1be") if i%3==0 else Color("#4f9898"))
	for i: int in 17:
		var x := posmod(i*17,56)
		var high := 8 + posmod(i*11,10)
		var tint := Color("#205044") if i%2==0 else Color("#0c3438")
		var hx := x
		for r: int in high:
			hx += roundi(sin((r+i)*0.5))
			_put(hx,57-r,tint)
			_put(hx+1,57-r,tint.lightened(0.06))
			if r%3 == 0:
				_put(hx-1,56-r,Color("#417859"))
	for bubble: Vector2i in [Vector2i(44,16),Vector2i(50,11),Vector2i(13,37),Vector2i(8,35),Vector2i(20,15)]:
		_put(bubble.x,bubble.y,MINT)
		_put(bubble.x-1,bubble.y+1,Color("#559997"))
		_put(bubble.x+1,bubble.y+1,Color("#559997"))

func _frame() -> void:
	for i: int in SIZE:
		for e: int in [0,57]:
			_put(e,i,DARK)
			_put(i,e,DARK)
		for e: int in [1,56]:
			_put(e,i,Color("#9c7941"))
			_put(i,e,Color("#9c7941"))
	for x: int in [2,55]:
		for y: int in [2,55]:
			var xx := 1 if x == 2 else -1
			var yy := 1 if y == 2 else -1
			_line(Vector2i(x,y+4*yy), Vector2i(x+4*xx,y),COPPER)
			_put(x+xx,y+yy,PEARL)

func _float() -> void:
	# Reed float and rings, daylight on blue water.
	_line(Vector2i(16,2), Vector2i(28,22),MINT)
	for i: int in [1,2,3]:
		for angle: int in 90:
			var theta := float(angle) * TAU / 90.0
			var px := roundi(29 + 7*i*cos(theta))
			var py := roundi(34 + 2.2*i*sin(theta))
			if (angle+7*i)%11<8:
				_put(px, py, Color("#64abb2") if i == 3 else MINT)
	for y: int in range(-8,6):
		var width := maxi(0, 5 - (absi(y) >> 1))
		for x: int in range(-width-1,width+2):
			var c := Color("#cf412d") if y < -2 else PEARL
			if x > 1: c = c.darkened(0.2)
			if absi(x) > width: c = DARK
			_put(x+29, y+29,c)
	_line(Vector2i(29,17),Vector2i(29,21),COPPER)
	_put(27,23,PEARL)
	_put(28,23,PEARL)
	_line(Vector2i(23,34),Vector2i(35,34),MINT)
	_line(Vector2i(34,36),Vector2i(41,36),PEARL)

func _fish(id: String) -> void:
	var palette: Array = PALETTES[id]
	var back := Color(palette[0])
	var scales := Color(palette[1])
	var belly := Color(palette[2])
	var fin := Color(palette[3])
	var stripe := Color(palette[4])
	var glint := Color(palette[5])
	var height := 6.0 if id == "pike" else (10.0 if id in ["lantern","sun"] else 8.0)
	var snout := 51 if id == "pike" else 49
	# Fan tail made of individual rays behind the body.
	for x: int in range(6,19):
		var span := maxi(2, roundi(10 - (x-6) * 0.85))
		var notch := maxi(0,roundi(9 - (x-6) * 1.55))
		for y: int in range(-span,span+1):
			if absi(y)<notch:
				continue
			var color := fin if (absi(y)+x)%3 else back
			if absi(y)==span or (notch>0 and absi(y)==notch):
				color = DARK
			elif (absi(y)+x)%4 == 0:
				color = glint
			_put(x,28+y,color)
	# Dorsal crest, paired fins.
	for x: int in range(22,37):
		var h := int(height) + 1 + floori((x-22)*0.32)
		if id in ["glass","sun"] and x%3 == 0: h += 3
		_line(Vector2i(x,27),Vector2i(x-2,27-h),fin if x%2 else back)
		_put(x-2,27-h,DARK)
	for x: int in range(19,35):
		var h := int(height) + 1 + (posmod(x*7,8) >> 1)
		_line(Vector2i(x,29),Vector2i(x-2,29+h),fin if x%2 else back)
		_put(x-2,29+h,DARK)
	# Sloping back and offset side stripe distinguish the catch at a glance.
	for x: int in range(15,snout+1):
		var t := float(x-15)/(snout-15)
		var axis := 28 - roundi(2.5*t)
		var radius := maxi(1, roundi(height * pow(sin(t*PI),0.72)))
		if x < 21:
			radius = maxi(2,radius-2)
		if x == snout: radius = 1
		for y: int in range(-radius,radius+1):
			var ink := scales
			var ratio := float(y)/radius
			if ratio < -0.55: ink = back
			elif ratio > 0.37: ink = belly
			elif (x+y*2) % 4 == 0: ink = ink.lightened(0.15)
			if id == "lantern" and (x-29)*(x-29)+(y+2)*(y+2) < 17:
				ink = stripe
			elif id=="pike" and x < 39 and (3*x + y + 1)%14 < 3:
				ink = stripe
			elif id=="glass" and x < 39 and y in [-1,0,1]:
				ink = stripe
			elif id=="sun" and x%5 < 2 and x < 40:
				ink = stripe
			elif id=="trout" and x < 40:
				if y in [0,1]:
					ink = stripe
				if y < -1 and (x*7+y*3)%11 < 2:
					ink = DARK
			if absi(y) == radius: ink = DARK
			_put(x,axis+y,ink)
	# Scapula, eye and mouth.
	for i: int in 7:
		_put(39-(absi(i-3)>>1),24+i,back)
	_im.fill_rect(Rect2i(41,22,4,4),DARK)
	_im.fill_rect(Rect2i(42,23,2,2),glint)
	_put(43,24,DARK)
	_put(42,23,PEARL)
	_line(Vector2i(snout-3,27),Vector2i(snout,26),DARK)
	_line(Vector2i(31,30),Vector2i(35,29),fin)
	_line(Vector2i(30,31),Vector2i(34,30),back)
	if id in ["sun","lantern"]:
		for star: Vector2i in [Vector2i(17,17),Vector2i(47,38),Vector2i(10,14)]:
			_line(star+Vector2i.UP,star+Vector2i.DOWN,glint)
			_line(star+Vector2i.LEFT,star+Vector2i.RIGHT,glint)
			_put(star.x,star.y,PEARL)

func _meter(tension: int) -> void:
	_im.fill_rect(Rect2i(4,45,50,10),DARK)
	for i: int in range(1,8):
		var x := 6 + (i-1)*7
		var tint := Color("#b55c47") if i==1 or i==7 else Color("#43796c")
		var current := i == tension
		_im.fill_rect(Rect2i(x,49,5,4), PEARL if current else tint)
		if current:
			_line(Vector2i(x+1,46),Vector2i(x+3,46),COPPER)
			_put(x+2,47,PEARL)
