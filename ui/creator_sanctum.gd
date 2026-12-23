extends Node3D
## A compass cut into twelve slate voussoirs. One cached mesh, three materials.
const SLATE := Color("#365261")
const RECESS := Color("#122532")
const BRASS := Color("#b78243")
const EDGE := Color("#efd293")
const GLOW := Color("#ffd881")
const STEPS := 96
const FLUSH := 0.0005

static var _stone: ArrayMesh
var _tool: SurfaceTool

func _ready() -> void:
	if _stone == null:
		_stone = _build()
	var base := MeshInstance3D.new()
	base.name = "Meridian"
	base.mesh = _stone
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)

func _start() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish(mesh: ArrayMesh, metal: float, rough: float, luminous: bool = false) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.metallic = metal
	material.roughness = rough
	if luminous:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		# Baked speckling rather than per-fragment noise or a 3D texture.
		var veins := FastNoiseLite.new()
		veins.seed = 1907
		veins.frequency = 0.055
		veins.fractal_octaves = 4
		var patina := veins.get_image(128,128)
		patina.convert(Image.FORMAT_RGB8)
		patina.adjust_bcs(1.64,0.47,1)
		patina.generate_mipmaps()
		material.albedo_texture = ImageTexture.create_from_image(patina)
	_tool.set_material(material)
	_tool.index()
	_tool.commit(mesh)
	_tool = null

func _vertex(p: Vector3, normal: Vector3, tint: Color) -> void:
	_tool.set_normal(normal)
	_tool.set_color(tint)
	_tool.set_uv(Vector2(p.x+0.85*p.y,p.z+1.8*p.y)*1.35)
	_tool.add_vertex(p)

func _tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tint: Color) -> void:
	var reverse := (b-a).cross(c-a).dot(normal)>0
	_vertex(a,normal,tint)
	_vertex(c if reverse else b,normal,tint)
	_vertex(b if reverse else c,normal,tint)

func _point(angle: float, radius: float, y: float = FLUSH) -> Vector3:
	return Vector3(sin(angle)*radius,y,cos(angle)*radius)

func _band(r0: float, y0: float, r1: float, y1: float, tint: Color, joints: bool = false) -> void:
	for i: int in STEPS:
		var lo := i*TAU/STEPS
		var hi := (i+1)*TAU/STEPS
		if joints:
			if i%8==0:
				lo += 0.005
			if i%8==7:
				hi -= 0.005
		var a := _point(lo,r0,y0)
		var b := _point(hi,r0,y0)
		var c := _point(hi,r1,y1)
		var d := _point(lo,r1,y1)
		var n := _point((lo+hi)*0.5,y0-y1,r1-r0).normalized()
		var pigment := tint.darkened(0.085+0.083*sin(floorf(i/8.0)*3.93)) if joints else tint
		if r0 > 0:
			_tri(a,b,c,n,pigment)
		_tri(a,c,d,n,pigment)

func _rose(t: float, tip: float) -> void:
	var a := _point(t,0.138)
	var b := _point(t+0.182,0.351)
	var c := _point(t,tip)
	var d := _point(t-0.182,0.351)
	_tri(a,b,c,Vector3.UP,Color("#795236"))
	_tri(a,c,d,Vector3.UP,Color("#d5ad68"))

func _jewel(t: float, r: float, span: float, rise: float, tint: Color) -> void:
	var n := _point(t,1,0)
	var center := n*r+Vector3.DOWN*0.073
	var along := Vector3(n.z,0,-n.x)*span
	var up := Vector3.UP*rise
	_tri(center+up,center+along,center-up,n,tint)
	_tri(center-up,center-along,center+up,n,tint.darkened(0.12))

func _build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_start()
	_band(0,-0.004,0.773,-0.004,RECESS)
	_band(0,0,0.135,0,Color("#182c37"))
	_band(0.14,0,0.588,0,SLATE,true)
	_band(0.598,0,0.678,0,Color("#203842"),true)
	_band(0.687,0,0.759,0,Color("#58717a"),true)
	_band(0.759,0,0.78,-0.02,Color("#718389"),true)
	_band(0.774,-0.02,0.774,-0.110,RECESS)
	_band(0.779,-0.033,0.779,-0.103,SLATE,true)
	_band(0.78,-0.107,0.80,-0.126,Color("#50626b"))
	_band(0.80,-0.126,0.80,-0.14,RECESS,true)
	_finish(mesh,0.08,0.82)
	_start()
	_band(0.78,-0.02,0.781,-0.034,BRASS)
	_band(0.779,-0.10,0.78,-0.108,BRASS)
	_band(0.134,0,0.14,0,BRASS)
	_band(0.588,0,0.598,0,BRASS)
	_band(0.678,0,0.687,0,EDGE)
	for i: int in 16:
		_rose(i*TAU/16.0,0.574 if i%4==0 else (0.527 if i%2==0 else 0.437))
	for i: int in 24:
		_jewel(i*TAU/24.0,0.783,0.066 if i%3==0 else 0.018,0.045 if i%3==0 else 0.016,BRASS)
	_finish(mesh,0.42,0.44)
	_start()
	_band(0.781,-0.022,0.782,-0.026,GLOW)
	_band(0.59,FLUSH,0.594,FLUSH,GLOW)
	for i: int in 48:
		var t := i*TAU/48.0
		if i%6==0:
			_jewel(t,0.787,0.025,0.031,GLOW)
			var left := _point(t-0.029,0.638)
			var right := _point(t+0.029,0.638)
			_tri(left,right,_point(t,0.604),Vector3.UP,GLOW)
			_tri(right,left,_point(t,0.674),Vector3.UP,GLOW)
		else:
			_tri(_point(t-0.009,0.668),_point(t+0.009,0.668),
				_point(t,0.616 if i%3==0 else 0.641),Vector3.UP,EDGE)
	_finish(mesh,0,1,true)
	return mesh
