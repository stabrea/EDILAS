extends RefCounted
## Local wrist origin. Both weapons share a grip running along +Z inside the fist.
const GRIP := Vector3(0,-0.076,0)
const EDGE := Color("#e2f3fa")
const STEEL := Color("#aec8d8")
const BLUED := Color("#405268")
const HIDE := Color("#452523")
const FIRE := Color("#fff6bf")
const JEWEL := Color("#67eed9")
const Finish = preload("res://pilgrimage3d/hero_mesh.gd")

# The right hand rests on a hilt, the left hangs open. Keep the first key
# compatible with travel and the rest mesh compatible with the rope rig.
enum Pose { REST, FIST, OPEN, FIND, PINCH, CATCH, CUP, SUPPORT }
const PINCH_POINT := Vector3(.052,-.112,.044)
const APPLE_CENTER := Vector3(-.055,-.092,0)

static func articulate(g: RefCounted,base: Mesh,side: float,detailed: bool) -> ArrayMesh:
	var result := ArrayMesh.new()
	var grip := base.surface_get_arrays(0)
	var variants := [Pose.OPEN,Pose.FIND,Pose.PINCH,Pose.SUPPORT] if side<0 else [Pose.FIST,Pose.CATCH,Pose.CUP,Pose.SUPPORT]
	var names := ["Release","Find","Pinch","Support"] if side<0 else ["Handle","Catch","Cup","Support"]
	var shapes: Array[Array]=[]
	for i in variants.size():
		hand(g,side,detailed,variants[i])
		var posed: Array = g.finish().surface_get_arrays(0)
		var target: Array=[]
		target.resize(Mesh.ARRAY_MAX)
		target[Mesh.ARRAY_VERTEX]=posed[Mesh.ARRAY_VERTEX]
		target[Mesh.ARRAY_NORMAL]=posed[Mesh.ARRAY_NORMAL]
		result.add_blend_shape(names[i])
		shapes.append(target)
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,grip,shapes)
	result.surface_set_material(0,base.surface_get_material(0))
	return result

# Pose each phalanx independently. The ring and little finger fold first,
# then the index bends towards the thumb. A fingertip grip leaves room for
# a single 18 mm rosehip between the two opposing pads.
static func _finger(p: Vector3,side: float,i: int,pose: Pose) -> Array[Vector3]:
	var z := p.z
	var a := p+Vector3(side*.004,-.014,0)
	var reach := float([.074,.083,.077,.061][i])
	var curl := .020+.007*i
	var b := a+Vector3(-side*curl*.23,-reach*.49,z*.10)
	var c := b+Vector3(-side*curl*.34,-reach*.31,z*.06)
	var d := c+Vector3(-side*curl*.43,-reach*.17,z*.04)
	if pose==Pose.FIST:
		a = Vector3(side*.024,-.075,z)
		b = Vector3(side*.016,-.094,z)
		c = Vector3(-side*.008,-.098,z+.002)
		d = Vector3(-side*.022,-.077,z+.004)
	elif pose in [Pose.FIND,Pose.PINCH]:
		if i==0:
			var spread := .017 if pose==Pose.FIND else 0.
			b = Vector3(.004,-.119-spread*.33,.035)
			c = Vector3(.028,-.132-spread*.77,.040)
			d = PINCH_POINT+Vector3.DOWN*(.015+spread)
		else:
			var bend := .78+.07*i if pose==Pose.PINCH else .32+.18*i
			b = b.lerp(Vector3(.013,-.113,z),bend)
			c = c.lerp(Vector3(.039,-.105,z),bend)
			d = d.lerp(Vector3(.042,-.086,z),bend)
	elif pose in [Pose.CUP,Pose.CATCH,Pose.SUPPORT]:
		# Wrap around the lower hemisphere. Narrower arcs at the two
		# outer fingers let the pads meet the fruit along its contour.
		var radius := sqrt(.046*.046-z*z)
		var arc := APPLE_CENTER+Vector3(0,0,z)
		var bend := 1.
		if pose==Pose.CATCH:bend=[.15,.31,.60,.84][i]
		if pose==Pose.SUPPORT:bend=.24+.076*i
		b = b.lerp(arc+Vector3(.81,-.59,0)*radius,bend)
		c = c.lerp(arc+Vector3(.40,-.92,0)*radius,bend)
		d = d.lerp(arc+Vector3(-.09,-1.,0)*radius,bend)
		if side<0:
			# Support an open plate, fingertips almost level with the palm.
			b = Vector3(.009,-.121,z)
			c = Vector3(.012,-.144,z*1.1)
			d = Vector3(.017,-.144-reach*.18,z*1.16)
	return [a,b,c,d]

