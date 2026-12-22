extends SceneTree
## Offline drawing pass for story/bookplates.png. Only writes a new target
## explicitly supplied as a user argument. No borrowing from external images.
const Plate = preload("res://story/vignette.gd")
const W := Plate.W
const H := Plate.H
const INK := 0x101522
const GOLD := 0xffd783
const PEARL := 0xfff7c8
var img: Image
var rng := RandomNumberGenerator.new()

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].ends_with(".png") or FileAccess.file_exists(args[0]):
		printerr("Supply a fresh PNG path after --")
		quit(1)
		return
	var sheet := Image.create(W, H*Plate.CELS.size(),false, Image.FORMAT_RGB8)
	for i: int in Plate.CELS.size():
		img = Image.create(W,H,false,Image.FORMAT_RGB8)
		rng.seed = 94227 + 331*i
		call(Plate.CELS[i])
		sheet.blit_rect(img, Rect2i(0,0,W,H),Vector2i(0,H*i))
	quit(sheet.save_png(args[0]))

func rand(a: int, b: int) -> int:
	return rng.randi_range(a,b)

func rgb(value: int) -> Color:
	return Color.hex((value << 8) + 255)

func mix(a: int,b: int,ratio: float) -> int:
	return rgb(a).lerp(rgb(b),clampf(ratio,0.0,1.0)).to_rgba32() >> 8

func point(x: float,y: float,c: int) -> void:
	var px := roundi(x)
	var py := roundi(y)
	if px >= 0 and px < W and py >= 0 and py < H:
		img.set_pixel(px,py,rgb(c))

func rect(x: float,y: float,w: float,h: float,c: int) -> void:
	if w <= 0 or h <= 0:
		return
	var area := Rect2i(roundi(x),roundi(y),roundi(w),roundi(h)).intersection(Rect2i(0,0,W,H))
	if area.has_area():
		img.fill_rect(area,rgb(c))

func line(x: float,y: float,u: float,v: float,c: int) -> void:
	var distance := maxi(1, roundi(maxf(absf(x-u),absf(y-v))))
	for j: int in range(distance+1):
		point(lerpf(x,u,float(j)/distance),lerpf(y,v,float(j)/distance),c)

func glow(x: int,y: int,r: int,tone: int,amp: float = 1.0) -> void:
	for j: int in range(maxi(0,y-r),mini(H,y+r+1)):
		for i: int in range(maxi(0,x-r),mini(W,x+r+1)):
			var a := maxf(0.0,1.0-Vector2(i-x,j-y).length()/r)
			img.set_pixel(i,j,img.get_pixel(i,j).lerp(rgb(tone),amp*a*a))

func ellipse(x: float,y: float,w: int,h: int,c: int) -> void:
	for i: int in range(-h,h+1):
		var width := roundi(w*sqrt(1.0-float(i*i)/(h*h)))
		rect(x-width,y+i,2*width+1,1,c)

func ring(x: float,y: float,r: int,c: int,step: int = 1) -> void:
	for i: int in range(0,r*8,step):
		var angle := TAU*i/(r*8)
		point(x+r*cos(angle),y+r*sin(angle),c)

func gradient(top: int,bottom: int,from: int = 0,to: int = H) -> void:
	for y: int in range(from,to):
		var t := float(y-from)/(to-from)
		var level := floorf(t*20.0)/20.0
		rect(0,y,W,1,mix(top,bottom,level))
		if t-level > 0.02:
			for x: int in range(y%2,W,2):
				point(x,y,mix(top,bottom,level + 0.05))

func stars(tone: int, amount: int = 150) -> void:
	for i: int in amount:
		var x := rand(0,W)
		var y := rand(1,36)
		point(x,y,tone)
		if i%23==0:
			rect(x-1,y,3,1,tone)
			rect(x,y-2,1,5,tone)
			point(x,y,PEARL)

func clouds(c: int,count: int) -> void:
	for i: int in count:
		var x := rand(0,W)
		var y := rand(-3,32)
		var w := rand(8,32)
		rect(x-w,y,w+4,1,c)
		rect(x-w+4,y-1,w-7,1,c)
		rect(x+7,y,rand(1,6),1,c)

