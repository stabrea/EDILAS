extends RefCounted
## Garments use the same body profile for their seams, piping and embossed panels.
const MeshBuilder = preload("res://pilgrimage3d/hero_mesh.gd")
const Armor = preload("res://pilgrimage3d/hero_armor.gd")
const BODY := [
	[0.78,0.221,0.173],[0.875,0.204,0.153],[0.955,0.169,0.127],
	[1.045,0.159,0.124],[1.095,0.173,0.128],[1.21,0.196,0.144],
	[1.3,0.217,0.15],[1.36,0.225,0.137],[1.406,0.20,0.116],[1.445,0.089,0.082]]

static func build(g: MeshBuilder, look: Dictionary, detailed: bool, armor: String="") -> void:
	var outfit := int(look.get("outfit",0))
	var n := 24 if detailed else 12
	var torso: Array = []
	g.finish_type = MeshBuilder.WOOL
	if g.sleepwear:
		g.base = Color("c9b79c")
	for profile: Array in BODY:
		torso.append([profile[0],profile[1],profile[2],0.0,0.0])
	g.loft(torso,g.base,n,false)
	if g.sleepwear:
		_linen(g,n)
		return
	_skirt(g,outfit,n)
	if not armor.is_empty():
		Armor.torso(g,armor,detailed,_point)
	elif outfit == 2:
		_plate(g,n)
	elif outfit == 3:
		_stole(g,n)
	else:
		if outfit == 1:
			_jerkin(g,n)
		else:
			_travel_coat(g,detailed)
		_baldric(g,outfit,detailed)
	_belt(g,detailed)
	g.finish_type = MeshBuilder.WOOL
	_cowl(g,n)
	g.finish_type = MeshBuilder.BRASS
	_pin(g,int(look.get("pin",0)),detailed)

# A soft bound neck, a short split placket, and tucks at the hem.
static func _linen(g: MeshBuilder,n: int) -> void:
	var edge := g.base.darkened(0.19)
	g.loft([[1.424,0.155,0.107,0,0],[1.45,0.094,0.087,0,0],[1.461,0.084,0.081,0,0]],edge,n,false)
	g.loft([[0.777,0.224,0.176,0,0],[0.795,0.221,0.173,0,0]],edge,n,false)
	for side: float in [-1,1]:
		g.tube([_point(side*0.24,1.427,0.014),_point(side*0.067,1.39,0.007),
			_point(side*0.045,1.307,0.006)],[0.007,0.006,0.003],edge,5)
		for i in 3:
			var bottom: Array = []
			var ridge: Array = []
			for j in 5:
				var t := j*0.25
				var a := side*(0.34+i*0.36-0.18*t)
				var y := 0.79+t*(0.19+i*0.025)
				bottom.append(_point(a-0.09,y,0.002))
				ridge.append(_point(a,y,0.002+0.013*sin(PI*t)))
			_stitch(g,bottom,ridge,g.base.darkened(0.084))
	for y: float in [1.326,1.369]:
		g.ell(_point(0.0,y,0.009),Vector3(0.006,0.006,0.004),Color("845738"),Vector3.ZERO,6)

static func _point(angle: float,y: float,margin: float) -> Vector3:
	var a: Array = BODY[0]
	for b: Array in BODY:
		if b[0] > y:
			var f := clampf((y-a[0])/maxf(b[0]-a[0],0.001),0.0,1.0)
			var rx := lerpf(a[1],b[1],f)+margin
			var rz := lerpf(a[2],b[2],f)+margin
			return Vector3(rx*sin(angle),y,rz*cos(angle))
		a = b
	return Vector3(0.09*sin(angle),y,0.083*cos(angle))

static func _stitch(g:MeshBuilder,lo:Array,hi:Array,tint:Color) -> void:
	for i in lo.size()-1:
		g.quad(lo[i],lo[i+1],hi[i+1],hi[i],tint)

