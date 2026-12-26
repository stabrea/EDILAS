extends RefCounted
## Rest contours in millimetres from the shoulder or hip, down the limb.
## Each row is distance, half-width, depth at front and back, lateral shift.
const G = preload("res://pilgrimage3d/hero_mesh.gd")
const ARM := [
	[-52,48,59,59,-22],[-18,78,85,83,-6],[27,85,91,96,1],
	[72,83,85,91,4],[119,76,77,83,3],[152,72,77,78,0],
	[185,70,81,74,0],[224,65,72,71,-1],[250,61,63,67,-2],
	[271,59,57,62,-2],[284,58,49,61,-2],[296,56,46,63,-1],
	[307,55,48,65,0],[320,54,50,60,1],[345,58,59,62,2],
	[372,63,66,66,3],[401,61,66,63,2],[447,55,59,55,1],
	[504,45,48,47,0],[547,37,41,41,0],[567,33,34,36,0],[580,25,30,30,0]]
const LEG := [
	[-60,81,99,111,-7],[2,99,100,129,-4],[65,101,104,136,-1],
	[110,100,111,124,1],[158,96,109,112,2],[211,91,106,102,2],
	[255,86,100,94,0],[288,79,90,85,-1],[323,74,87,78,-1],
	[352,72,84,74,-2],[380,70,80,64,-2],[398,69,78,60,-1],
	[416,69,78,62,0],[434,67,71,64,1],[452,64,66,69,1],
	[484,68,65,78,2],[520,73,66,86,2],[554,76,68,94,2],
	[588,75,69,92,1],[631,68,66,84,-2],[681,59,61,76,-3],
	[731,54,57,67,-2],[779,54,61,62,-1],[811,55,62,60,0],[833,53,58,57,0]]
# Only the tucked part of each trouser leg sits under the linen shirt.
# Its cross section follows the cut of the hem and clears the narrower waist.
const TUCK := [
	[75,48,57,59,-18],[94,57,68,70,-15],[116,66,78,79,-12],
	[140,72,84,88,-10],[165,79,94,96,-7],[211,90,104,102,-1]]
const ARM_FIELD := [0,2,4,6,8,10,12,13,15,17,19,21]
const LEG_FIELD := [0,2,4,6,8,10,12,14,15,17,19,21,23,24]
var _geo := G.new()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()

func finish() -> ArrayMesh:
	return _geo.finish(_bones,_weights)

func _weight(a: int,b: int,mix: float,c:=0,bias:=0.0) -> void:
	_bones.append(a)
	_bones.append(b)
	_bones.append(c)
	_bones.append(0)
	_weights.append(1.0-mix-bias)
	_weights.append(mix)
	_weights.append(bias)
	_weights.append(0.0)

func shirt(cut: Mesh,frame: Transform3D,chest: int,pelvis: int,limbs: Array,linen: bool) -> void:
	var data := cut.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var normal_frame := frame.basis.inverse().transposed()
	_geo._indices = data[Mesh.ARRAY_INDEX]
	_geo._colors = data[Mesh.ARRAY_COLOR]
	_geo._finish_uv = data[Mesh.ARRAY_TEX_UV]
	for i in points.size():
		var p := points[i]
		_geo._verts.append(frame*p)
		_geo._normals.append((normal_frame*normal[i]).normalized())
		var side := 0 if p.x<0.0 else 2
		if p.y<0.95:
			# Give the front of the skirt to the advancing knee, keeping
			# the belt and pouch clear of the upper leg.
			var free := smoothstep(0.944,0.736,p.y)
			var right := smoothstep(-0.063,0.063,p.x)
			var hem := free*lerpf(0.12,0.61,smoothstep(-0.153,0.124,p.z))
			if linen:
				hem = 0.76*smoothstep(0.924,0.777,p.y)
			_weight(pelvis,limbs[1].proximal,hem*(1.0-right),limbs[3].proximal,hem*right)
		elif p.y<1.2:
			_weight(chest,pelvis,1.0-smoothstep(0.95,1.18,p.y))
		else:
			var pull := 0.26*smoothstep(0.123,0.224,absf(p.x))*smoothstep(1.23,1.35,p.y)
			_weight(chest,limbs[side].proximal,pull)