func moon(x: int,y: int,r: int,halo: int,disc: int) -> void:
	glow(x,y,r*4,halo,0.87)
	ellipse(x,y,r,r,disc)
	for i: int in r:
		var pos := Vector2.from_angle(rng.randf()*TAU)*rng.randf()*r*0.8
		rect(x+pos.x,y+pos.y,rand(1,3),1,mix(disc,halo,0.35))

func ridge(height: int,size: int,tone: int,highlight: int,lit: int = 1) -> void:
	var x0 := 0
	var y0 := height
	var last := height
	while x0 < W:
		var x1 := x0 + rand(10,38)
		var y1 := height + rand(-size,size)
		for x: int in range(x0,x1):
			var y := roundi(lerpf(y0,y1,float(x-x0)/(x1-x0))) + rand(-1,1)
			var face := (y1-y0)*lit
			rect(x,y,1,H,tone)
			if face > 0:
				rect(x,y,1,rand(0,1+absi(y1-y0)),highlight)
			if abs(y-last)>1:
				point(x,y-1,highlight)
			last = y
		x0 = x1
		y0 = y1

func pine(x: int,y: int,h: int,dark: int,shine: int) -> void:
	rect(x,y-h,maxi(1,h/24),h,dark)
	for i: int in range(2,h*5/6):
		var sharp := h/8+1
		var w := roundi((i + float(i%sharp)*2)*0.17)
		var u := y-h+i
		rect(x-w,u,w*2+1,1,dark)
		if rand(0,2) == 0:
			rect(x-w,u,rand(1,maxi(1,w)),1,shine)
			point(x+w+1,u+1,dark)
		point(x+rand(-w,w),u+rand(0,2),dark)

func forest(horizon: int,h1: int,h2: int,dark: int,light: int) -> void:
	for i: int in 80:
		pine(rand(0,W),horizon+rand(-1,4),rand(h1,h2),dark,light)
	rect(0,horizon+1,W,H,dark)

func tower(x: int,ground: int,w: int,h: int,dark: int,lite: int,roof: int,lamps: int = GOLD) -> void:
	var y := ground-h
	rect(x-w,y,w*2+1,h,dark)
	rect(x-w,y,w+1,h,lite)
	rect(x-w-1,y,2*w+3,1,roof)
	for i: int in range(-1,w+1):
		rect(x-w+i,y-i-1,2*(w-i)+1,1,roof)
		point(x-w+i,y-i-1,lite)
	for j: int in range(3,h-1,5):
		for k: int in range(-w+2,w,4):
			rect(x+k,y+j,1,2,lamps if rand(0,2)!=0 else roof)

func skyline(base: int,a: int,b: int,dark: int,lite: int,roof: int) -> void:
	for i: int in 30:
		tower(rand(a,b),base,rand(2,6),rand(4,16),dark,lite,roof)

func reflect(y: int,water: int) -> void:
	for j: int in range(y,H):
		var offset := rand(-3,3)
		for i: int in W:
			var source := img.get_pixel(clampi(i+offset+rand(-1,1),0,W-1),maxi(0,2*y-j-1))
			img.set_pixel(i,j,source.lerp(rgb(water),clampf(0.3 + float(j-y)/40,0.0,0.8)))
		for k: int in 8:
			rect(rand(0,W),j,rand(1,9),1,water)

func hero(x: int,y: int,coat: int = 0x245053,cap: int = 0x962739) -> void:
	rect(x-2,y-4,2,5,INK)
	rect(x+1,y-4,2,5,INK)
	for i: int in 8:
		var w := 2 + i/3
		rect(x-w-1,y-11+i,w*2+2,1,INK)
		rect(x-w,y-11+i,2*w,1,coat)
		point(x+w-1,y-11+i,mix(coat,GOLD,0.4))
	line(x-1,y-9,x-3,y-4,0x18343b)
	rect(x-3,y-15,6,4,INK)
	rect(x-2,y-16,4,2,INK)
	rect(x-2,y-15,5,3,cap)
	rect(x-2,y-16,4,1,cap)
	point(x+2,y-15,GOLD)
	rect(x-3,y-12,6,2,0xee673c)
	line(x-2,y-12,x-7,y-10,cap)
	line(x-7,y-10,x-11,y-11,0xe15c37)
	rect(x+3,y-8,2,2,GOLD)
	glow(x+4,y-7,5,GOLD,0.75)

