extends RefCounted
## The street and the room share a single shell. All sections, including
## the door leaf, are in house coordinates. The caller provides the floor.
const Buildings = preload("res://pilgrimage3d/buildings.gd")
const Roof = preload("res://pilgrimage3d/street_roof.gd")
const F = Buildings.Finish
const HINGE := Vector3(-.79,0,5.56)
const OAK := Color("844a2e")
const LIMB := Color("4b3028")
const HONEY := Color("c38143")
const SOOT := Color("2d2530")
const BRASS := Color("d79841")
const IRON := Color("3b3940")
const IVORY := Color("ffe2a0")
const SIDES := [-1.0,1.0]

static var _models := {}

static func parts(kind: String) -> Dictionary:
	if kind != "shop" and kind != "tavern": kind = "home"
	if not _models.has(kind):
		if Buildings._finish == null: Buildings._materials()
		_models[kind] = House.new().build(kind, Buildings._finish)
	return _models[kind].duplicate()

class House extends Buildings.Builder:
	var style_id: String
	var paint: Color

	func build(kind: String, material: Material) -> Dictionary:
		style_id = kind
		style(kind,0,-1)
		eave = 3.8
		rise = 3.5
		paint = Color("355e50")
		if kind == "shop":
			eave = 3.7
			rise = 3.0
			paint = Color("23605f")
		elif kind == "tavern":
			eave = 4.0
			rise = 4.0
			paint = Color("8b2e36")
		var result := {}
		for side: int in 4:
			frame = Basis(Vector3.UP,side*PI*.5)
			var span := 7.5 if side%2 == 0 else 5.5
			if side == 0:
				_course(-span,-.79,5.5)
				_course(.79,span,5.5)
			else:
				_course(-span,span,13.0-span)
		result.Footing = section(material)
		for side: int in 4:
			frame = Basis(Vector3.UP,side*PI*.5)
			_elevation(side)
			result[["Front","East","Back","West"][side]] = section(material)
		frame = Basis.IDENTITY
		_leaf()
		result.Door = section(material)
		Roof.build(self,kind)
		result.Roof = section(material)
		return result

	# The bed runs below grade. Staggered blocks have individual bevels
	# only where exposed to weather. A continuous timber ties them together.
	func _course(left: float,right: float,z: float) -> void:
		var span := right-left
		var mid := (left+right)*.5
		box(Vector3(mid,.155,z),Vector3(span,.59,.29),Color("4b4040"),F.STONEWORK)
		for row: int in 2:
			var count := roundi(span/.60)
			var step := span/count
			var y := row*.235
			for i: int in range(-row,count):
				var x := maxf(left,left+(i+.5*row)*step)+.008
				var end := minf(right,left+(i+1+.5*row)*step)-.008
				var a := frame*Vector3(x,y-.027,z+.146)
				var b := frame*Vector3(end,y-.027,z+.146)
				var c := frame*Vector3(end-.007,y+.193,z+.146)
				var d := frame*Vector3(x+.009,y+.193,z+.146)
				var out := rng.randf_range(.026,.05)
				var p := a+frame*Vector3(.027,.019,out)
				var q := b+frame*Vector3(-.023,.019,out)
				var r := c+frame*Vector3(-.02,-.021,out)
				var t := d+frame*Vector3(.023,-.021,out)
				var col := Color("a4907d").lerp(Color("77727a"),rng.randf()).darkened(rng.randf()*.26)
				body.face(p,q,r,t,col.darkened(.09),col,F.STONEWORK)
				body.face(a,b,q,p,col.darkened(.35))
				body.face(b,c,r,q,col.darkened(.14))
				body.face(c,d,t,r,col.lightened(.07))
				body.face(d,a,p,t,col.darkened(.19))
		box(Vector3(mid,.49,z),Vector3(span,.154,.336),LIMB,F.WOOD)
		box(Vector3(mid,.565,z),Vector3(span,.046,.367),OAK,F.WOOD)

	func _elevation(side: int) -> void:
		var span := 7.5 if side%2 == 0 else 5.5
		var z := 13.0-span
		var front := side == 0
		var stations := [-7.42,-4.36,-1.36,1.36,4.36,7.42] if side%2 == 0 else [-5.42,-2.71,0.0,2.71,5.42]
		# End posts belong to the long walls. A return into the end grain
		# closes each corner without two coplanar faces on the same post.
		for i: int in stations.size():
			var x: float = stations[i]
			if side%2 == 1 and (i == 0 or i == stations.size()-1): continue
			box(Vector3(x,(eave+.54)*.5,z),Vector3(.205,eave-.54,.315),LIMB,F.WOOD)
			box(Vector3(x,.693,z),Vector3(.25,.215,.34),OAK,F.WOOD)
			box(Vector3(x,eave-.394,z),Vector3(.273,.128,.359),OAK,F.WOOD)
			flat(x-.052,(eave+.56)*.5,z+.158,.024,eave-.56,OAK,F.WOOD)
			for h: float in [.69,eave-.39]:
				facet(Vector3(x,h,z+.178),Vector3(.036,.036,.023),BRASS)
		box(Vector3(0,eave-.158,z),Vector3(2*span,.316,.38),LIMB,F.WOOD)
		box(Vector3(0,eave-.26,z),Vector3(2*span,.053,.413),HONEY,F.WOOD)
		for i: int in stations.size()-1:
			var x0: float = stations[i]
			var x1: float = stations[i+1]
			var center := (x0+x1)*.5
			if front and i==2:
				_entry()
				continue
			var color := plaster.lerp(IVORY,rng.randf()*.24)
			box(Vector3(center,(eave+.34)*.5,z),Vector3(x1-x0,eave-.64,.218),color,F.LIME)
			for s: float in SIDES:
				var post := center+s*((x1-x0)*.5-.05)
				# Rebated knees reach the tie beam on both faces.
				for out: float in SIDES:
					var depth := z+out*.108
					beam(Vector3(post,eave-1.07,depth),Vector3(post-s*.73,eave-.30,depth),.114,LIMB)
			var glazed := front or (side==2 and i in [0,1,3,4]) or (side%2==1 and i in [0,2])
			if glazed:
				var w := 1.24
				if front and style_id=="shop": w = 2.05
				if front and style_id=="tavern": w = 1.67
				_casement(center,1.795,z,w,1.55)
				if front and style_id=="home":
					_shutters(center,z)
					if i in [1,4]: _planter(center,z)
			else:
				for s: float in SIDES:
					beam(Vector3(center+s*1.23,.56,z+.105),Vector3(center-s*1.23,eave-.33,z+.105),.14,LIMB)
				box(Vector3(center,1.58,z-.109),Vector3(x1-x0,.13,.071),OAK,F.WOOD)
		if front:
			for s: float in SIDES:
				if style_id == "shop": _awning(4.36*s)
				if style_id == "tavern": _pennant(4.36*s)

	# One window with matching lights on both faces of the same wall.
	# The leading and the recessed upper lights cast their own shadows.
	func _casement(x: float,y: float,z: float,w: float,h: float) -> void:
		box(Vector3(x,y,z),Vector3(w+.16,h+.15,.254),SOOT,F.WOOD)
		var n := 3 if w>1.5 else 2
		for out: float in SIDES:
			var f := z+.131*out
			for i: int in n:
				var a := x+(-.5+float(i)/n)*w
				var b := a+w/n
				var l := frame*Vector3(a,y-h*.5,f)
				var r := frame*Vector3(b,y-h*.5,f)
				if out<0:
					var swap := l
					l = r
					r = swap
				var low := Color("b94d18").lerp(Color("ffae47"),rng.randf()*.6)
				glass.face(l,r,r+Vector3.UP*h,l+Vector3.UP*h,low,IVORY,F.GLASS)
				if i!=0: box(Vector3(a,y,f+.018*out),Vector3(.066,h,.063),LIMB,F.WOOD)
			if h>.7:
				box(Vector3(x,y+.19,f+.024*out),Vector3(w,.068,.061),LIMB,F.WOOD)
				box(Vector3(x,y-.264,f+.016*out),Vector3(w,.026,.035),IRON,F.METAL)
		for s: float in SIDES:
			box(Vector3(x+s*(w+.068)*.5,y,z),Vector3(.092,h+.122,.36),OAK,F.WOOD)
			box(Vector3(x,y+s*(h+.069)*.5,z),Vector3(w+.315,.118,.396),LIMB,F.WOOD)
			box(Vector3(x,y+s*(h+.115)*.5,z),Vector3(w+.36,.037,.42),HONEY,F.WOOD)

	func _shutters(x: float,z: float) -> void:
		for s: float in SIDES:
			var mid := x+s*1.04
			for i: int in 4:
				box(Vector3(mid+(i-1.5)*.149,1.795,z+.153),Vector3(.144,1.55,.074),paint.darkened(.05*(i%3)),F.WOOD)
			for y: float in [1.255,2.335]:
				box(Vector3(mid,y,z+.20),Vector3(.6,.093,.057),paint.lightened(.08),F.WOOD)
				for dx: float in SIDES:
					facet(Vector3(mid+dx*.238,y,z+.231),Vector3(.024,.024,.018),BRASS)
			beam(Vector3(mid-.242*s,1.28,z+.203),Vector3(mid+.242*s,2.306,z+.203),.07,paint)

	func _planter(x: float,z: float) -> void:
		box(Vector3(x,.815,z+.287),Vector3(1.53,.24,.331),OAK,F.WOOD)
		box(Vector3(x,.906,z+.287),Vector3(1.6,.073,.389),LIMB,F.WOOD)
		for s: float in SIDES:
			box(Vector3(x+s*.555,.80,z+.287),Vector3(.055,.276,.378),IRON,F.METAL)
			beam(Vector3(x+s*.555,.533,z+.114),Vector3(x+s*.555,.71,z+.411),.048,IRON)
		for i: int in 15:
			var root := Vector3(x-.69+.098*i,.936,z+rng.randf_range(.26,.439))
			for s: float in SIDES:
				var tip := root+Vector3(.088*s,rng.randf_range(-.08,.18),.125)
				var mid := (tip+root)*.5+Vector3.UP*.047
				var vein := Vector3(.038,.016,-.016*s)
				body.face(frame*root,frame*(mid-vein),frame*tip,frame*(mid+vein),Color("456433"),Color("94ab48"))
			var bud := root+Vector3(.014,rng.randf_range(.102,.244),.004)
			beam(root,bud,.015,Color("426535"))
			var hue: Color = [Color("da4b46"),IVORY,Color("f4ab32")][i%3]
			for j: int in 5:
				var angle := TAU*j/5.0
				facet(bud+Vector3(cos(angle),sin(angle),0)*.04,Vector3(.04,.041,.036),hue)
			facet(bud+Vector3.BACK*.029,Vector3.ONE*.027,BRASS)

	# Jamb inner faces and the lintel underside are the actual dimensions
	# of the walkable opening. All hanging furniture clears that opening.
	func _entry() -> void:
		for s: float in SIDES:
			box(Vector3(1.135*s,(eave+.36)*.5,5.5),Vector3(.45,eave-.66,.218),plaster,F.LIME)
			box(Vector3(.91*s,1.24,5.5),Vector3(.24,2.48,.383),LIMB,F.WOOD)
			box(Vector3(.911*s,.187,5.5),Vector3(.239,.374,.418),Color("75655a"),F.STONEWORK)
			box(Vector3(.92*s,2.298,5.5),Vector3(.26,.177,.449),OAK,F.WOOD)
			for y: float in [.397,2.399]:
				box(Vector3(.92*s,y,5.5),Vector3(.26,.05,.459),HONEY,F.WOOD)
			for x: float in [.831,.978]:
				flat(x*s,1.314,5.693,.022,1.778,OAK,F.WOOD)
			_lantern(s*1.355)
		box(Vector3(0,2.531,5.5),Vector3(2.27,.222,.44),LIMB,F.WOOD)
		box(Vector3(0,2.637,5.5),Vector3(2.405,.058,.506),HONEY,F.WOOD)
		box(Vector3(0,(eave+2.48)*.5,5.5),Vector3(1.86,eave-2.48,.225),plaster,F.LIME)
		_casement(0,2.994,5.5,1.83,.448)
		for h: float in [.434,1.98]:
			box(Vector3(-.854,h,HINGE.z),Vector3(.119,.174,.176),IRON,F.METAL)
		_crest()

	func _lantern(x: float) -> void:
		var p := Vector3(x,2.183,5.98)
		box(Vector3(x,2.51,5.692),Vector3(.14,.409,.119),IRON,F.METAL)
		beam(Vector3(x,2.43,5.688),Vector3(x,2.631,5.934),.05,IRON)
		box(Vector3(x,2.65,5.85),Vector3(.064,.073,.533),IRON,F.METAL)
		box(p+Vector3.UP*.383,Vector3(.046,.155,.046),BRASS,F.METAL)
		for s: float in SIDES:
			box(p+Vector3.UP*.217*s,Vector3(.315,.045,.315),BRASS,F.METAL)
			box(p+Vector3.UP*.259*s,Vector3(.255,.043,.255),SOOT,F.METAL)
		for i: int in 4:
			var r := Basis(Vector3.UP,i*PI*.5)
			var a := r*Vector3(-.118,0,.118)
			var b := r*Vector3(.118,0,.118)
			var h := Vector3.UP*.208
			glass.face(p+a-h,p+b-h,p+b+h,p+a+h,Color("ff9035"),IVORY,F.LAMP)
			beam(p+a-h,p+a+h,.034,IRON)
			body.triangle(p+a*1.39+Vector3.UP*.24,p+b*1.39+Vector3.UP*.24,p+Vector3.UP*.362,IRON,F.METAL)
		facet(p-Vector3.UP*.304,Vector3(.06,.095,.06),BRASS)

	func _crest() -> void:
		# A chased, suspended brass shield in front of the fanlight.
		var p := Vector3(0,3.024,5.999)
		for s: float in SIDES:
			box(Vector3(s*.223,3.353,5.803),Vector3(.051,.054,.531),IRON,F.METAL)
			box(Vector3(s*.223,3.285,p.z),Vector3(.033,.168,.033),BRASS,F.METAL)
		var points := [Vector2(0,-.408),Vector2(.258,-.289),Vector2(.377,-.111),
			Vector2(.377,.254),Vector2(0,.324),Vector2(-.377,.254),Vector2(-.377,-.111),Vector2(-.258,-.289)]
		for j: int in points.size():
			var a: Vector2 = points[j]
			var b: Vector2 = points[(j+1)%points.size()]
			var u := Vector3(a.x,a.y,0)
			var v := Vector3(b.x,b.y,0)
			var d := Vector3.FORWARD*.069
			body.triangle(p,p+u,p+v,paint,F.WOOD)
			body.triangle(p+d,p+d+v,p+d+u,LIMB,F.WOOD)
			body.face(p+u,p+d+u,p+d+v,p+v,LIMB,Color.TRANSPARENT,F.WOOD)
			beam(p+u,p+v,.038,BRASS)
		p.z += .03
		if style_id == "home":
			for i: int in 8:
				var a := i*TAU/8.0
				var r := Vector3(sin(a),cos(a),0)
				var side := Vector3(-r.y,r.x,0)*.045
				body.triangle(p+r*.1-side,p+r*(.2 if i%2 else .263),p+r*.1+side,BRASS,F.METAL)
			facet(p,Vector3(.122,.122,.065),IVORY)
		elif style_id == "tavern":
			box(p+Vector3(.132,-.018,0),Vector3(.183,.186,.03),BRASS,F.METAL)
			flat(.137,p.y-.018,p.z+.016,.094,.102,paint)
			box(p+Vector3(-.044,-.03,0),Vector3(.27,.315,.046),BRASS,F.METAL)
			for i: int in 3:
				facet(p+Vector3(-.144+i*.096,.129,.026),Vector3(.097,.092-.018*(i%2),.039),IVORY)
				flat(-.126+i*.081,p.y-.032,p.z+.025,.024,.188,IVORY)
			flat(-.044,p.y-.182,p.z+.028,.32,.037,IVORY)
		else:
			beam(p-Vector3.UP*.193,p+Vector3.UP*.162,.031,BRASS)
			beam(p+Vector3(-.203,.112,0),p+Vector3(.203,.112,0),.029,BRASS)
			for s: float in SIDES:
				var arm := p+Vector3(.17*s,.114,0)
				var pan := arm-Vector3.UP*.19
				for k: float in SIDES:
					beam(arm,pan+Vector3.RIGHT*.084*k,.011,IVORY)
				body.triangle(pan+Vector3.LEFT*.107,pan-Vector3.UP*.09,pan+Vector3.RIGHT*.107,BRASS,F.METAL)
			facet(p+Vector3.UP*.145,Vector3.ONE*.056,IVORY)
			box(p-Vector3.UP*.2,Vector3(.21,.032,.04),BRASS,F.METAL)

	func _leaf() -> void:
		# Two-sided oak planks, clinched iron straps, a through spindle
		# and matching pulls. The steel knuckles rotate at the hinge line.
		var z := HINGE.z
		box(Vector3(0,1.21,z),Vector3(1.56,2.393,.077),SOOT,F.WOOD)
		var stain := OAK.lightened(.042) if style_id=="home" else paint
		for i: int in 9:
			var x := float(i-4)*.173
			box(Vector3(x,1.21,z),Vector3(.168,2.381,.118),stain.darkened(rng.randf_range(.01,.19)),F.WOOD)
			flat(x-.068,1.21,z+.061,.012,2.367,stain.lightened(.06),F.WOOD)
		for y: float in [.434,1.98]:
			box(Vector3(-.757,y,z),Vector3(.082,.238,.145),IRON,F.METAL)
			box(Vector3(-.757,y,z),Vector3(.091,.038,.156),BRASS,F.METAL)
			box(Vector3(0,y,z-.087),Vector3(1.48,.167,.068),LIMB,F.WOOD)
			box(Vector3(-.302,y,z+.081),Vector3(.944,.089,.047),IRON,F.METAL)
			for s: float in SIDES:
				beam(Vector3(-.424,y,z+.081),Vector3(-.168,y+.13*s,z+.081),.044,IRON)
				facet(Vector3(-.151,y+.13*s,z+.081),Vector3(.048,.05,.029),BRASS)
			facet(Vector3(.174,y,z+.091),Vector3(.115,.09,.035),IRON)
			for x: float in [-.678,-.375,-.05,.174]:
				facet(Vector3(x,y,z+.122),Vector3(.028,.03,.022),BRASS)
		beam(Vector3(-.671,.49,z-.092),Vector3(.671,1.92,z-.092),.116,OAK)
		for s: float in SIDES:
			var p := Vector3(.516,1.174,z+.11*s)
			box(p,Vector3(.146,.267,.101),IRON,F.METAL)
			facet(p+Vector3.UP*.074,Vector3(.072,.07,.13),BRASS)
			var mid := p+Vector3(0,-.032,.102*s)
			for i: int in 14:
				var a := i*TAU/14.0
				var b := (i+1)*TAU/14.0
				beam(mid+Vector3(sin(a),cos(a),0)*.108,mid+Vector3(sin(b),cos(b),0)*.108,.028,BRASS)

	func _awning(x: float) -> void:
		# Continuous canvas with individual scalloped hems. Nothing
		# touches the pavement, leaving the street clear under the rail.
		for s: float in SIDES:
			var post := x+2.757*s
			beam(Vector3(post,2.223,5.656),Vector3(post,2.561,6.528),.059,OAK)
		beam(Vector3(x-2.857,2.59,6.517),Vector3(x+2.857,2.59,6.517),.057,IRON)
		var width := 5.727/15.0
		for i: int in 15:
			var left := x+width*(i-7.5)
			var step := Vector3.RIGHT*width
			var col := IVORY if i%2 else paint.lightened(.075)
			var top := Vector3(left,3.232,5.625)
			var bend := Vector3(left,3.036,6.147)
			var edge := Vector3(left,2.626,6.593)
			for pair: Array in [[top,bend],[bend,edge]]:
				var a: Vector3 = pair[0]
				var b: Vector3 = pair[1]
				body.face(b,b+step,a+step,a,col,col.darkened(.16))
				body.face(b+step,b,a,a+step,col.darkened(.34))
			for j: int in 6:
				var a := edge+step*j/6.0
				var b := a+step/6.0
				var l := a-Vector3.UP*(.124+.111*sin(j*PI/6.0))
				var r := b-Vector3.UP*(.124+.111*sin((j+1)*PI/6.0))
				body.face(l,r,b,a,col.darkened(.15),col)
				body.face(r,l,a,b,col.darkened(.28))
				var t := Vector3.BACK*.005
				body.face(l+t,r+t,r+t+Vector3.UP*.018,l+t+Vector3.UP*.018,BRASS)

	func _pennant(x: float) -> void:
		beam(Vector3(x-.423,3.094,5.821),Vector3(x+.423,3.094,5.821),.055,BRASS)
		beam(Vector3(x,3.094,5.58),Vector3(x,3.094,5.821),.084,IRON)
		for i: int in 8:
			var a := Vector3(x+(i-4)*.084,3.086,5.841)
			var b := a+Vector3.RIGHT*.084
			var u := a+Vector3(0,-1.78-.351*sin(i*PI/8.0),.039*sin(i*PI*.75))
			var v := b+Vector3(0,-1.78-.351*sin((i+1)*PI/8.0),.039*sin((i+1)*PI*.75))
			var cloth := BRASS if i in [0,7] else paint
			body.face(u,v,b,a,cloth,cloth.darkened(.21))
			body.face(v,u,a,b,cloth.darkened(.29))
		var p := Vector3(x,2.113,5.898)
		for s: float in SIDES:
			for k: float in SIDES:
				beam(p+Vector3(.18*s,0,0),p+Vector3(0,.345*k,0),.024,BRASS)
		facet(p,Vector3(.077,.169,.039),IVORY)
