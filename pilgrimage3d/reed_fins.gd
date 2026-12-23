extends RefCounted
## Reed strips lashed across a diver's boots. Both feet share one mesh.
const Geometry = preload("res://pilgrimage3d/hero_mesh.gd")
static var _cached: ArrayMesh

static func mesh() -> ArrayMesh:
	if _cached != null:
		return _cached
	var g := Geometry.new()
	var gold := Color("#e0b264")
	var reed := Color("#459688")
	var edge := Color("#225561")
	var cross := PackedFloat32Array([-1.0,-0.53,0,0.53,1.0])
	for i in 4:
		var l := cross[i]
		var r := cross[i+1]
		var tint := reed if i in [0,2] else reed.lightened(0.12)
		var a := Vector3(0.077*l,-0.115,0.09)
		var b := Vector3(0.077*r,-0.115,0.09)
		var c := Vector3(0.107*r,-0.094,0.43+absf(r)*0.048)
		var d := Vector3(0.107*l,-0.094,0.43+absf(l)*0.048)
		g.quad(a,d,c,b,tint)
		g.quad(a+Vector3.DOWN*0.008,b+Vector3.DOWN*0.008,c+Vector3.DOWN*0.008,d+Vector3.DOWN*0.008,tint.darkened(0.12))
		g.tube([d,c],[0.008,0.008],gold,5)
	for x: float in [-1.0,0.0,1.0]:
		g.tube([Vector3(x*0.078,-0.114,0.06),Vector3(x*0.108,-0.097,0.43+absf(x)*0.048)],[0.015,0.009],edge,5)
	g.tube([Vector3(-0.078,-0.117,0.106),Vector3(-0.076,-0.022,0.113),Vector3(0,0.014,0.093),Vector3(0.076,-0.022,0.113),Vector3(0.078,-0.117,0.106)],[0.015],gold,5)
	_cached = g.finish()
	return _cached