func verge(c: int,light: int,gap: int = 48) -> void:
	for i: int in W:
		var d := absi(i-W/2)
		if d < gap:
			continue
		var y := H-1-roundi((d-gap)*0.07)+rand(-2,2)
		rect(i,y,1,H,c)
		if rand(0,2)==0:
			line(i,y,i+rand(-2,2),y-rand(1,5),light)
			if rand(0,2)==0:
				point(i,y-4,GOLD)

func road(horizon: int,center: int,darken: int,bright: int) -> void:
	for y: int in range(horizon,H):
		var k := float(y-horizon)/(H-horizon)
		var x := lerpf(center,180.0,k)+11*sin(k*TAU)
		var width := roundi(2+36*k*k)
		rect(x-width,y,width*2,1,mix(bright,darken,k))
		for i: int in 6:
			rect(x+rand(-width,width),y,rand(1,4),1,darken if i%3==0 else bright)

func dawn() -> void:
	gradient(0x19162d,0xda7992)
	stars(0xaba0cd)
	moon(105,19,11,0xe25277,0xffc494)
	clouds(0x794061,18)
	ridge(36,13,0x463050,0x884262)
	forest(49,8,20,0x2d2442,0x583254)
	skyline(49,209,342,0x291f37,0x573044,INK)
	rect(0,49,W,26,0x252639)
	road(47,228,0x463650,0xfdb065)
	rect(203,30,130,19,0x241e30)
	for i: int in range(202,330,5):
		rect(i,28,3,2,0x1d2130)
	tower(210,50,9,34,0x241e30,0x462e40,INK)
	tower(244,50,9,34,0x241e30,0x462e40,INK)
	ellipse(227,37,7,7,0xdc7739)
	rect(220,37,15,12,0xe59a45)
	rect(223,35,9,14,GOLD)
	glow(227,42,30,0xff8c38,0.9)
	rect(222,46,2,3,INK)
	rect(229,45,2,4,INK)
	for x: int in [20,52,74,301,339,353]:
		pine(x,65,rand(42,84),INK,0x26223a)
	verge(INK,0x372d40)
	hero(166,65,0x354b4f,0x4e3442)
	line(172,56,178,52,INK)
	rect(177,49,3,5,GOLD)
	glow(178,51,12,0xffb241)
	ellipse(186,65,8,3,INK)
	rect(180,62,5,3,0xa43838)
	rect(185,63,7,2,0x356365)
	glow(190,64,4,GOLD)

func pillar(x: int,y: int,r: int,a: int,b: int,c: int) -> void:
	rect(x-r,y,2*r+1,H,a)
	rect(x-r,y,r,H,b)
	for j: int in range(y+4,H,8):
		rect(x-r,j,2*r+1,1,c)
	rect(x-r-2,y,r*2+5,3,c)
	rect(x-r-1,y+1,r*2+2,1,b)
	rect(x-r+1,y+2,1,H,b)
	for j: int in range(11):
		point(x+rand(-r,r),rand(y+3,66),c)

