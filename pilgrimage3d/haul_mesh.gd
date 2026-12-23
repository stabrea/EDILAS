extends RefCounted
## Small, rigid models shared between pickups. The origin is the centre of
## rotation. All pigments and bright facets use one opaque surface per model.
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
const KINDS := ["wood","ore","stone","crystal","essence","carrot","seed","herb","berry","mushroom"]
const UP := Vector3.UP
const X := Vector3.RIGHT
const HONEY := Color("#ffc96d")
const SAGE := Color("#78a540")
static var _cache: Dictionary[String,ArrayMesh] = {}

static func item(id: String) -> ArrayMesh:
	var key := id if id in KINDS else "stone"
	if _cache.has(key):
		return _cache[key]
	var g := Geometry.new()
	match key:
		"wood": _log(g)
		"ore","stone": _rock(g,key=="ore")
		"crystal": _shard(g,Vector3(-0.05,-0.115,0),Vector3(0.048,0.179,0),0.115,Color("38c8e0"))
		"essence":
			_shard(g,Vector3.DOWN*0.115,UP*0.172,0.093,Color("b976de"))
			for i: int in 2:
				var path: Array[Vector3] = []
				for j: int in 10:
					path.append(_axis(i*PI+j*0.55)*0.126+UP*(j*0.018-0.058))
				g.tube(path,[0.003,0.007,0.009,0.009,0.009,0.009,0.009,0.007,0.006,0.002],HONEY,4)
		"carrot":
			g.tube([Vector3(-0.194,-0.092,0),Vector3(-0.149,-0.081,0),Vector3(-0.061,-0.053,0),Vector3(0.038,0,0),Vector3(0.076,0.017,0)],[0.005,0.026,0.055,0.081,0.06],Color("f67921"),9)
			for i: int in 3:
				var at := Vector3(0.041-i*0.055,0.064-i*0.037,0)
				g.tube([at+Vector3.FORWARD*0.042,at+UP*0.008,at+Vector3.BACK*0.038],[0.001,0.007,0.001],HONEY,4)
			for i: int in [-1,0,1]:
				_leaf(g,Vector3(0.057,0.011,0),Vector3(0.19-absf(i)*0.05,0.067+0.039*(i+1),i*0.086),SAGE.lightened(0.09*(i+1)))
		"seed":
			g.loft([[-0.11,0.071,0.065,0,0],[-0.043,0.122,0.095,0,0],[0.009,0.108,0.085,0,0],[0.075,0.036,0.033,0.012,0],[0.117,0.066,0.055,0.02,0]],Color("ce9750"),8)
			g.loft([[0.061,0.057,0.054,0.012,0],[0.087,0.053,0.051,0.012,0]],Color("7f3323"),8)
			for i: int in 4:
				g.ell(UP*0.117+X*0.017+_axis(i*PI*0.5)*0.029,Vector3(0.018,0.02,0.016),HONEY,Vector3.ZERO,5)
		"herb":
			for i: int in 7:
				var tip := _axis(i*2.4)*(0.096+0.038*(i%2))+UP*(0.047+0.039*(i%3))
				_leaf(g,Vector3.DOWN*0.105,tip,Color("3c9b65").lightened(i*0.065))
			g.tube([Vector3.DOWN*0.112,UP*0.123],[0.025,0.009],SAGE,5)
			for i: int in 3:
				g.ell(UP*0.12+_axis(i*TAU/3)*0.035,Vector3(0.031,0.052,0.026),Color("e692eb"),Vector3.ZERO,5)
		"berry":
			for i: int in 4:
				var at := _axis(i*TAU/3)*0.073-UP*0.04 if i<3 else UP*0.052
				g.ell(at,Vector3(0.075,0.073,0.075),Color("d51d43").lightened(0.05*i),Vector3.ZERO,7)
				g.ell(at+Vector3(0.023,0.054,0.03),Vector3.ONE*0.018,Color("ffc49b"),Vector3.ZERO,4)
			for i: int in [-1,1]:
				_leaf(g,UP*0.108,Vector3(i*0.135,0.14,i*0.044),SAGE)
		"mushroom":
			g.loft([[-0.115,0.063,0.06,-0.017,0],[-0.062,0.047,0.046,-0.009,0],[0.033,0.035,0.034,0,0]],Color("ffeac4"),8)
			g.loft([[0.003,0.121,0.12,0,0],[0.027,0.14,0.14,0,0]],Color("f5c183"),9)
			g.loft([[0.025,0.143,0.143,0,0],[0.09,0.107,0.107,0,0],[0.133,0.042,0.042,0.014,0]],Color("e64231"),9)
			for i: int in 6:
				g.ell(_axis(TAU*i/6)*0.092+UP*0.092,Vector3(0.023,0.017,0.023),Color("ffe9b2"),Vector3.ZERO,5)
	_cache[key] = g.finish()
	return _cache[key]

