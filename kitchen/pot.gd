extends RefCounted
## Original miniature copper pan. Render exact single-pixel edges at 58 × 58.
const BROTH := ["d95625","69a746","bd3e23","ffc582","bf6d26","9e548d","ea832d"]
const MORSELS := ["ffbc48","a1d35a","f77239","fff2c5","ffd254","e28db0","ffe686"]
var _cache: Dictionary = {}
var _i: Image

func _r(x: int, y: int, w: int, h: int, c: Color) -> void:
	_i.fill_rect(Rect2i(x,y,w,h),c)

func _oval(cx: int, cy: int, w: int, h: int, c: Color) -> void:
	for k: int in range(-h,h+1):
		var a := roundi(w*sqrt(1.0-pow(float(k)/h,2)))
		_r(cx-a,cy+k,1+2*a,1,c)

func pot(r: int, step: int, heat: int, extra: bool) -> Texture2D:
	var key := Vector4i(r,step,clampi(heat,0,7),int(extra))
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(paint(r,step,heat,extra))
	return _cache[key]

func paint(r: int, step: int, heat: int, extra: bool) -> Image:
	_i = Image.create(58,58,false,Image.FORMAT_RGBA8)
	var shadow := Color("201821")
	var dark := Color("473039")
	var bronze := Color("97604a")
	var copper := Color("cd8052")
	var gold := Color("ffc780")
	var white := Color("fff3cf")
	var sauce := Color(BROTH[r])
	_oval(28,45,26,9,Color("07161f"))
	for k: int in 2:
		for j: int in 25:
			var x := 5 + j if k==0 else 52 - j
			var y := 49 - floori(j*0.26)
			_r(x,y,2,6,dark)
			_r(x,y,2,2,bronze)
		_oval(6 if k==0 else 52,52,3,3,shadow)
		_oval(6 if k==0 else 52,52,2,2,copper)
		_r(6 if k==0 else 52,51,1,2,bronze)
	for j: int in 10:
		var x := 10+j*4
		var length := 2+posmod(j*7,5)+mini(heat,6)
		_oval(x,46,3,4,Color("bd3827"))
		_r(x-1,46-length,3,length+3,Color("fa7026"))
		_r(x+1,44-length,1,length,Color("ff9432"))
		_r(x,45-length/2,2,length/2+4,Color("ffcb48"))
	for side: int in [1,46]:
		_oval(side+5,29,5,4,shadow)
		_oval(side+5,28,5,3,copper)
		_oval(side+5,28,3,2,shadow)
		_r(side+3,25,5,1,gold)
	_oval(29,33,20,13,shadow)
	_oval(29,32,19,12,bronze)
	_oval(26,31,16,12,copper)
	_oval(29,32,17,10,bronze)
	_oval(30,31,15,10,dark)
	_oval(37,30,10,10,shadow)
	for j: int in 4:
		_r(12+j,32+j*2,2,2,gold)
		_r(44-j,32+j*2,2,2,bronze)
	_oval(29,27,22,10,shadow)
	_oval(29,26,22,10,copper)
	_oval(29,25,22,9,gold)
	_oval(29,25,20,8,dark)
	_oval(29,26,19,7,sauce.darkened(0.25))
	_oval(29,25,18,6,sauce)
	_r(11,27,2,1,white)
	_r(14,31,7,1,white)
	var positions := [Vector2i(16,24),Vector2i(26,22),Vector2i(39,26),Vector2i(23,28),Vector2i(34,23),Vector2i(31,29)]
	for j: int in range(3+step):
		var p: Vector2i = positions[j]
		_oval(p.x,p.y+1,3,2,sauce.darkened(.48))
		_r(p.x-2,p.y-1,5,3,Color(MORSELS[r]))
		_r(p.x-1,p.y-2,3,1,gold)
		_r(p.x-2,p.y-1,2,1,white)
		_r(p.x+1,p.y,2,1,sauce)
	if step >= 1:
		for p: Vector2i in [Vector2i(18,29),Vector2i(28,24),Vector2i(35,28),Vector2i(39,21)]:
			_r(p.x,p.y,3,2,Color("326246"))
			_r(p.x,p.y-1,2,2,Color("98d85f"))
			_r(p.x+2,p.y-2,2,2,Color("71ac3c"))
	if step >= 2:
		for x: int in [15,20,22,27,32,38,43]:
			_r(x,24+x%4,1+x%2,1,white)
	if step < 3:
		for j: int in 15:
			_r(32+j,22-j,4,3,dark)
			_r(32+j,22-j,3,2,copper)
			_r(32+j,22-j,2,1,gold)
		_oval(32,23,5,3,bronze)
		_oval(32,22,5,2,copper)
		_r(28,21,6,1,gold)
	for j: int in 3:
		var h := mini(19,7+heat+j*2)
		for n: int in h:
			var cx := 17+j*9+roundi(2*sin(float(n+step+j)*.57))
			_r(cx,19-n,2+(n%2),1,Color(1,.93,.81,0.78-float(n)*.038))
	if extra:
		for p: Vector2i in [Vector2i(8,12),Vector2i(40,6),Vector2i(51,16),Vector2i(29,22)]:
			_r(p.x,p.y-3,1,7,gold)
			_r(p.x-2,p.y,5,1,white)
			_r(p.x-1,p.y-1,3,3,white)
	return _i
