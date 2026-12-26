extends RefCounted
## One hand-sized apple. The first bite faces -Z, the second faces +X.
## Blend shapes are cumulative, with a separate, sharply lit cut surface.
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const RADIUS := .039
const SIDES := 48
const ROWS := 17
const HALF_BITE := 5
const LOW := 5
const HIGH := 11
static var _apple: ArrayMesh

static func mesh() -> ArrayMesh:
	if _apple:
		return _apple
	var g := Geometry.new()
	for i in SIDES:
		_column(g,i)
	# Leave two openings around the equator. Each has its own matching
	# piece of peel and a recessed tooth impression under it.
	for i in SIDES:
		var a := i*ROWS
		var b := ((i+1)%SIDES)*ROWS
		for j in ROWS-1:
			if j>=LOW and j<HIGH and absf(_across(i+.5))<1.0:
				continue
			_strip(g,a+j,b+j)
		g.tri(Vector3.DOWN*.7*RADIUS,g._verts[a],g._verts[b],Color("80262a"))
		g.tri(Vector3.UP*.62*RADIUS,g._verts[b+ROWS-1],g._verts[a+ROWS-1],Color("a33514"))
	_stem(g)
	var marks: Array[Dictionary] = []
	for center: int in [0,12]:
		marks.append(_cut(g,center))
	var base := g.finish()
	var data := base.surface_get_arrays(0)
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX].duplicate()
	var shapes: Array[Array] = []
	for mark: Dictionary in marks:
		for index: int in mark:
			positions[index] = mark[index]
		var target: Array = []
		target.resize(Mesh.ARRAY_MAX)
		target[Mesh.ARRAY_VERTEX] = positions.duplicate()
		target[Mesh.ARRAY_NORMAL] = data[Mesh.ARRAY_NORMAL]
		shapes.append(target)
	_apple = ArrayMesh.new()
	_apple.add_blend_shape("BiteOne")
	_apple.add_blend_shape("BiteTwo")
	_apple.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	_apple.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,shapes)
	_apple.surface_set_material(0,base.surface_get_material(0))
	return _apple

static func _strip(g: Geometry, a: int, b: int) -> void:
	g._face(a,a+1,b+1)
	g._face(a,b+1,b)

static func _across(i: float) -> float:
	# Signed distance from the nearest bite along a ring.
	var first := wrapf(i,-24.,24.)
	var second := i-12.
	return (first if absf(first)<absf(second) else second)/HALF_BITE

static func _column(g: Geometry, i: int) -> void:
	var angle := TAU*i/SIDES
	var ray := Vector3(sin(angle),0,-cos(angle))
	var lobe := cos(angle*5+.3)
	var x := clampf(_across(i),-1.,1.)
	# Shape the peel around the teeth before cutting, so both edges match.
	var arch := sqrt(1.-x*x)
	var half := .105+arch*(.328+.042*cos(x*PI*5.))
	var center := .022+.038*x+.022*sin(angle*7.)
	var profile: Array[Vector2] = [Vector2(-.73,.13),Vector2(-.85,.32),Vector2(-.82,.48),
		Vector2(-.71,.61),Vector2(-.59,.72)]
	for j in HIGH-LOW+1:
		var y := center+half*(2.*j/(HIGH-LOW)-1.)
		profile.append(Vector2(y,sqrt(1.-.95*pow(y-.1,2.))))
	profile.append_array([Vector2(.62,.85),Vector2(.79,.67),Vector2(.88,.46),
		Vector2(.8,.25),Vector2(.66,.09)])
	var red := Color("c51725").lerp(Color("ff5726"),.48+.29*sin(angle*3.)+.12*lobe+.10*cos(angle*19.))
	for j in ROWS:
		var p := profile[j]
		var slope := profile[mini(j+1,ROWS-1)]-profile[maxi(j-1,0)]
		var normal := (ray*slope.x-Vector3.UP*slope.y).normalized()
		var point := ray*p.y*(.988+.012*lobe)+Vector3.UP*p.x*(1.+.034*lobe*absf(p.x))
		var tint := red.lerp(Color("f9aa38"),smoothstep(.64,.95,p.x)*(.38+.22*lobe))
		g._v(point*RADIUS,normal,tint.darkened(.19*smoothstep(.2,.8,-p.x)))

static func _cut(g: Geometry, center: int) -> Dictionary:
	# Fold the unused layer well inside the fruit. Both visible layers
	# share the exact rim, with no z-fighting or disconnected bite decal.
	var target := {}
	var rows := HIGH-LOW+1
	for flesh: bool in [false,true]:
		for i in range(-HALF_BITE,HALF_BITE+1):
			var column := posmod(center+i,SIDES)*ROWS
			var x := float(i)/HALF_BITE
			for j in rows:
				var k := column+LOW+j
				var p := g._verts[k]
				var n := g._normals[k]
				var color := g._colors[k]
				if flesh:
					var y := 2.*j/(rows-1)-1.
					var depth := sqrt(maxf(0.,(1.-x*x)*(1.-y*y)))
					var radial := Vector3(p.x,0,p.z).normalized()
					var tangent := radial.cross(Vector3.UP)
					p -= radial*RADIUS*depth*(.49+.025*cos(x*PI*5.))
					n = (radial*(depth+.15)-tangent*x-Vector3.UP*y*1.3).normalized()
					color = Color("fff0b5").lerp(Color("eab865"),.32*depth+.08*cos(x*PI*5.))
				var idx := g._verts.size()
				target[idx] = p if flesh else p*.27
				g._v(p*.27 if flesh else p,n,color)
				if i> -HALF_BITE and j>0:
					_strip(g,idx-rows-1,idx-1)
	return target

static func _stem(g: Geometry) -> void:
	var stalk := Vector3(.004,.043,.001)
	g.tube([Vector3.UP*.023,stalk,Vector3(.008,.051,.003)],[.0025,.0019,.0014],Color("653b20"),6)
	var mid := stalk+Vector3(-.013,.004,.004)
	var tip := stalk+Vector3(-.029,.003,.009)
	var ridge := mid+Vector3.UP*.0028
	for side: int in [-1,1]:
		var edge := mid+Vector3(.002,-.002,.007)*side
		g.quad(stalk,edge,tip,ridge,Color("98b93a") if side>0 else Color("528631"))
	g.tube([stalk,ridge,tip],[.0008,.0005,.0001],Color("cedc71"),4)
