extends RefCounted
## Hand-local weapon surfaces. Positive Z follows the shaft. The striking
## face and cutting edge face down the hand's local Y axis.
const M = preload("res://pilgrimage3d/hero_mesh.gd")
const GRIP = preload("res://pilgrimage3d/hero_hands.gd").GRIP
const Z = Vector3.BACK
const Y = Vector3.UP
const X = Vector3.RIGHT
const ASH := Color("a36a39")
const LEATHER := Color("553126")
const BLUE := Color("34465b")
const RIM := Color("aec4cd")
const EDGE := Color("e3f2ee")
const COPPER := Color("bb763e")
const OXIDE := Color("1d5a54")

static func make(g:RefCounted,id:String,detailed:bool)->void:
	match id:
		"hammer":
			_shaft(g,-.34,.64,detailed)
			_hammer(g,detailed)
		"spear":
			_shaft(g,-.62,.89,detailed)
			_spear(g,detailed)
		"scythe":
			_shaft(g,-.39,.885,detailed)
			_scythe(g,detailed)
		"shield":_buckler(g,detailed)
		"whip":_lash(g,detailed)

static func _shaft(g:RefCounted,butt:float,top:float,detail:bool)->void:
	var n:=9 if detail else 6
	g.finish_type=M.HIDE
	g.tube([GRIP+Z*(butt+.024),GRIP,GRIP+Z*top],[.017,.015,.022],ASH,n)
	g.finish_type=M.IRON
	g.tube([GRIP+Z*butt,GRIP+Z*(butt+.025),GRIP+Z*(butt+.064)],[.009,.023,.021],BLUE,n)
	for z:float in [butt+.059,.13,top-.105]:
		var radius:=.024 if z!=.13 else .021
		g.tube([GRIP+Z*z,GRIP+Z*(z+.012)],[radius],g.gold,n)
	# Two-hand leather wrap. The seam is raised just above the hide.
	g.finish_type=M.HIDE
	var first:=maxf(butt+.072,-.43)
	g.tube([GRIP+Z*first,GRIP+Z*.13],[.019,.018],LEATHER,n)
	if detail:
		var seam: Array[Vector3]=[]
		for i in 37:
			var p:=Vector2.from_angle(i*TAU/6.)*.019
			seam.append(GRIP+Vector3(p.x,p.y,lerpf(first,.13,i/36.)))
		g.tube(seam,[.0016],COPPER,3)

static func _hammer(g:RefCounted,detail:bool)->void:
	var eye:=GRIP+.58*Z
	# Octagonal shoulders on the pein and a flat, chamfered striking face.
	var ring: Array[Vector3]=[]
	var k:=0
	for size:Vector3 in [Vector3(-.175,.047,.049),Vector3(-.166,.054,.056),Vector3(-.127,.054,.056),Vector3(-.111,.046,.046),Vector3(-.075,.039,.038),Vector3(-.052,.048,.051),Vector3(.041,.048,.051),Vector3(.119,.034,.013),Vector3(.128,.033,.008)]:
		var next: Array[Vector3]=[]
		for j in 8:
			var v:=Vector2.from_angle(TAU*(j+.5)/8.)/.92388
			next.append(eye+Vector3(v.x*size.y,size.x,v.y*size.z))
		g.finish_type=M.HONED if k in [0,1,8] else M.IRON
		for j in 8:
			if k!=0:
				var paint:Color=[RIM,EDGE,RIM,BLUE,BLUE,g.metal,BLUE,g.metal,EDGE][k]
				g.quad(ring[j-1],next[j-1],next[j],ring[j],paint.darkened(.06*(j%2)))
			if k==0:g.tri(eye+Y*size.x,next[j-1],next[j],RIM)
			elif k==8:g.tri(eye+Y*size.x,next[j],next[j-1],EDGE)
		k+=1
		ring=next
	for side:float in [-1.,1.]:
		var p:=eye+X*(.048*side)
		g.tube([p,p+.005*side*X],[.029,.025],g.gold,8)
		g.tube([p+.005*side*X,p+.007*side*X],[.018],OXIDE,4)
		if detail:
			for dz:float in [-.034,.034]:
				g.tube([p+Z*dz,p+Z*dz+X*(side*.005)],[.007,.004],RIM,6)
	g.tube([eye-.11*Z,eye-.049*Z],[.026,.034],BLUE,8)
	g.tube([eye-.098*Z,eye-.088*Z],[.03],g.gold,8)

