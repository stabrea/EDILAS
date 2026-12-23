extends RefCounted
## Shared, indexed contours from chin to crown. Millimetres in the neck frame.
## Each row sets height, half width, front, back, nose projection, socket depth
## and alar projection. The shallow socket continues behind the blinking lids.
const ROWS := [
	[-151,27,99,39,0,0,0],[-143,47,112,8,0,0,0],
	[-130,64,118,-13,0,0,0],[-114,79,117,-31,0,0,0],
	[-103,89,114,-44,0,0,0],[-89,96,118,-58,0,0,0],
	[-76,101,118,-70,1,0,0],[-63,106,118,-82,3,0,0],
	[-57,109,118,-88,14,0,6],[-51,111,118,-91,26,0,11],
	[-44,114,118,-96,32,-1,9],[-37,116,118,-102,31,-2,2],
	[-26,118,117,-109,24,-1,0],[-18,119,115,-114,20,3,0],
	[-9,119,114,-118,16,6,0],[1,117,115,-121,10,5,0],
	[11,116,117,-123,5,1,0],[20,117,119,-125,2,-2,0],
	[30,118,119,-126,0,0,0],[49,118,118,-126,0,0,0],
	[70,115,112,-124,0,0,0],[89,107,98,-118,0,0,0],
	[116,82,71,-95,0,0,0],[137,46,30,-57,0,0,0],[145,2,-10,-12,0,0,0]]
# Horizontal coordinates and depth fractions, from the nasal ridge to nape.
const ARC := [[0,0],[0.066,0.001],[0.116,0.003],[0.162,0.005],[0.221,0.008],
	[0.31,0.015],[0.42,0.024],[0.53,0.038],[0.63,0.063],[0.73,0.093],
	[0.84,0.147],[0.93,0.23],[0.98,0.338],[1,0.46],[0.96,0.63],
	[0.82,0.81],[0.59,0.93],[0.32,0.98],[0,1]]
const FIELD_ROWS := [0,2,5,7,10,14,17,20,22,24]
const FIELD_ARC := [0,2,4,6,8,10,13,15,18]

static func _falloff(d: float) -> float:
	return exp(-d*d)

static func build(g: RefCounted, skin: Color, hair: Color, jaw: float, detail: bool, hood: bool, age: float) -> void:
	var levels := range(ROWS.size()) if detail else FIELD_ROWS
	var cols := range(ARC.size()) if detail else FIELD_ARC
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
				var socket := _falloff((x-49)/36)
				var ridge := _falloff(x/12.8)
				var wing := _falloff((x-17)/7)
				var cheek := _falloff((x-66)/28)*_falloff((y+36)/22)
				z += row[4]*ridge + row[6]*wing - row[5]*socket + 4.1*cheek
				var orbit := socket*_falloff((y+4)/18)
				var flush := 0.24*cheek + 0.17*_falloff((y+48)/13)*(ridge+wing)
				tint = tint.lerp(Color(tint.r*1.05,tint.g*0.59,tint.b*0.7),flush)
				tint = tint.darkened(orbit*(0.26+age*0.1)+0.19*_falloff((y+59)/6)*_falloff(x/25))
				if hood:
					tint = tint.lerp(Color("#251b35"),0.15+0.41*smoothstep(-35,72,y)+0.15*smoothstep(70,105,x))
			if y>70:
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

# Ellipsoid caps follow the tilt of each socket. Discs stop at the lash line.
static func _eye(s: int, x: float, y: float, lift: float) -> Vector3:
	var dx := x-49
	return Vector3(s*x,y,116.5-0.235*dx-0.011*dx*dx-0.012*(y+8)*(y+8)+lift)*0.001

static func _normal(s: int,x: float,y: float) -> Vector3:
	return Vector3(s*(0.235+0.022*(x-49)),0.024*(y+8),1).normalized()

static func _disc(g: RefCounted,s: int,center: Vector2,r: float,h: float,tint: Color,n: int) -> void:
	var first: int = g._verts.size()
	g._v(_eye(s,center.x,center.y,h+0.38),_normal(s,center.x,center.y),tint)
	for j in n:
		var p := center+Vector2.from_angle(TAU*j/n)*r
		var u := (p.x-22)/55
		var mid := -11+5*u
		var bow := 4*u*(1-u)
		p.y = clampf(p.y,mid-7.9*bow,mid+10.6*bow)
		var color := tint.darkened(0.24*smoothstep(-10,2,p.y)) if r>7 else tint
		g._v(_eye(s,p.x,p.y,h),_normal(s,p.x,p.y),color)
		var next := first+1+(j+1)%n
		if s>0:
			g._face(first,first+1+j,next)
		else:
			g._face(first,next,first+1+j)