func altar() -> void:
	gradient(0x101629,0x175462)
	for i: int in range(10,W,11):
		rect(i,0,rand(1,7),rand(4,20),0x122538)
	for x: int in [16,62,98,262,299,344]:
		pillar(x,0,7,0x122536,0x213f4b,0x0f1e30)
	for x: int in [29,85,275,330]:
		rect(x,0,1,26,INK)
		rect(x-2,25,5,6,0x9e5833)
		rect(x-1,25,3,4,GOLD)
		glow(x,27,18,0xff9a44)
	for x: int in [140,180,220]:
		glow(x,31,35,0x4ebda5,0.55)
		ring(x,29,13,0x3f938c)
		ring(x,29,15,0x739c83,3)
	for k: int in 3:
		var x := 140+40*k
		var c: int = [0xffba52,0x9cfff2,0xffeea0][k]
		pillar(x,43,7,0x213c46,0x406061,0x101e2d)
		rect(x-8,43,17,1,c)
		rect(x,35,1,8,c)
		glow(x,29,17,c,0.65)
		for i: int in 4:
			line(x+(6 if i%2==0 else -6),29,x,29+(8 if i<2 else -8),c)
		if k==0:
			rect(x-2,27,5,5,c)
		elif k==1:
			ellipse(x,31,2,2,c)
			line(x-2,31,x,25,c)
			line(x+2,31,x,25,c)
		else:
			rect(x,23,1,11,c)
			rect(x-3,29,7,1,c)
	for i: int in 5:
		rect(83-i*18,56+i*3,194+i*36,3,0x142938)
		rect(83-i*18,56+i*3,194+i*36,1,0x476460)
		for j: int in range(0,W,22):
			rect(j+rand(0,8),56+i*3,rand(4,11),1,0x203346)
	hero(166,65)
	hero(199,64,0x5d4442,0xa39d84)
	rect(205,44,1,21,0xc99462)
	glow(205,44,6,GOLD)
	verge(0x0a1420,0x142333)

func gate() -> void:
	gradient(0x171020,0xbb3e68)
	stars(0xc28797)
	glow(180,23,80,GOLD,0.92)
	ridge(38,15,0x56203f,0xb25153)
	ridge(51,11,0x391126,0x89243b)
	rect(0,52,W,20,0x330f26)
	for i: int in 110:
		rect(rand(0,W),rand(53,71),rand(1,14),1,[0x77243b,0xfd6652,0xb83540][i%3])
	for x: int in [12,41,72,110,133,227,250,288,319,348]:
		var h := roundi(31-abs(x-180)*0.21)
		pillar(x,h,rand(3,7),0x26182b,0x64323b,0x120e20)
		rect(x-5,h,11,1,GOLD)
	for r: int in [46,41,30]:
		ring(180,35,r,0xffcb68,2 if r==41 else 1)
	for n: int in 31:
		var angle := PI+n*PI/30
		line(180+43*cos(angle),35+43*sin(angle),180+50*cos(angle),35+50*sin(angle),GOLD)
	var radii := [23,20,18,16]
	for i: int in 4:
		var r: int = radii[i]
		var color: int = [0x462133,GOLD,0xbb5e35,PEARL][i]
		ellipse(180,29,r,r,color)
		rect(180-r,29,2*r+1,22,color)
	rect(180,14,1,37,0xffcf6a)
	for i: int in [-1,1]:
		var x := 180+21*i
		pillar(x,21,4,0x542238,0xc97b40,0x401832)
		rect(x,21,1,30,GOLD)
	glow(180,33,32,PEARL)
	for i: int in 11:
		rect(153-i*5,49+2*i,55+i*10,2,0x481c32)
		rect(153-i*5,49+2*i,55+i*10,1,mix(GOLD,0x5e2431,i*0.1))
	hero(180,65)
	verge(INK,0x391533)

func bough(x: int,y: int,h: int,leaf: int,light: int,deep: int) -> void:
	var trunk := mix(deep,0x5e2632,0.4)
	var width := maxi(h/16,2)
	for i: int in h:
		var x0 := x+roundi(sin(i*0.13)*h*0.06)
		var r := width+roundi(h*0.06*pow(1.0-float(i)/h,5))
		rect(x0-r,y-i,2*r+1,1,trunk)
		point(x0+r,y-i,leaf)
		point(x0-r+rand(1,2),y-i,deep)
	for i: int in 16:
		var branch := x+rand(-h*3/5,h*3/5)
		var crown := y-h+rand(-h/6,h/3)
		for j: int in 3:
			line(x+j,y-h/2,branch,crown+j,trunk)
		rect(branch,crown,1,rand(4,19),leaf)
	for i: int in 150:
		var angle := rng.randf()*TAU
		var distance := sqrt(rng.randf())*h*0.74
		var u := roundi(x+cos(angle)*distance)
		var v := roundi(y-h*0.93+sin(angle)*distance*0.46)
		var c := leaf if v < y-h*0.85 else deep
		var width2 := rand(maxi(1,h/28),maxi(2,h/7))
		ellipse(u,v,width2,maxi(2,width2/2),c)
		for j: int in 5:
			rect(u+rand(-width2,width2),v-rand(0,width2/2),rand(1,3),1,light if rand(0,4)==0 else leaf)
			if i%3==0:
				point(u,v+3,GOLD)

