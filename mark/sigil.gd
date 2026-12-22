extends RefCounted
## Original 58px illuminated seal. Azure flecks are stars that can be learned.
## Fractures replace ornamental rays when a pact is active. All information
## shown by the seal is also visible as text on its page.
const State = preload("res://core/state.gd")
const Book = preload("res://mark/catalog.gd")
const N := 58
const DARK := Color("07131c")
const STEEL := Color("18404a")
const TEAL := Color("23867e")
const LIGHT := Color("62ddc7")
const MINT := Color("d1ffe6")
const AMBER := Color("b46833")
const GOLD := Color("ffc764")
const SUN := Color("ffed9f")
const IVORY := Color("fffee8")
const SCAR := Color("a93746")
const BLOOD := Color("ff7969")
const CENTER := Vector2(28.5,28.5)

static func _line(image: Image, p: Vector2i, q: Vector2i, color: Color) -> void:
	var count := maxi(1,maxi(absi(p.x-q.x),absi(p.y-q.y)))
	for i: int in count+1:
		image.set_pixelv(Vector2i(Vector2(p).lerp(Vector2(q),i/float(count)).round()),color)

static func _wings(image: Image, color: Color, path: Array[Vector2i]) -> void:
	for i: int in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		_line(image,a,b,color)
		_line(image,Vector2i(N-1-a.x,a.y),Vector2i(N-1-b.x,b.y),color)

static func _gem(image: Image, p: Vector2i, w: int, h: int, dark: Color, bright: Color) -> void:
	for y: int in range(-h,h+1):
		var band := roundi(w*(1.0-absf(y/float(h))))
		for x: int in range(-band,band+1):
			var point := p+Vector2i(x,y)
			if point.x<0 or point.x>=N or point.y<0 or point.y>=N:
				continue
			image.set_pixelv(point,bright if x+y<0 else dark)

static func _polar(angle: float, radius: float) -> Vector2i:
	return Vector2i((CENTER+Vector2.UP.rotated(angle)*radius).round())

static func _star(image: Image, p: Vector2i, color: Color) -> void:
	_line(image,p+Vector2i.UP*2,p+Vector2i.DOWN*2,color)
	_line(image,p+Vector2i.LEFT,p+Vector2i.RIGHT,color)
	image.set_pixelv(p,IVORY)

static func _ground(image: Image, level: int, faded: bool) -> void:
	for y: int in N:
		for x: int in N:
			var dist := CENTER.distance_to(Vector2(x,y))
			if dist >= 27.6:
				continue
			var c := DARK.lerp(STEEL,clampf(1.3-dist/18.0,0.0,1.0))
			if dist>=25.5:
				c=Color("153940") if level<21 else Color("735036")
			elif dist>=24.6:
				c=TEAL if level<21 else GOLD
			elif dist>=23.1:
				c=STEEL if level<21 else AMBER
			elif dist>=21.0:
				c=Color("143039")
			elif dist>=20.0:
				c=TEAL.darkened(0.35)
			if level>=41 and (17.5<dist and dist<18.4):
				c=GOLD.darkened(0.4)
			image.set_pixel(x,y,c.darkened(0.3) if faded else c)