static func _travel_coat(g:MeshBuilder,detailed:bool) -> void:
	# Tension folds radiate away from the belt and fade toward the side seam.
	var slices := 8 if detailed else 4
	for side: float in [-1.0,1.0]:
		for fold in (3 if detailed else 2):
			var trough: Array = []
			var ridge: Array = []
			var fall: Array = []
			for j in slices+1:
				var t := float(j)/slices
				var a := side*(0.095+fold*0.18)+t*side
				var y := 1.031+0.023*fold+t*(0.033+fold*0.039)
				var height := sin(t*PI)
				trough.append(_point(a,y-0.009*height,0.0005))
				ridge.append(_point(a,y,0.001+height*0.007))
				fall.append(_point(a,y+0.019*height,0.0005))
			if side<0:
				trough.reverse()
				ridge.reverse()
				fall.reverse()
			_stitch(g,trough,ridge,g.base.darkened(0.18))
			_stitch(g,ridge,fall,g.base.lightened(0.038))
		# Stitched panels broaden at the shoulder and taper under the sash.
		var inner: Array = []
		var outer: Array = []
		for y: float in [1.03,1.095,1.21,1.30,1.36,1.40]:
			var curve := side*(0.43+(y-1.03)*1.23)
			inner.append(_point(curve,y,0.004))
			outer.append(_point(curve+side*0.43,y,0.004))
		_stitch(g,inner,outer,g.base.darkened(0.21))
		g.tube(inner,[0.002,0.003,0.004,0.004,0.004,0.001],g.base.lightened(0.15),4)
		if detailed:
			g.tube(outer,[0.0025],g.base.darkened(0.46),5)
			for j in 7:
				var y := 1.237+j*0.022
				var a := side*(0.48+(y-1.03)*1.23)
				g.tube([_point(a,y,0.006),_point(a+side*0.022,y+0.009,0.006)],[0.0018],g.gold,4)
	if not detailed:
		return
	var seam: Array = []
	for y: float in [1.012,1.045,1.095,1.21,1.30,1.36]:
		seam.append(_point(0,y,0.002))
	g.tube(seam,[0.003],g.base.darkened(0.28),5)
	for y: float in [1.05,1.106,1.28,1.33]:
		g.ell(_point(0,y,0.006),Vector3(0.008,0.008,0.005),g.gold,Vector3.ZERO,6)

static func _skirt(g:MeshBuilder,outfit:int,n:int) -> void:
	g.finish_type = MeshBuilder.IRON if outfit==2 else MeshBuilder.WOOL
	var upper: Array = []
	var hem: Array = []
	var border: Array = []
	var inset: Array = []
	var ripple: Array = []
	for i in n+1:
		var a := TAU*i/n
		var depth := 0.009+0.008*sin(a*8.0+0.65)
		var h := 0.77-0.026*cos(a*3.0)
		if outfit == 1:
			h = 0.76+0.055*sin(a+0.3)
		elif outfit == 2:
			h = 0.752+0.035*cos(a*4.0)
		elif outfit == 3:
			h = 0.715-0.07*cos(a*2.0)
		upper.append(_point(a,0.97,0.002))
		ripple.append(_point(a,0.875,depth*0.62))
		inset.append(_point(a,h+0.022,depth))
		border.append(_point(a,h+0.011,depth))
		hem.append(_point(a,h,depth))
	_stitch(g,hem,border,g.base.darkened(0.36))
	_stitch(g,border,inset,g.gold)
	for i in n:
		var tint := g.base.lightened(0.06) if i%4 == 0 else g.base.darkened(0.08)
		if outfit == 2:
			tint = g.metal.darkened(0.22 if i%2 else 0.4)
		g.quad(inset[i],inset[i+1],ripple[i+1],ripple[i],tint)
		g.quad(ripple[i],ripple[i+1],upper[i+1],upper[i],tint.darkened(0.04))
		# The hem repeats the elongated diamond on the pilgrim’s back.
		if i%3==1 or (n>12 and i%3==2):
			var a: Vector3 = inset[i]
			var b: Vector3 = inset[i+1]
			var middle := a.lerp(b,0.5)
			var outward := Vector3(middle.x,0,middle.z).normalized()*0.0025
			var peak := middle.lerp(ripple[i].lerp(ripple[i+1],0.5),0.41)
			var base := middle.lerp(peak,0.30)+outward
			var across := (b-a).normalized()*0.009
			g.quad(middle+outward,base+across,peak+outward,base-across,g.gold)