func paradise() -> void:
	gradient(0x46b6c8,0xffefa7)
	moon(235,24,11,0xffed90,0xfffbd1)
	clouds(0xfff6db,15)
	ridge(32,9,0x76a999,0xb7d599)
	ridge(42,8,0x4b8c79,0x81b079)
	skyline(45,111,247,0xd29054,0xffebac,0xfcce6d)
	tower(176,43,7,26,0xe7b163,PEARL,0xaf6933)
	tower(163,43,4,20,0xe7b163,PEARL,0xaf6933)
	tower(193,43,6,23,0xe7b163,PEARL,0xaf6933)
	for i: int in range(22,343,19):
		ellipse(i,42,10,6,0x548e57)
		ellipse(i,40,7,4,0xb2c152)
	rect(0,44,W,2,PEARL)
	reflect(46,0x5ec3be)
	for x: int in [9,63,306,354]:
		ellipse(x,59,45,8,0x497844)
		bough(x,60,rand(41,57),0x49783c,0xccdf62,0x174d47)
	verge(0x173e3c,0x8fb543,0)
	ellipse(180,68,45,5,0x7d9e49)
	hero(173,66)
	hero(190,66,0xc18249,0xffefb6)
	rect(177,59,9,1,0x36233a)
	rect(178,60,1,5,0x48293b)
	rect(184,60,1,5,0x48293b)
	rect(178,57,3,2,0x205776)
	rect(182,57,3,2,0x205776)

func cabin(x: int,y: int,tiles: int,dark: int) -> void:
	rect(x-17,y-16,35,16,dark)
	rect(x-16,y-15,17,15,0xa25737)
	rect(x-12,y-9,6,9,INK)
	rect(x-11,y-9,4,9,GOLD)
	for i: int in [-1,6,13]:
		rect(x+i-2,y-10,5,6,INK)
		rect(x+i-1,y-9,3,4,GOLD)
		rect(x+i,y-9,1,4,0x9e623f)
		glow(x+i,y-6,9,0xff8e32,0.67)
	rect(x+8,y-31,4,11,0x4e2632)
	rect(x+7,y-32,6,2,0x301e28)
	for j: int in range(12):
		rect(x-21+j,y-15-j,43-j*2,1,dark)
		rect(x-j,y-15-j,20,1,tiles)
		for k: int in 3:
			rect(x-j+k*6 + (j%2),y-15-j,rand(2,4),1,0x843635)
		point(x-21+j,y-15-j,GOLD)
		point(x-j,y-15-j,0xe77741)
	rect(x-11,y-18,3,3,GOLD)
	glow(x-9,y-18,6,0xffa040)
	for j: int in 7:
		rect(x+9+j+rand(-1,3),y-33-j*2,rand(4,8),1,0xd49b82)

func sacrifice() -> void:
	gradient(0x564072,0xf78e4f)
	stars(0xfabb75,40)
	moon(118,24,13,0xffad44,PEARL)
	clouds(0xd8775f,14)
	ridge(32,9,0x844458,0xcc6b4a)
	forest(42,6,16,0x423449,0x955047)
	for j: int in range(42,H):
		var shift := roundi(2*sin(j*0.32))
		rect(0,j,W,1,[0xc0693f,0xed9241,0xfbba52,0xc56831,0x72383c][(j+shift)%5])
		for k: int in 75:
			rect(rand(0,W),j,rand(1,5),1,[0xa84933,0xffb746,0x873b31][k%3])
	for x: int in [99,60,81,285,275,304]:
		pine(x,48,rand(20,38),0x3d2d40,0x814038)
	cabin(233,50,0xb94932,0x472233)
	road(50,224,0x634040,0xffc479)
	for side: int in [-1,1]:
		var y0 := 49
		var x0 := 200 if side < 0 else 246
		for j: int in 9:
			var u := x0 + side*(15+j)
			var v := y0 + 2
			rect(u,v-6,2,9,0x422137)
			line(x0,y0-3,u,v-3,0x422137)
			x0 = u
			y0 = v
	bough(23,60,57,0xb2482b,0xea8133,0x421932)
	bough(339,62,65,0x7a302d,0xda6434,0x36172d)
	verge(0x26182a,0x7c3c31,39)
	hero(180,66)