static func _strip(g: RefCounted,s: int) -> void:
	var i: int = g._verts.size()-4
	if s>0:
		g._face(i,i+2,i+3)
		g._face(i,i+3,i+1)
	else:
		g._face(i,i+3,i+2)
		g._face(i,i+1,i+3)

static func eye(g: RefCounted,s: int,skin: Color,hair: Color,hood: bool,detail: bool,parts: Array) -> void:
	var ink := Color("#271920")
	var pearl := Color("#f2b65d") if hood else Color("#f4e1cd")
	var steps := 12 if detail else 5
	parts.append(g._verts.size())
	for band in 2 if detail else 1:
		for j in steps+1:
			var u := float(j)/steps
			var x := 22+55*u
			var bow := 4*u*(1-u)
			for k in 2:
				var f := (k+band)*0.5 if detail else float(k)
				var y := -11+5*u+lerpf(-8.0,11.0,f)*bow
				var tint := pearl.darkened(0.24*pow(f,3)+0.19*(1-bow))
				g._v(_eye(s,x,y,0),_normal(s,x,y),tint)
			if j>0:_strip(g,s)
	parts.append(g._verts.size())
	for top: bool in [false,true]:
		for j in steps+1:
			var u := float(j)/steps
			var x := 22+55*u
			var bow := 4*u*(1-u)
			var y := -11+5*u+(11.0 if top else -8.0)*bow
			var width := (0.6+2.8*bow+0.65*u) if top else (0.5+1.3*bow)
			var tint := ink if top else skin.lerp(ink,0.62)
			for k in 2:
				var edge := y+width*(k-0.25)
				g._v(_eye(s,x,edge,3.1),_normal(s,x,edge),tint)
			if j>0:_strip(g,s)
	parts.append(g._verts.size())
	var center := Vector2(48,-7.8)
	var n := 18 if detail else 8
	_disc(g,s,center,11.4,1.4,Color("#713916") if hood else ink,n)
	if detail:
		_disc(g,s,center,9.6,2.1,Color("#ffb331") if hood else Color("#a96832"),n)
		_disc(g,s,center,6.1,2.65,Color("#fff1b1") if hood else Color("#201621"),14)
	_disc(g,s,center+Vector2(-3.2*s,3.4),2.35,3.6,Color("#fff9eb"),7 if detail else 4)
	parts.append(g._verts.size())
	# Arched brows taper to the temple. Lighter tips catch the key light.
	for j in steps+1:
		var u := float(j)/steps
		var x := 21+68*u
		var y := 15+9*sin(u*2.78)-6*pow(u,4)+s*0.9
		var z := 123-0.0026*x*x-11*pow(u,6)
		var width := (3.1+2.2*sin(u*PI))*(1-smoothstep(0.59,1,u))
		for sign_y: float in [-1,1]:
			g._v(Vector3(s*x,y+sign_y*width,z)*0.001,Vector3(s*x*0.008,0,1).normalized(),hair.lerp(ink,0.5-sign_y*0.13))
		if j>0:_strip(g,s)
	parts.append(g._verts.size())

	# Lid margins travel with the lashes. Their recessed outer edges stay
	# anchored to the cheek and orbital ridge as the eye closes.
	for top: bool in [false,true]:
		for j in steps+1:
			var u := float(j)/steps
			var x := 22+55*u
			var bow := 4*u*(1-u)
			var y := -11+5*u+(11.0 if top else -8.0)*bow
			var rim := _eye(s,x,y,1.3)
			var edge := _eye(s,x,y+(14 if top else -11)*bow,-6)
			var normal := _normal(s,x,y+(14 if top else -12))
			g._v(rim,normal,skin.darkened(0.23 if top else 0.12))
			g._v(edge,_normal(s,x,y),skin.darkened(0.11 if top else 0.05))
			if j>0:_strip(g,s if top else -s)
	parts.append(g._verts.size())