static func hand(g: RefCounted,side: float,detailed: bool,pose: Pose=Pose.REST) -> void:
	var bare:bool=g.sleepwear
	var palm_tint:Color=g.skin if bare else g.trim
	g.finish_type = Vector2.ZERO if bare else Finish.HIDE
	if pose==Pose.REST:pose=Pose.FIST if side<0 else Pose.OPEN
	var clenched := pose==Pose.FIST
	var palm_x := side * (0.014 if clenched else 0.0)
	var n := 12 if detailed else 6
	g.loft([
		[-0.089,0.014,0.031,palm_x,-0.002],
		[-0.072,0.022,0.043,palm_x,-0.001],
		[-0.042,0.024,0.041,palm_x*0.5,0.002],
		[-0.015,0.023,0.031,0.0,0.0],
		[0.013,0.025,0.030,0.0,0.0]],palm_tint,n)
	if not bare:
		g.loft([[-0.021,0.026,0.034,0,0],[-0.006,0.027,0.034,0,0]],HIDE,n)
	if detailed and not bare:
		g.loft([[-0.011,0.028,0.035,0,0],[-0.008,0.028,0.035,0,0]],g.gold,n)
		g.ell(Vector3(side*0.026,-0.015,0),Vector3(0.005,0.005,0.006),g.gold,Vector3.ZERO,6)
	for i in 4:
		var z := 0.029 - 0.019*i
		var r := 0.008 if i==3 else 0.0094
		var p := Vector3(palm_x,-0.071,z)
		var joints:=_finger(p,side,i,pose)
		var a:=joints[0]
		var b:=joints[1]
		var c:=joints[2]
		var d:=joints[3]
		if detailed:
			var seam := a.lerp(b,0.62)
			g.tube([p,a,seam],[r*1.19,r*1.16,r*1.08],g.skin if bare else HIDE,7)
			g.tube([seam,b,c,d,d+(d-c).normalized()*0.004],[r,r*1.03,r*0.91,r*0.79,r*0.44],g.skin,7)
			g.ell(a+Vector3(side*r*0.81,0,0),Vector3(0.003,0.005,0.005),palm_tint.lightened(.055 if bare else .2),Vector3.ZERO,6)
			var distal := (d-c).normalized()
			var outside := Vector3(-distal.y,distal.x,0)*side
			var nail := d.lerp(c,.28)+outside*r*.74
			g.ell(nail,Vector3(.0014,.005,.004),g.skin.lightened(.26),Vector3(0,0,atan2(outside.y,outside.x)),6)
		else:
			g.tube([a,b,c,d],[r,r,r*0.89,r*0.64],g.skin,5)
	var base := Vector3(-side*0.007,-0.036,0.022)
	var joint := Vector3(-side*0.023,-0.056,0.044)
	var pad := Vector3(-side*0.027,-0.083,0.014) if clenched else Vector3(-side*0.021,-0.102,0.055)
	if pose in [Pose.FIND,Pose.PINCH]:
		pad=PINCH_POINT+Vector3.UP*(.016 if pose==Pose.PINCH else .029)
	elif pose==Pose.CUP:
		pad=APPLE_CENTER+Vector3(.004,.005,.046)
	elif pose==Pose.SUPPORT:
		pad=Vector3(-side*.045,-.090,.048)
	g.tube([base,joint],[0.016,0.013],palm_tint,n)
	var end:=pad+((Vector3.DOWN*.007) if pose in [Pose.FIND,Pose.PINCH] else (pad-joint).normalized()*.004)
	g.tube([joint,joint.lerp(pad,.55)+Vector3(-side*.007,0,.004),pad,end],[.012,.011,.008,.0045],g.skin,n)
	if side>0 and not bare:
		_stone(g,Vector3(0.024,-0.048,0.0),Vector2(0.023,0.014),1.0)
		if detailed:
			for sign_z: float in [-1.0,1.0]:
				g.tube([Vector3(0.023,-0.048,sign_z*0.013),Vector3(0.018,-0.045,sign_z*0.028)],[0.002,0.0003],g.gold,5)

static func _stone(g: RefCounted, p: Vector3, radius: Vector2, side: float) -> void:
	var front := Vector3(side,0,0)
	var rim := [Vector3.UP*radius.x,Vector3.BACK*radius.y*side,Vector3.DOWN*radius.x,Vector3.FORWARD*radius.y*side]
	var old: Vector2 = g.finish_type
	for i in 4:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i+1)%4]
		var ia := p+0.63*a+front*0.003
		var ib := p+0.63*b+front*0.003
		g.finish_type = Finish.BRASS
		g.quad(p+a,p+b,ib,ia,g.gold if i==1 or i==2 else FIRE)
		g.finish_type = Finish.GLASS
		g.tri(ia,ib,p+front*0.009,[JEWEL,Color("#109296"),Color("#306078"),FIRE][i])
	g.finish_type = old

