extends RefCounted
## Shared, indexed contours from chin to crown. Millimetres in the neck frame.
## Each row sets height, half width, front, back, nose projection, socket depth
## and alar projection. The shallow socket continues behind the blinking lids.
const ROWS := [
	[-151,20,96,45,0,0,0],[-144,41,112,20,0,0,0],
	[-131,61,119,-9,0,0,0],[-116,78,118,-24,0,0,0],
	[-104,88,113,-44,0,0,0],[-89,96,117,-57,0,0,0],
	[-76,98,118,-69,1,0,0],[-63,100,118,-80,4,0,0],
	[-57,103,118,-88,16,0,6],[-51,105,118,-91,32,0,13],
	[-44,109,118,-96,38,0,10],[-37,112,118,-102,33,0,3],
	[-26,115,116,-109,27,0,0],[-18,116,114,-114,24,4,0],
	[-9,115,113,-118,19,8,0],[1,114,114,-121,12,8,0],
	[11,113,118,-123,7,1,0],[20,113,118,-125,3,-3,0],
	[30,114,119,-126,0,0,0],[49,114,118,-126,0,0,0],
	[70,110,112,-124,0,0,0],[89,103,98,-118,0,0,0],
	[116,79,71,-95,0,0,0],[137,44,30,-57,0,0,0],[145,2,-10,-12,0,0,0]]
# Horizontal coordinates and depth fractions, from the nasal ridge to nape.
const ARC := [[0,0],[0.066,0.001],[0.116,0.003],[0.162,0.005],[0.221,0.008],
	[0.31,0.015],[0.42,0.024],[0.53,0.038],[0.63,0.063],[0.73,0.093],
	[0.84,0.147],[0.93,0.23],[0.98,0.338],[1,0.46],[0.96,0.63],
	[0.82,0.81],[0.59,0.93],[0.32,0.98],[0,1]]
const DISTANT_ROWS := [0,2,5,7,10,13,14,17,20,24]
const DISTANT_ARC := [0,2,4,6,9,12,15,18]
const FIELD_ROWS := [0,2,5,7,9,10,13,14,17,20,22,24]
const TOWN_ROWS := [0,2,3,4,5,6,7,8,9,10,12,13,14,15,16,17,19,20,22,24]
const TOWN_ARC := [0,1,3,4,5,6,8,9,10,11,13,15,18]
const FIELD_ARC := [0,2,4,6,8,10,13,15,18]

static func _falloff(d: float) -> float:
	return exp(-d*d)