static func _axis(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

static func _leaf(g: Geometry,base: Vector3,tip: Vector3,tint: Color) -> void:
	var mid := base.lerp(tip,0.61)
	var wing := (tip-base).cross(UP).normalized()*0.042
	var rib := mid+UP*0.022
	g.tri(base,mid+wing,rib,tint)
	g.tri(rib,mid+wing,tip,tint.lightened(0.18))
	g.tri(base,rib,mid-wing,tint.darkened(0.22))
	g.tri(rib,tip,mid-wing,tint)

static func _log(g: Geometry) -> void:
	const BARK := [Color("77371f"),Color("a65e32"),Color("763e2c"),Color("9a5130"),Color("b9733e")]
	const GRAIN := [Color("7f3b1e"),Color("ffc981"),Color("ae6230"),Color("ffe09d"),Color("bd6b37"),Color("f9be70"),Color("8e4829")]
	const RADII := [0.117,0.099,0.078,0.065,0.045,0.034,0.014]
	for i: int in 10:
		var a := Vector3(0,cos(i*TAU/10),sin(i*TAU/10))
		var b := Vector3(0,cos((i+1)*TAU/10),sin((i+1)*TAU/10))
		var ridge := (a+b).normalized()*(0.116+0.003*(i%3))
		var length := X*0.26
		var tint: Color = BARK[i%5]
		g.quad(a*0.117-length,ridge-length,ridge+length,a*0.117+length,tint)
		g.quad(ridge-length,b*0.117-length,b*0.117+length,ridge+length,tint.darkened(0.18))
		g.tri(ridge-length*0.83,ridge.lerp(b*0.117,0.41)+length*0.62,ridge*1.03+length*0.55,tint.lightened(0.2))
		for side: int in [-1,1]:
			var h := side*length
			var u := a if side==1 else b
			var v := b if side==1 else a
			g.tri(h+u*0.117,h+ridge,h+v*0.117,tint)
			for j: int in RADII.size()-1:
				var r: float = RADII[j]
				var q: float = RADII[j+1]
				g.quad(h+u*r,h+v*r,h+v*q,h+u*q,GRAIN[j])
			g.tri(h,h+u*0.014,h+v*0.014,GRAIN[-1])
	var cut := Vector3(0.088,0.139,0.071)
	g.tube([Vector3(0.031,0.062,0.036),cut],[0.057,0.034],Color("693322"),7)
	g.tube([cut,cut+Vector3(0.003,0.004,0.002)],[0.029,0.029],HONEY,7)

static func _rock(g: Geometry,metal: bool) -> void:
	var peaks := PackedVector3Array()
	for i: int in 7:
		peaks.append(_axis(TAU*i/7)*(0.131+0.014*(i%3))+UP*(0.03*(i%3)-0.027))
	for i: int in 7:
		var a := peaks[i]
		var b := peaks[(i+1)%7]
		var tint := Color("667685").lightened((i%4)*0.065)
		var lo := (a*0.73).slide(UP)-UP*0.111
		var hi := (b*0.73).slide(UP)-UP*0.111
		g.quad(a,b,hi,lo,tint.darkened(0.32))
		g.tri(b,a,Vector3(0.024,0.107,-0.04),tint.lightened(0.22))
		g.tri(lo,hi,Vector3.DOWN*0.111,tint.darkened(0.45))
	if metal:
		_shard(g,Vector3(-0.028,0,0),Vector3(-0.083,0.152,-0.02),0.065,Color("ed933e"))
		_shard(g,Vector3(0.022,0,0.019),Vector3(0.07,0.134,0.097),0.053,HONEY)

static func _shard(g: Geometry,base: Vector3,tip: Vector3,width: float,tint: Color) -> void:
	var shoulder := base.lerp(tip,0.66)
	for i: int in 6:
		var a := _axis(TAU*i/6)*width
		var b := _axis(TAU*(i+1)/6)*width
		var facet := tint.darkened(0.15*(i%3))
		g.quad(base+a*0.46,shoulder+a,shoulder+b,base+b*0.46,facet)
		g.tri(shoulder+b,shoulder+a,tip,facet.lightened(0.32+0.19*(i%2)))
		g.tri(base,base+a*0.46,base+b*0.46,facet.darkened(0.38))