static func _grip(g: RefCounted, detailed: bool) -> void:
	g.finish_type = Finish.HIDE
	g.tube([GRIP+Vector3.FORWARD*0.134,GRIP+Vector3.BACK*0.123],[0.0155,0.014],HIDE,8)
	if detailed:
		for i in 14:
			var band := GRIP+Vector3.BACK*(i*0.017-0.113)
			var slant := Vector3(0.0,0.002,0.0068)
			g.tube([band-slant,band,band+slant],[0.0158,0.0168,0.0157],g.trim,8)
	for z: float in [-0.122,0.105]:
		var point := GRIP+Vector3.BACK*z
		g.tube([point-Vector3.BACK*0.007,point+Vector3.BACK*0.007],[0.019,0.019],g.gold,8)

static func sword(g: RefCounted,detailed: bool) -> void:
	_grip(g,detailed)
	var n := 10 if detailed else 6
	g.tube([GRIP+Vector3.FORWARD*0.18,GRIP+Vector3.FORWARD*0.153,GRIP+Vector3.FORWARD*0.128],[0.006,0.031,0.017],g.gold,n)
	var guard := GRIP+Vector3.BACK*0.129
	for s: float in [-1.0,1.0]:
		# Swept quillons echo the split halo of the Mark. Both flanks
		# have a bevel, so the silhouette survives a backhand cut.
		var heel := guard+Vector3(0,s*0.060,-0.012)
		var wing := guard+Vector3(0,s*0.104,0.011)
		var finial := guard+Vector3(0,s*0.128,0.043)
		g.tube([guard,heel,wing,finial],[0.028,0.017,0.012,0.002],g.gold,n)
		g.finish_type = Finish.IRON
		g.tube([heel,wing,finial],[0.020,0.013,0.001],BLUED,4)
		_stone(g,guard+Vector3.RIGHT*(s*0.028),Vector2(0.034,0.034),s)
		# Four bevels run from the illuminated edge into a recessed central fuller.
		var past: Array[Vector3] = []
		for section: Vector3 in [Vector3(0.13,0.043,0.013),Vector3(0.196,0.048,0.013),Vector3(0.24,0.037,0.011),Vector3(0.67,0.031,0.009),Vector3(0.79,0.024,0.007),Vector3(0.93,0.0001,0.0001)]:
			var row: Array[Vector3] = []
			for j in 7:
				var h := float([-1.0,-0.72,-0.20,0.0,0.20,0.72,1.0][j])
				var x := float([0.0,0.84,1.0,0.67,1.0,0.84,0.0][j])
				row.append(GRIP+Vector3(x*section.z*s,h*section.y*s,section.x))
			if past:
				for j in 6:
					g.finish_type = Finish.HONED if j in [0,5] else Finish.IRON
					g.quad(past[j],past[j+1],row[j+1],row[j],[EDGE,g.metal,BLUED,Color("#49738e"),STEEL,EDGE][j])
			past = row
		g.finish_type = Finish.BRASS
		var seal := GRIP+Vector3(s*0.014,0,0.188)
		_stone(g,seal,Vector2(0.017,0.033),s)
		# A short gold thorn points down the fuller, with a tiny dark gap.
		g.tri(GRIP+Vector3(s*0.012,0.005*s,0.24),GRIP+Vector3(s*0.011,0,0.445),GRIP+Vector3(s*0.012,-0.005*s,0.24),g.gold)
		if detailed:
			_stone(g,GRIP+Vector3(s*0.031,0,-0.153),Vector2(0.014,0.014),s)