static func _plate(g:MeshBuilder,n:int) -> void:
	# Overlapping articulated lames under a keel-shaped breastplate.
	g.finish_type = MeshBuilder.IRON
	var previous: Array = []
	for j in 9:
		var row: Array = []
		for i in n+1:
			var a := TAU*i/n
			var rise := absf(sin(a))
			var h := float([1.01,1.05,1.063,1.12,1.135,1.16,1.176,1.31,1.4][j])
			var depth := float([0.011,0.004,0.017,0.006,0.018,0.008,0.025,0.022,0.01][j])
			row.append(_point(a,h+rise*(0.065 if j in [5,6] else 0.025),depth))
		if j > 0:
			var tint := g.metal.darkened(0.16 if j < 6 else 0.04)
			if j in [2,4,6]:
				tint = g.gold if j == 6 else g.metal.darkened(0.42)
			_stitch(g,previous,row,tint)
		previous = row
	for side: float in [-1.0,1.0]:
		g.tube([_point(0,1.18,0.028),_point(side*0.52,1.30,0.024),_point(side*0.79,1.39,0.014)],[0.004,0.006,0.005],g.gold,5)
		# Three angled facets on either side of a blued-steel keel.
		var heart := Vector3(0,1.241,0.178)
		for j in 3:
			var p := _point(side*(0.38+j*0.195),1.328+j*0.008,0.024)
			var q := _point(side*(0.54+j*0.195),1.334+j*0.008,0.024)
			var low := heart+Vector3(side*(0.024+j*0.035),-0.021*j,-0.002*j)
			var crest := (p+q)*0.5+Vector3(0,0.009,0.006)
			g.tri(low,p,crest,g.metal.darkened(0.34))
			g.tri(low,crest,q,g.metal.lightened(0.25))
			if n>12:
				g.tube([low,crest],[0.0001,0.003],g.gold,4)
	g.tube([Vector3(0,1.18,0.172),Vector3(0,1.31,0.175),Vector3(0,1.40,0.139)],[0.008,0.012,0.006],g.metal.lightened(0.28),5)

static func _jerkin(g:MeshBuilder,n:int) -> void:
	g.finish_type = MeshBuilder.HIDE
	g.loft([[1.01,0.17,0.135,0,0],[1.12,0.188,0.144,0,0],[1.27,0.226,0.164,0,0],[1.34,0.225,0.151,0,0],[1.37,0.175,0.119,0,0]],g.trim,n)
	for side: float in [-1.0,1.0]:
		var seam: Array = []
		for y: float in [1.03,1.1,1.23,1.34]:
			seam.append(_point(side*0.13,y,0.019))
		g.tube(seam,[0.005],g.trim.lightened(0.28),5)
	for j in 4:
		var y := 1.05+j*0.059
		g.tube([_point(-0.17,y,0.022),_point(0.17,y+0.022,0.022)],[0.005],g.gold.darkened(0.2),4)

static func _stole(g:MeshBuilder,n:int) -> void:
	for side: float in [-1.0,1.0]:
		var left: Array = []
		var right: Array = []
		for y: float in [0.665,0.82,0.89,0.99,1.08,1.2,1.3,1.36,1.41]:
			var a := side*(0.19+maxf(0,y-1.08)*1.36)
			var extra := 0.023 if y<0.9 else 0.011
			left.append(_point(a-0.18,y,extra))
			right.append(_point(a+0.18,y,extra))
		for j in left.size()-1:
			g.quad(left[j],right[j],right[j+1],left[j+1],Color("d8bd8b"))
		g.tube(left,[0.005],g.gold,4)
		g.tube(right,[0.005],g.gold.darkened(0.3),4)
		if n>12:
			for y: float in [0.713,0.778,0.843,1.05,1.125,1.2]:
				var a := side*(0.19+maxf(0,y-1.08)*1.36)
				var off := 0.025 if y<0.9 else 0.014
				g.quad(_point(a,y-0.029,off),_point(a+0.1,y,off),_point(a,y+0.029,off),_point(a-0.1,y,off),g.base)
	g.loft([[1.04,0.18,0.143,0,0],[1.086,0.18,0.147,0,0],[1.099,0.174,0.13,0,0]],g.scarf,n,false)

static func _baldric(g:MeshBuilder,outfit:int,detailed:bool) -> void:
	g.finish_type = MeshBuilder.HIDE
	var left: Array = []
	var right: Array = []
	var stitches: Array = []
	var count := 16 if detailed else 8
	for i in count+1:
		var h := float(i)/count
		var y := lerpf(0.959,1.41,h)
		var angle := lerpf(1.07,-0.86,h)
		var lift := 0.028 if outfit==1 else 0.011
		left.append(_point(angle-0.174,y,lift))
		right.append(_point(angle+0.174,y,lift))
		stitches.append(_point(angle-0.127,y,lift+0.002))
	for j in count:
		g.quad(left[j],right[j],right[j+1],left[j+1],g.trim.darkened(0.14))
		if detailed and j%2 == 0:
			g.tube([stitches[j],stitches[j].lerp(stitches[j+1],0.58)],[0.0018],g.gold,4)
	g.tube(left,[0.004],g.trim.lightened(0.14),5)
	g.tube(right,[0.004],g.trim.lightened(0.21),5)
	for i: int in [count*3>>3,count>>1]:
		g.tube([left[i]+Vector3.BACK*0.005,right[i]+Vector3.BACK*0.005],[0.006],g.gold,5)