static func _halo(image: Image, level: int, faded: bool) -> void:
	var deep := STEEL if faded else AMBER
	var mid := TEAL if faded else GOLD
	var rim := LIGHT if faded else SUN
	_wings(image,deep,[Vector2i(25,14),Vector2i(18,18),Vector2i(14,26),Vector2i(14,33),Vector2i(23,42)])
	_wings(image,mid,[Vector2i(25,13),Vector2i(18,17),Vector2i(13,25),Vector2i(13,33),Vector2i(20,40)])
	_wings(image,rim,[Vector2i(24,13),Vector2i(17,17),Vector2i(12,25),Vector2i(12,31)])
	_wings(image,IVORY,[Vector2i(21,15),Vector2i(17,17),Vector2i(16,19)])
	if level>=5:
		_wings(image,deep,[Vector2i(10,30),Vector2i(18,30),Vector2i(14,33)])
		_wings(image,rim,[Vector2i(7,29),Vector2i(14,28),Vector2i(18,29)])
		_wings(image,mid,[Vector2i(9,29),Vector2i(15,29),Vector2i(17,30)])
		_wings(image,mid,[Vector2i(22,17),Vector2i(22,20),Vector2i(15,17),Vector2i(17,20)])
		_wings(image,deep,[Vector2i(24,17),Vector2i(23,21)])
	if level>=13:
		_wings(image,LIGHT,[Vector2i(19,39),Vector2i(21,44),Vector2i(27,46)])
		_wings(image,TEAL,[Vector2i(20,45),Vector2i(24,47)])
		_star(image,Vector2i(11,23),MINT)
		_star(image,Vector2i(46,23),MINT)
	if level>=31:
		for side: int in [1,-1]:
			for i: int in 3:
				_line(image,_polar((0.8+i*0.22)*side,13),_polar((0.8+i*0.22)*side,18),mid)
	if level>=41:
		_wings(image,rim,[Vector2i(18,44),Vector2i(22,48),Vector2i(28,49)])
		_wings(image,mid,[Vector2i(24,49),Vector2i(28,53)])
	_gem(image,Vector2i(28,14),2,7,deep,mid)
	_gem(image,Vector2i(28,14),5,2,mid,rim)
	_gem(image,Vector2i(28,42),2,7,deep,rim)
	_gem(image,Vector2i(28,29),11,14,DARK,DARK)
	_gem(image,Vector2i(28,29),10,13,deep,mid)
	_gem(image,Vector2i(28,29),9,12,mid,rim)
	_gem(image,Vector2i(28,29),7,9,DARK,STEEL)
	_gem(image,Vector2i(28,29),4,6,TEAL,LIGHT)
	_gem(image,Vector2i(28,29),2,4,LIGHT,MINT)
	_star(image,Vector2i(28,28),IVORY)

static func render(s: State, focus: String = "") -> Image:
	var img := Image.create(N,N,false,Image.FORMAT_RGBA8)
	var faded := s.ending=="sacrifice"
	_ground(img,s.level,faded)
	_halo(img,s.level,faded)
	var index := 0
	for key: String in Book.STARS:
		var p := _polar(index*TAU/7.0,24)
		var depth: int = s.mark.board.get(key, 0)
		var known := s.level>=21 and (index<=s.unlocked or s.cycle>0)
		if focus==key:
			_gem(img,p,5,5,AMBER,GOLD)
		_gem(img,p,4,4,DARK,STEEL)
		_gem(img,p,3,3,TEAL if known else STEEL,LIGHT if known else TEAL)
		_gem(img,p,2,2,DARK,DARK)
		if depth>0:
			_gem(img,p,2,2,GOLD,IVORY)
		if depth==2:
			_star(img,p,SUN)
			_star(img,_polar(index*TAU/7.0,19),LIGHT)
			if s.mark.get("branches",{}).has(key):
				var angle:=index*TAU/7.0
				_line(img,p,_polar(angle+0.20,24),SUN)
				_line(img,p,_polar(angle-0.20,24),GOLD)
				_star(img,p,IVORY)
		if s.mark.get("sockets",{}).has(key):
			_gem(img,_polar(index*TAU/7.0,16),2,2,TEAL,MINT)
		index+=1
	for i: int in s.mark.pacts.size():
		var angle := 0.63 + i*TAU/10.0
		var bend := _polar(angle+0.10,22)
		var tip := _polar(angle-0.11,16)
		_line(img,_polar(angle,28),bend,BLOOD)
		_line(img,bend,_polar(angle-0.09,20),SCAR)
		_line(img,_polar(angle-0.09,20),tip,BLOOD)
		_line(img,tip,_polar(angle+0.17,14),SCAR)
	return img