static func axe(g: RefCounted,detailed: bool) -> void:
	_grip(g,detailed)
	g.tube([GRIP+Vector3.FORWARD*0.176,GRIP,GRIP+Vector3(0,0.023,0.31),GRIP+Vector3.BACK*0.577],[0.022,0.013,0.018,0.023],Color("#996036"),9 if detailed else 6)
	var eye := GRIP+Vector3.BACK*0.534
	g.finish_type = Finish.IRON
	g.tube([eye+Vector3.DOWN*0.047,eye+Vector3.UP*0.028,eye+Vector3.UP*0.071],[0.043,0.046,0.033],BLUED,8)
	for s: float in [-1.0,1.0]:
		var last: Array[Vector3] = []
		var edge := [Vector2(-0.182,0.396),Vector2(-0.194,0.47),Vector2(-0.192,0.544),Vector2(-0.171,0.609),Vector2(-0.138,0.658)]
		var root := [Vector2(-0.036,0.493),Vector2(-0.035,0.511),Vector2(-0.019,0.536),Vector2(-0.015,0.557),Vector2(0.022,0.575)]
		for i in 4:
			g.finish_type = Finish.HONED if i==1 else Finish.IRON
			var t := float([0.0,0.16,0.48,1.0][i])
			var x := float([0.0,0.011,0.021,0.034][i])
			var row: Array[Vector3] = []
			for j in 5:
				var p: Vector2 = edge[j].lerp(root[j],t)
				if j==0: p.y+=0.048*sin(t*PI)
				row.append(GRIP+Vector3(x*s,p.x,p.y))
			if last:
				for j in 4:
					if s>0:
						g.quad(last[j],row[j],row[j+1],last[j+1],[EDGE,EDGE,g.metal,BLUED][i])
					else:
						g.quad(last[j+1],row[j+1],row[j],last[j],[EDGE,EDGE,g.metal,BLUED][i])
				var end := 0 if s<0 else 4
				var flip := Vector3(-1,1,1)
				g.quad(last[end],row[end],row[end]*flip,last[end]*flip,g.metal)
			last = row
		_stone(g,eye+Vector3(s*0.044,0,0),Vector2(0.029,0.023),s)
		for step: float in [0.448,0.482,0.516]:
			var rivet := GRIP+Vector3(s*0.021,-0.101,step)
			g.tri(rivet+Vector3.UP*0.028,rivet+Vector3(0,-0.005,0.012),rivet+Vector3(0,-0.014,0),g.gold)
	if detailed:
		g.finish_type = Finish.HIDE
		for z: float in [0.412,0.432,0.452]:
			var ring := GRIP+Vector3(0,0.012,z)
			g.tube([ring-Vector3.BACK*0.006,ring+Vector3.BACK*0.006],[0.024,0.024],g.trim,8)

static func bow(g: RefCounted, detailed: bool) -> void:
	_grip(g,detailed)
	var n := 8 if detailed else 4
	for s: float in [-1.0,1.0]:
		var limb := [GRIP+Vector3(0,0,s*0.108),GRIP+Vector3(0,0.027,s*0.198),
			GRIP+Vector3(0,0.010,s*0.309),GRIP+Vector3(0,-0.046,s*0.411),
			GRIP+Vector3(0,-0.138,s*0.506),GRIP+Vector3(0,-0.125,s*0.550)]
		g.tube(limb,[0.017,0.025,0.019,0.014,0.011,0.003],Color("#814326"),n)
		g.tube([limb[4],limb[5]],[0.013,0.004],g.gold,n)
		_stone(g,limb[1]+Vector3(0.024*s,0,0),Vector2(0.017,0.035),s)
		if detailed:
			for side: float in [-1.0,1.0]:
				var ridge: Array[Vector3] = []
				var offsets := [0.017,0.024,0.018,0.014,0.010]
				for i in 5:
					ridge.append(limb[i]+Vector3(side*offsets[i],0,0))
				g.tube(ridge,[0.0035,0.004,0.003,0.0025,0.001],g.gold,5)
	g.tube([GRIP+Vector3(0,-0.134,-0.52),GRIP+Vector3(0,-0.134,0.52)],[0.0017,0.0017],FIRE,4)

static func staff(g: RefCounted, detailed: bool) -> void:
	_grip(g,detailed)
	var n := 9 if detailed else 5
	g.tube([GRIP+Vector3.FORWARD*0.66,GRIP,GRIP+Vector3.BACK*0.54,GRIP+Vector3.BACK*0.656],[0.018,0.014,0.022,0.031],Color("#72402f"),n)
	for z: float in [-0.64,0.626]:
		var band := GRIP+Vector3.BACK*z
		var radius := 0.034 if z>0 else 0.021
		g.tube([band-Vector3.BACK*0.019,band+Vector3.BACK*0.016],[radius,radius],g.gold,n)
	var crown := GRIP+Vector3.BACK*0.776
	for sign_y: float in [-1.0,1.0]:
		g.tube([crown+Vector3(0,0,-0.142),crown+Vector3(0,sign_y*0.056,-0.075),
			crown+Vector3(0,sign_y*0.086,0),crown+Vector3(0,sign_y*0.043,0.081),
			crown+Vector3(0,0,0.124)],[0.021,0.015,0.012,0.006,0.001],g.gold,n)
	g.finish_type = Finish.GLASS
	g.tube([crown+Vector3.FORWARD*0.103,crown+Vector3.FORWARD*0.016,crown+Vector3.BACK*0.088],[0.001,0.048,0.001],JEWEL,n)
	if detailed:
		for side: float in [-1.0,1.0]:
			_stone(g,crown+Vector3(side*0.046,0,-0.016),Vector2(0.018,0.036),side)