func ascension() -> void:
	gradient(0x10102a,0x5773b4)
	stars(0xd0c3ea,220)
	for x: int in W:
		var y := roundi(15+9*sin(x*0.05)+4*cos(x*0.033))
		for j: int in range(16):
			var c := img.get_pixel(x,y+j)
			img.set_pixel(x,y+j,c.lerp(rgb(0x77fff3),0.6*(1.0-j/16.0)))
	ridge(35,13,0x3f3766,0x84689b)
	ridge(45,13,0x202145,0x584082)
	reflect(48,0x312d66)
	for i: int in [25,87,127,231,279,344]:
		var y := 46 + rand(0,16)
		ellipse(i,y,25,4,0x171730)
		for j: int in range(-18,19,5):
			tower(i+j,y,2,rand(3,9),0x10162e,0x4d375c,INK)
		line(180,31,i,y-7,0xe6aa59)
		ring(i,y-7,3,GOLD)
		glow(i,y-7,11,GOLD,0.85)
	ring(180,32,27,0xf1b559)
	ring(180,32,25,0xfbdd94,3)
	ring(180,32,16,0xffe8b5)
	glow(180,32,36,0xffbe60,0.95)
	for i: int in 12:
		var d := Vector2.from_angle(i*TAU/12.0)
		var e := Vector2.from_angle((i+4)*TAU/12.0)
		line(180+d.x*25,32+d.y*25,180+e.x*25,32+e.y*25,GOLD)
		line(180+d.x*26,32+d.y*26,180+d.x*30,32+d.y*30,PEARL)
	hero(180,41,0x56315c,0x491f4e)
	verge(INK,0x25223e,0)

func forge() -> void:
	gradient(0x1d1628,0xff491b)
	stars(0xd44f30,100)
	moon(209,23,13,0xff5e1f,0xffb45e)
	ridge(32,11,0x6d2029,0xc84323)
	for x: int in [2,41,67,77,100,123,239,255,281,326,352]:
		var y := rand(0,25)
		pillar(x,y,rand(2,5),0x2b1524,0x4c1c27,0x1f1723)
		rect(x-3,y+3,7,1,GOLD)
		glow(x,y+2,10,0xd83d1e)
		for j: int in 7:
			ellipse(x+j*2,y-j*4,rand(4,6),3,0x361726)
	skyline(52,23,300,0x2b1621,0x5f2228,0x1f1620)
	rect(0,50,W,22,0x4c202a)
	for j: int in range(50,H):
		rect(rand(12,120),j,rand(145,247),1,0xef531d)
		for i: int in 12:
			rect(rand(34,327),j,rand(3,21),1,[0xffb338,0xc33317,0x611b21][i%3])
	for x: int in [78,289]:
		for r: int in [30,28,27,11,10]:
			ring(x,46,r,INK)
		for i: int in 16:
			var d := Vector2.from_angle(TAU*i/16)
			line(x,46,x+28*d.x,46+28*d.y,INK)
			rect(x+30*d.x-2,44+30*d.y,5,5,INK)
	rect(0,59,W,7,INK)
	rect(0,58,W,1,0xfb7a32)
	for x: int in range(0,W,19):
		rect(x,65,4,10,INK)
		line(x+2,66,x+10,71,INK)
	hero(180,58)
	verge(INK,0x4a1b20)