func _attach(link: RefCounted,h: float,front: float) -> void:
	var arm: bool = link.arm
	var hinge := -1000.0*float(link.elbow)
	var tip := hinge-1000.0*float(link.wrist)
	var fold := front if arm else -front
	var span := (71.0 if arm else 92.0)*(1.0+0.25*fold)
	if h<75:
		_weight(link.proximal,link.socket,0.76*(1.0-smoothstep(-51,75,h)))
	elif h<hinge:
		var mid := 1.0-smoothstep(0.0,span,hinge-h)
		var belly := 1.0-smoothstep(0.03,0.42,absf(h/hinge-0.58))
		_weight(link.proximal,link.hinge,mid,link.muscle,belly*(1.0-mid)*(0.58+0.42*front))
	else:
		var mid := 1.0-smoothstep(0.0,span,h-hinge)
		var wrist := 0.64*smoothstep(tip-38,tip+12,h)
		_weight(link.distal,link.hinge,mid,link.end,wrist)

func limb(colors: G,look: Dictionary,detail: bool,link: RefCounted) -> void:
	var arm: bool = link.arm
	var rows := ARM if arm else LEG
	var levels := range(rows.size()) if detail else (ARM_FIELD if arm else LEG_FIELD)
	var n := 16 if detail else 8
	var origin: Vector3 = link.origin
	var side := signf(origin.x)
	var wool := colors.base.darkened(0.14) if arm else Color("43352b" if look.outfit==1 else "323043")
	var boot := colors.metal.darkened(0.22) if look.outfit==2 else colors.trim.darkened(0.21)
	if colors.sleepwear:
		wool = colors.base if arm else Color("615651")
		boot = wool
	var start := _geo._verts.size()
	_geo.finish_type = G.WOOL
	for row_id: int in levels:
		var row: Array = rows[row_id]
		if colors.sleepwear and not arm and row_id<TUCK.size():
			row = TUCK[row_id]
		var h := float(row[0])
		var calf := not arm and h>=484
		if calf and not colors.sleepwear and _geo.finish_type==G.WOOL:
			# Duplicate the seam under the boot rim. Both copies keep
			# identical weights, but the two fabrics have distinct UVs.
			_join(start,n,(_geo._verts.size()-start)/n,true,false)
			start = _geo._verts.size()
			_geo.finish_type = G.IRON if look.outfit==2 else G.HIDE
			for i in range(start-n,start):
				_geo._v(_geo._verts[i],Vector3.ZERO,boot)
				for k in 4:
					_bones.append(_bones[i*4+k])
					_weights.append(_weights[i*4+k])
		for j in n:
			var a := TAU*j/n
			var x := cos(a)
			var f := sin(a)
			var width := float(row[1])
			var back := float(row[3])
			var z := lerpf(-back,row[2],(1.0+f)*0.5)
			# Offset the triceps and outer quadriceps from the front mass.
			# Stagger the two heads of the calf down the medial edge.
			var outside := x*side
			var ridge := sin(3*a+side*h*0.008)
			var depth := 0.018*ridge
			if calf:
				depth += 0.068*maxf(-f,0.0)*sin(4*a+0.53*side)
			elif arm:
				depth += 0.046*outside*smoothstep(0,130,h)*(1.0-smoothstep(165,289,h))
			else:
				depth -= 0.055*outside*smoothstep(191,318,h)*(1.0-smoothstep(341,406,h))
			var point := Vector3(x*width*(1.0+depth)+side*row[4],-h,z*(1.0+depth))
			if colors.sleepwear and not arm:
				# Taper inside the sock cuff instead of intersecting its heel.
				var ankle := 1.0-0.25*smoothstep(732,788,h)
				point.x *= ankle
				point.z *= ankle
			var tint := boot if calf else wool
			var shade := 0.07-0.055*ridge+0.065*maxf(-outside,0.0)
			_geo._v(origin+point*0.001,Vector3.ZERO,tint.darkened(shade))
			if colors.sleepwear and not arm and h<165:
				_weight(link.proximal,link.socket,0.24+0.59*(1.0-smoothstep(75,140,h)))
			else:
				_attach(link,h,f)
	_join(start,n,(_geo._verts.size()-start)/n,arm or colors.sleepwear,true)

func _join(start: int,n: int,count: int,close_top: bool,close_end: bool) -> void:
	var points := _geo._verts
	for row in count:
		for j in n:
			var a := start+row*n+j
			var b := start+row*n+(j+1)%n
			var left := start+row*n+(j+n-1)%n
			var down := a+n if row<count-1 else a
			var up := a-n if row>0 else a
			_geo._normals[a] = (points[b]-points[left]).cross(points[down]-points[up]).normalized()
			if row==count-1:
				continue
			_geo._face(a,b,b+n)
			_geo._face(a,b+n,a+n)
	# Close the two hidden ends with the same weighted edge vertices.
	var last := start+(count-1)*n
	for j in range(1,n-1):
		if close_top: _geo._face(start,start+j+1,start+j)
		if close_end: _geo._face(last,last+j,last+j+1)