static func _spear(g:RefCounted,detail:bool)->void:
	g.finish_type=M.IRON
	g.tube([GRIP+.80*Z,GRIP+.825*Z,GRIP+.899*Z],[.026,.032,.019],BLUE,8)
	g.tube([GRIP+.835*Z,GRIP+.85*Z],[.031],g.gold,8)
	# A central spine, leaf-shaped shoulders and two bright edges.
	for side:float in [-1.,1.]:
		var last: Array[Vector3]=[]
		for size:Vector3 in [Vector3(.87,.016,.016),Vector3(.921,.051,.016),Vector3(.968,.047,.014),Vector3(1.098,.019,.007),Vector3(1.16,.0003,.0002)]:
			var row: Array[Vector3]=[]
			for j in 5:
				var y:float=[-1.,-.75,0.,.75,1.][j]
				var depth:float=[0.,.44,1.,.44,0.][j]
				row.append(GRIP+Vector3(side*size.z*depth,y*size.y,size.x))
			if not last.is_empty():
				for j in 4:
					g.finish_type=M.HONED if j in [0,3] else M.IRON
					var tint:Color=[EDGE,g.metal,RIM,EDGE][j]
					if side>0:g.quad(last[j],last[j+1],row[j+1],row[j],tint)
					else:g.quad(last[j+1],last[j],row[j],row[j+1],tint)
			last=row
		if detail:
			var boss:=GRIP+Vector3(.016*side,0,.932)
			g.tube([boss,boss+X*.005*side],[.012,.008],g.gold,4)

static func _scythe(g:RefCounted,detail:bool)->void:
	var neck:=GRIP+.84*Z
	g.finish_type=M.IRON
	g.tube([neck-.099*Z,neck+.059*Z],[.033,.034],BLUE,8)
	g.tube([neck+.033*Z,neck+.048*Z],[.036],g.gold,8)
	g.tube([neck+.081*Y,neck], [.012,.03],COPPER,6)
	g.tube([neck-Z*.091,neck-Y*.143-Z*.025],[.012],g.gold,5)
	# Continuous curved spine, recessed web and honed concave edge.
	var steps:=16 if detail else 10
	for side:float in [-1.,1.]:
		var last: Array[Vector3]=[]
		for i in steps+1:
			var t:=float(i)/steps
			var spine:=neck+Vector3(0,-.64*t,.041+.042*t-.443*t*t)
			var width:=.098*(1.-t*t)+.0003
			var row:Array[Vector3]=[]
			for j in 5:
				var depth:float=[0.,.021,.012,.007,0.][j]
				var drop:float=[0.,.14,.27,.81,1.][j]
				row.append(spine+Vector3(depth*side*(1.-.96*t),0,-drop*width))
			if i>0:
				for j in 4:
					g.finish_type=M.HONED if j==3 else M.IRON
					var tint:Color=[BLUE,COPPER,g.metal,EDGE][j]
					if side>0:g.quad(last[j],row[j],row[j+1],last[j+1],tint)
					else:g.quad(last[j+1],row[j+1],row[j],last[j],tint)
			last=row
		var p:=neck+X*(side*.032)
		g.tube([p,p+side*X*.01],[.019,.014],g.gold,8)