func harbor() -> void:
	gradient(0x20203c,0x91aca2)
	stars(0xfad8b2)
	moon(104,21,10,0x9cdce2,0xe4fff2)
	clouds(0x476080,21)
	ridge(33,9,0x2e425d,0x4f667c)
	skyline(45,183,354,0x182135,0x334455,INK)
	pillar(224,14,4,0x18212d,0xb08564,0x1d2033)
	rect(220,9,9,5,GOLD)
	rect(218,8,13,2,INK)
	glow(222,10,18,GOLD)
	for x: int in [27,85,144,303]:
		var top := rand(8,23)
		rect(x,top,1,43-top,INK)
		line(x-19,41,x,top,INK)
		line(x+17,41,x,top,INK)
		for j: int in range(top+4,37):
			rect(x+2,j,(j-top)*0.48,1,0xa38474)
			rect(x-(j-top)*0.46,j,(j-top)*0.43,1,0x855862)
		for i: int in 6:
			rect(x-20+i,40+i,41-2*i,1,INK)
		for i: int in range(-13,15,4):
			point(x+i,42,GOLD)
	reflect(46,0x15515f)
	for i: int in range(0,W,17):
		rect(i,55,3,19,INK)
		line(i,61,i+9,70,INK)
	rect(0,58,W,5,INK)
	rect(0,58,W,1,0x795c50)
	for x: int in [43,133,244,315]:
		rect(x,38,2,21,INK)
		rect(x-2,35,6,5,INK)
		rect(x-1,36,4,3,GOLD)
		glow(x,37,12,GOLD,0.92)
	hero(183,57)
	verge(INK,0x172635,105)

func grove() -> void:
	gradient(0x091c2c,0x62bc96)
	for x: int in range(0,W,8):
		rect(x+rand(-3,3),0,rand(1,5),52,0x163c47)
		line(x,26,x-rand(-20,20),0,0x214452)
	forest(55,7,22,0x15303b,0x285449)
	for x: int in [8,43,91,119,234,282,321,359]:
		bough(x,57,rand(42,65),0x215546,0x4bab6b,0x0b2632)
	for i: int in range(-27,28):
		var h := roundi(56-minf(48,abs(i)*1.15))
		var offset := roundi(3*sin(i*0.5))
		rect(180+i,0,1,h+offset,[0x2c3e37,0x382d2f,0x65423c][posmod(i,3)])
		line(180+i,h-3+offset,180+3*i,56,0x3c2d33)
	for x: int in [166,191,179]:
		tower(x,34,5,rand(8,15),0x273934,0x3a6645,0x15392e)
		glow(x,24,11,GOLD,0.44)
	ellipse(180,44,7,8,0xffc464)
	rect(173,43,15,11,0xffdd80)
	glow(180,44,23,0xffbd56)
	road(52,180,0x184147,0x92bd7b)
	for i: int in 60:
		var x := rand(0,W)
		var y := rand(44,71)
		if abs(x-180)<30:
			continue
		rect(x,y,1,6,0x348271)
		ellipse(x,y,rand(1,3),1,0x53dba5)
		point(x,y-1,0xd0ffa1)
		glow(x,y,5,0x4bff99,0.55)
	hero(168,66)
	verge(INK,0x124036,0)

func bone() -> void:
	gradient(0x8c414a,0xffcc78)
	moon(253,20,13,0xffad56,0xfff6bd)
	clouds(0xdc8d58,20)
	ridge(37,11,0xa45946,0xc78455)
	skyline(43,136,191,0x6b3840,0x9b5541,0x612e3d)
	for x: int in range(W):
		var y := roundi(47+5*sin(x*0.04))
		rect(x,y,1,H,0xb4603f)
		rect(x,y,1,5,0xffc870)
		for offset: int in [10,18,24]:
			point(x,y+offset,0xec9a52)
	for i: int in 7:
		var x := 18 + i*18
		var h := 47-i*4
		for j: int in h:
			var bend := roundi(sin(float(j)/h*PI)*h*0.5)
			rect(x-bend,55-j,8-i,1,0x562935)
			rect(x-bend+6-i,55-j,2,1,0xffdaa0)
		rect(x,51,16,5,0x6c3135)
	ellipse(292,46,29,17,0x883f3d)
	ellipse(286,42,25,14,0xd9975b)
	ellipse(275,41,8,6,0x452437)
	ellipse(296,42,9,8,0x4e2834)
	rect(263,48,38,4,0x592638)
	for i: int in range(264,303,4):
		rect(i,49,2,rand(3,7),0xefbb71)
	for j: int in range(40):
		rect(296+j,35-j*0.69,2,10-j/4,0x73353d)
	for i: int in 64:
		rect(rand(0,W),rand(42,65),rand(2,18),1,0xde8e4f)
	hero(180,63)
	verge(0x462232,0x77343b,0)