static func build(g: RefCounted, skin: Color, hair: Color, jaw: float, detail: bool, hood: bool, age: float, town:=false, distant:=false) -> void:
	var levels := range(ROWS.size()) if detail else (TOWN_ROWS if town else FIELD_ROWS)
	var cols := range(ARC.size()) if detail else (TOWN_ARC if town else FIELD_ARC)
	if distant:
		levels = DISTANT_ROWS
		cols = DISTANT_ARC
	var n := 2*(cols.size()-1)
	var start: int = g._verts.size()
	for j in levels:
		var row: Array = ROWS[j]
		var y: float = row[0]
		var width: float = row[1]*lerpf(jaw,1,smoothstep(-104,-35,y))
		for k in n:
			var a: Array = ARC[cols[mini(k,n-k)]]
			var x: float = width*a[0]
			var z := lerpf(row[2],row[3],a[1])
			var tint := skin
			if a[1]<0.46:
				var socket := _falloff((x-45)/29)
				var ridge := _falloff(x/(12.5+3.0*_falloff((y+45)/11)))
				var wing := _falloff((x-19)/7.5)
				var cheek := _falloff((x-68)/30)*_falloff((y+34)/19)
				# Model the plane under the cheekbone, folds alongside the nose,
				# the dip below the lip and two ridges framing the philtrum.
				var hollow := _falloff((x-76)/28)*_falloff((y+78)/32)
				var fold := _falloff((x-32+(y+68)*.39)/8.5)*_falloff((y+67)/21)
				var chin := _falloff(x/43)*_falloff((y+128)/13)
				var philtrum := _falloff((x-8)/5)*_falloff((y+68)/11)
				var brow := _falloff((x-42)/37)*_falloff((y-16)/10)
				var muzzle := _falloff(x/38)*_falloff((y+84)/18)
				z += -5.65*hollow-(2.2+age*2.0)*fold+2.8*chin+2.1*philtrum+2.9*brow+1.8*muzzle
				tint = tint.darkened(.073*hollow+.087*fold+.12*smoothstep(79,113,x))
				z += row[4]*ridge + row[6]*wing - row[5]*socket + 4.6*cheek
				var orbit := socket*_falloff((y+4)/18)
				var flush := 0.16*cheek + 0.17*_falloff((y+48)/13)*(ridge+wing)
				tint = tint.lerp(Color(tint.r*1.05,tint.g*0.59,tint.b*0.7),flush)
				tint = tint.darkened(orbit*(0.31+age*0.1)+0.19*_falloff((y+59)/6)*_falloff(x/25))
				if hood:
					tint = tint.lerp(Color("#251b35"),0.15+0.41*smoothstep(-35,72,y)+0.15*smoothstep(70,105,x))
			if y>85:
				tint = hair.darkened(0.2)
			elif y < -105:
				tint = tint.darkened(0.19*smoothstep(105,151,-y))
			g._v(Vector3(x if k<=n/2 else -x,y,z)*0.001,Vector3.ZERO,tint)
	# Central differences preserve continuity over the midline and cheekbones.
	var points: PackedVector3Array = g._verts
	for j in levels.size():
		for k in n:
			var i := start+j*n+k
			var right := start+j*n+(k+1)%n
			var left := start+j*n+(k+n-1)%n
			var up := i+n if j<levels.size()-1 else i
			var down := i-n if j>0 else i
			g._normals[i] = (points[right]-points[left]).cross(points[up]-points[down]).normalized()
			if j>0:
				g._face(i-n,right-n,right)
				g._face(i-n,right,i)

# Socket span and lid curve are shared by both LODs and the blink key.
const INNER := 23.0
const WIDTH := 44.0
const CENTER := 45.0

static func lash(u: float, top: bool) -> float:
	var arch:=4.0*u*(1.0-u)
	return -11.0+3.3*u + arch*(8.2-3.4*(u-.5) if top else -5.35-2.45*(u-.5))

static func _eye(s: int, x: float, y: float, lift: float) -> Vector3:
	var dx:=x-CENTER
	return Vector3(s*x,y,117.4-.25*dx-.016*dx*dx-.016*(y+9)*(y+9)+lift)*.001

static func _normal(s: int,x: float,y: float) -> Vector3:
	return Vector3(s*(.25+.032*(x-CENTER)),.032*(y+9),1).normalized()

# A dark limbal ring, upper-lid shadow, lower iris light and a single
# reflection shared by both eyes. Even the glint clips under the lid.
static func _disc(g: RefCounted,s: int,center: Vector2,r: float,h: float,tint: Color,n: int,iris:bool=false) -> void:
	var first: int = g._verts.size()
	g._v(_eye(s,center.x,center.y,h+.29),_normal(s,center.x,center.y),tint)
	for j in n:
		var p := center+Vector2.from_angle(TAU*j/n)*r
		var u := (p.x-INNER)/WIDTH
		p.y = clampf(p.y,lash(u,false)+.1,lash(u,true)-.1)
		var color := tint
		if iris:
			color = tint.lightened(.18*smoothstep(-8,-16,p.y)).darkened(.48*smoothstep(-10,-2,p.y))
			color = color.darkened(.07*(j%2))
		g._v(_eye(s,p.x,p.y,h),_normal(s,p.x,p.y),color)
		var next := first+1+(j+1)%n
		if s>0:g._face(first,first+1+j,next)
		else:g._face(first,next,first+1+j)

static func _strip(g: RefCounted,s: int) -> void:
	var i: int = g._verts.size()-4
	if s>0:
		g._face(i,i+2,i+3)
		g._face(i,i+3,i+1)
	else:
		g._face(i,i+3,i+2)
		g._face(i,i+1,i+3)