static func _buckler(g:RefCounted,detail:bool)->void:
	var n:=24 if detail else 16
	g.finish_type=M.HIDE
	g.tube([GRIP-.096*Y,GRIP+.096*Y],[.017],LEATHER,8)
	for side:float in [-1.,1.]:
		var heel:=GRIP+Y*(side*.085)
		g.tube([heel,heel+.104*Z],[.018,.026],BLUE,6)
	var last: Array[Vector3]=[]
	var layer:=0
	# Hollow dish with shield boss, enameled bands and rolled rim.
	for section:Vector2 in [Vector2(0,.173),Vector2(.051,.155),Vector2(.077,.123),Vector2(.09,.121),Vector2(.245,.087),Vector2(.259,.084),Vector2(.28,.091),Vector2(.299,.073),Vector2(.294,.059),Vector2(.258,.064),Vector2(.091,.097),Vector2(0,.105)]:
		var row:Array[Vector3]=[]
		for i in n:
			var xy:=Vector2.from_angle(TAU*i/n)*section.x
			row.append(GRIP+Vector3(xy.x,xy.y,section.y))
		if layer>0:
			g.finish_type=M.HIDE if layer in [4,10,11] else M.IRON
			var tint:Color=[RIM,RIM,BLUE,g.gold,OXIDE,COPPER,BLUE,g.gold,BLUE,BLUE,ASH,BLUE][layer]
			for i in n:
				if layer==1:g.tri(last[i],row[i-1],row[i],tint)
				elif layer==11:g.tri(row[i],last[i],last[i-1],tint)
				else:g.quad(last[i-1],row[i-1],row[i],last[i],tint.darkened(.09*(i%2) if layer==4 else 0.))
		layer+=1
		last=row
	g.finish_type=M.BRASS
	for i in 8:
		var v:=Vector2.from_angle(TAU*i/8.)
		var ray:=Vector3(v.x,v.y,0.)
		var root:=GRIP+.09*ray+.122*Z
		var cross:=Z.cross(ray)*.028
		var tip:=GRIP+ray*(.242 if i%2==0 else .174)+Z*(.09 if i%2==0 else .106)
		g.tri(root-cross,tip,root+.013*Z,g.gold)
		g.tri(root+.013*Z,tip,root+cross,COPPER)
		var stud:=GRIP+.27*ray+.087*Z
		g.tube([stud,stud+.011*Z],[.009,.004],RIM,6 if detail else 4)

static func _lash(g:RefCounted,detail:bool)->void:
	g.finish_type=M.HIDE
	g.tube([GRIP-.11*Z,GRIP-.082*Z,GRIP+.17*Z,GRIP+.245*Z],[.009,.023,.016,.014],LEATHER,8)
	for z:float in [-.082,.108,.164]:
		g.tube([GRIP+Z*z,GRIP+Z*(z+.019)],[.023,.021],g.gold,8)
	var steps:=36 if detail else 22
	var cord:Array[Vector3]=[]
	var radius:Array[float]=[]
	for i in steps+1:
		var t:=float(i)/steps
		cord.append(GRIP+Vector3(.116*sin(TAU*t)*t,-.154*sin(1.51*PI*t)*t,.236+1.234*t))
		radius.append(.016-.013*t)
	g.tube(cord,radius,Color("783326"),6)
	var strands:=2 if detail else 1
	for k in strands:
		var braid:Array[Vector3]=[]
		var taper:Array[float]=[]
		for i in cord.size():
			var v:=Vector2.from_angle(i*TAU/5.+k*PI)
			braid.append(cord[i]+Vector3(v.x,v.y,0.)*radius[i])
			taper.append(radius[i]*.29)
		g.tube(braid,taper,Color("d77438") if k==0 else LEATHER,3)
	# Red thread on the fall makes the tip readable against rock.
	var tail:=cord[-1]
	g.tube([tail-.03*Z,tail,tail+.047*Z],[.005,.007,.001],Color("ffbe65"),5)