static func _belt(g:MeshBuilder,detailed:bool) -> void:
	g.finish_type = MeshBuilder.HIDE
	var n := 24 if detailed else 12
	g.loft([[0.948,0.173,0.131,0,0],[0.958,0.193,0.148,0,0],[1.019,0.187,0.145,0,0],[1.027,0.164,0.131,0,0]],g.trim.darkened(0.28),n,false)
	if detailed:
		for y: float in [0.964,1.013]:
			g.loft([[y,0.193,0.149,0,0],[y+0.004,0.193,0.149,0,0]],g.trim.lightened(0.19),n,false)
	g.tube([Vector3(-0.041,0.962,0.157),Vector3(0.041,0.962,0.157),Vector3(0.041,1.015,0.157),Vector3(-0.041,1.015,0.157),Vector3(-0.041,0.962,0.157)],[0.007],g.gold,5)
	g.tube([Vector3(0.016,0.987,0.16),Vector3(0.053,0.987,0.16)],[0.004],g.gold,5)
	# Bellows pouch with folded flap and brass fastening.
	g.loft([[0.83,0.041,0.024,0.17,0.106],[0.847,0.068,0.046,0.17,0.106],[0.949,0.064,0.041,0.17,0.106],[0.979,0.039,0.026,0.17,0.106]],g.trim,8)
	g.loft([[0.897,0.04,0.032,0.17,0.128],[0.915,0.065,0.047,0.17,0.117],[0.965,0.062,0.041,0.17,0.116]],g.trim.lightened(0.12),8)
	g.ell(Vector3(0.17,0.917,0.163),Vector3(0.011,0.011,0.007),g.gold,Vector3.ZERO,6)
	if detailed:
		for x: float in [-0.128,-0.092,-0.066,0.065,0.092]:
			g.ell(_point(x*5.8,0.988,0.029),Vector3(0.006,0.006,0.005),g.gold,Vector3.ZERO,6)

static func _cowl(g:MeshBuilder,n:int) -> void:
	var previous: Array = []
	for j in 6:
		var row: Array = []
		for i in n+1:
			var a := TAU*i/n
			var dip := maxf(cos(a+0.21),0.0)
			var depth := float([0.136,0.173,0.16,0.151,0.146,0.068][j])
			var y := 1.415+0.015*j-(1.0-j/5.0)*(0.012*sin(3*a+j*0.6)+0.073*dip*dip)
			row.append(Vector3(sin(a)*depth,y,cos(a)*depth))
		if j>0:
			var tint: Color = [g.scarf,g.scarf.darkened(0.24),g.scarf,g.scarf.darkened(0.18),g.scarf.lightened(0.10),g.scarf.darkened(0.20)][j]
			_stitch(g,previous,row,tint)
		previous = row

static func _pin(g:MeshBuilder,kind:int,detailed:bool) -> void:
	var p := Vector3(-0.057,1.354,0.168)
	var gem := Color("70dad7") if kind==2 else g.gold
	if kind==0:
		g.ell(p,Vector3(0.023,0.023,0.012),g.gold,Vector3.ZERO,8)
		g.ell(p+Vector3.BACK*0.007,Vector3(0.014,0.014,0.01),g.trim,Vector3.ZERO,6)
	else:
		var spin := 0.58 if kind==1 else 0.0
		for j in 4:
			var a := TAU*j/4
			var b := TAU*(j+1)/4
			var u := Vector3(cos(a)*0.033,sin(a)*0.056,0).rotated(Vector3.BACK,spin)
			var v := Vector3(cos(b)*0.033,sin(b)*0.056,0).rotated(Vector3.BACK,spin)
			g.tri(p+u,p+v,p+Vector3.BACK*0.02,gem.darkened(j*0.1))
			g.tube([p+u,p+v],[0.004],g.gold,5)
		if detailed:
			g.ell(p+Vector3.BACK*0.019,Vector3(0.007,0.018,0.006),Color("fff6d3"),Vector3(0,0,spin),6)