func rift() -> void:
	gradient(0x0f0b25,0x865cb9)
	stars(0xbe9adc,270)
	moon(208,26,28,0xcd83ff,0x25173b)
	ring(208,26,28,0xebb6ff)
	ring(208,26,31,0xda7ac3,4)
	glow(190,5,30,0xdb85fa)
	for j: int in 16:
		var x := rand(5,355)
		var y := rand(14,65)
		if abs(x-183)<46:
			continue
		var width := rand(6,22)
		for i: int in range(width):
			rect(x-width+i+rand(-1,1),y+i,2*(width-i),1,0x281e49)
			rect(x-width+i,y+i,rand(2,6),1,0x443069)
		rect(x-width,y,width*2,2,0xd285ce)
		pillar_shard(x,y,rand(3,16))
	for j: int in range(18):
		rect(161+j*3,62-j*3,21,2,0x2c194e)
		rect(161+j*3,62-j*3,21,1,0xffc5e6)
	ellipse(163,68,41,7,0x1b1432)
	hero(162,62)
	verge(0x1a1232,0x371955,123)

func pillar_shard(x: int,y: int,h: int) -> void:
	rect(x-2,y-h,3,h,0x161532)
	rect(x-3,y-h,1,h,0x844eae)
	rect(x-2,y-h+3,3,2,0xdd79df)

func letter() -> void:
	gradient(0x180f1a,0x67332a)
	for y: int in [12,26,44,63]:
		rect(0,y,W,1,0x27141b)
	for i: int in 100:
		rect(rand(0,W),rand(0,H),rand(2,30),1,0x6a3529)
	for j: int in [92,186]:
		var side := -1 if j<180 else 1
		for x: int in 89:
			var u := j+x
			var shift := roundi(cos(PI*x/89)*3*side)
			rect(u,11+shift,1,59,0x28151f)
			rect(u,7+shift,1,57,0x84402b)
			rect(u,6+shift,1,55,0xca8849)
			rect(u,4+shift,1,54,0xf5cd8c)
			if x<8 or x>81:
				continue
			for y: int in range(12,52,5):
				if rand(0,7) != 1 and x<82-(y%4)*3:
					rect(u,y+shift+rand(0,1),1,rand(1,2),0x805134)
			if x==9:
				rect(u,11+shift,6,6,0xa43224)
	for i: int in [39,70]:
		ellipse(i,46,12,6,0xe4a751)
		rect(i-11,30,23,15,0xa75c2c)
		rect(i-7,30,12,16,0xeca851)
		ellipse(i,30,11,4,GOLD)
		ellipse(i,21,3,7,0xf4923f)
		ellipse(i,21,2,4,PEARL)
		glow(i,21,27,GOLD,0.93)
	for i: int in [301,332]:
		ellipse(i,42,15,13,0x24455d)
		ellipse(i,37,15,9,0x498ba2)
		ellipse(i,35,15,7,0xbcdbcd)
		ellipse(i,35,13,6,0x1a2d3c)
		rect(i-7,32,10,1,GOLD)
	for i: int in range(36):
		var x := 220+i
		var y := 45-i
		var width := roundi(sin(i*PI/36)*7)
		if i%8 != 0:
			rect(x-width,y,width*2,1,0xfdf1be)
	line(213,52,257,8,0xb47244)
	ellipse(196,49,7,6,0x902c27)
	ring(196,49,4,0xdf873e)