static func eye(g: RefCounted,s: int,skin: Color,hair: Color,hood: bool,detail: bool,parts: Array) -> void:
	var ink := Color("241b23")
	var pearl := Color("d9b57c") if hood else Color("c4b8ae")
	var steps := 14 if detail else 5
	parts.append(g._verts.size())
	for band in 2 if detail else 1:
		for j in steps+1:
			var u:=float(j)/steps
			var x:=INNER+WIDTH*u
			var bow:=4*u*(1-u)
			for k in 2:
				var f:=(k+band)*.5 if detail else float(k)
				var y:=lerpf(lash(u,false),lash(u,true),f)
				var tint:=pearl.darkened(.37*pow(f,3)+.21*(1-bow))
				tint=tint.lerp(skin.darkened(.35),.79*(1.0-smoothstep(.02,.2,u)))
				g._v(_eye(s,x,y,0),_normal(s,x,y),tint)
			if j>0:_strip(g,s)
	parts.append(g._verts.size())
	for top: bool in [false,true]:
		for j in steps+1:
			var u:=float(j)/steps
			var x:=INNER+WIDTH*u
			var bow:=4*u*(1-u)
			var y:=lash(u,top)
			var width:=(.3+1.85*bow+.85*u) if top else (.15+.85*bow)
			var tint:=ink.lerp(skin,.38*(1.0-u)) if top else skin.lerp(ink,.43)
			for k in 2:
				var edge:=y+width*(k-.25)
				g._v(_eye(s,x,edge,2.8),_normal(s,x,edge),tint)
			if j>0:_strip(g,s)
	parts.append(g._verts.size())
	var center:=Vector2(CENTER-.8,-8.0)
	var n:=20 if detail else 7
	_disc(g,s,center,9.25,1.22,ink,n)
	_disc(g,s,center,7.85,1.94,Color("e1a024") if hood else Color("965329"),n,true)
	_disc(g,s,center,4.1,2.42,Color("432720") if hood else Color("16131c"),13 if detail else 6)
	if detail and hood:_disc(g,s,center,1.85,2.93,Color("fff2ad"),8)
	_disc(g,s,center+Vector2(-3.1*s,3.1),1.52,3.2,Color("fff9eb"),6 if detail else 4)
	parts.append(g._verts.size())
	# A straighter lower brow hugs the frontal ridge. The outer third
	# extends beyond the eye, turning back into the temple.
	for j in steps+1:
		var u:=float(j)/steps
		var x:=17+66*u
		var y:=9.0+8.5*sin(u*2.65)-6.5*pow(u,4)+s*.9
		var z:=128-.0032*x*x-7*pow(u,7)
		var width:=(4.9+1.4*sin(u*PI))*(.47+.53*smoothstep(0,.13,u))*(1-smoothstep(.51,1,u))
		for sign_y: float in [-1,1]:
			var edge:=y+sign_y*(width+.46*sin(j*2.8)*sin(PI*u))
			g._v(Vector3(s*x,edge,z)*.001,Vector3(s*x*.006,0,1).normalized(),hair.lerp(ink,.63-sign_y*.16).lerp(skin,.17*maxf(sign_y,0)))
		if j>0:_strip(g,s)
	parts.append(g._verts.size())
	for top: bool in [false,true]:
		for j in steps+1:
			var u:=float(j)/steps
			var x:=INNER+WIDTH*u
			var bow:=4*u*(1-u)
			var y:=lash(u,top)
			var rim:=_eye(s,x,y,.9)
			var edge:=_eye(s,x,y+(13 if top else -10)*bow,-6.3)
			var normal:=_normal(s,x,y+(14 if top else -11))
			g._v(rim,normal,skin.darkened(.30 if top else .13))
			g._v(edge,_normal(s,x,y),skin.darkened(.21 if top else .09))
			if j>0:_strip(g,s if top else -s)
	parts.append(g._verts.size())
