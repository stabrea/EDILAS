extends "res://pilgrimage3d/hero_mesh.gd"
## Assemble one draw surface for each rigid moving part.
static var _light: StandardMaterial3D

func put(parent: Node3D, label: String, at: Vector3 = Vector3.ZERO, luminous: bool = false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = finish()
	part.name = label
	part.position = at
	if luminous:
		if _light == null:
			_light = StandardMaterial3D.new()
			_light.vertex_color_use_as_albedo = true
			_light.vertex_color_is_srgb = true
			_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_light.cull_mode = BaseMaterial3D.CULL_DISABLED
		part.material_override = _light
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func beam(center: Vector3, size: Vector3, paint_color: Color, rotation: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rotation)
	var x := basis.x * size.x * 0.5
	var y := basis.y * size.y * 0.5
	var z := basis.z * size.z * 0.5
	for signum: float in [-1.0,1.0]:
		var a := center + signum*x
		quad(a-z*signum-y,a-z*signum+y,a+z*signum+y,a+z*signum-y,paint_color.darkened(0.08))
		a = center + signum*y
		quad(a-x-z*signum,a-x+z*signum,a+x+z*signum,a+x-z*signum,paint_color.lightened(0.06))
		a = center + signum*z
		quad(a-x*signum-y,a+x*signum-y,a+x*signum+y,a-x*signum+y,paint_color)

func rim(center: Vector3, radius: float, width: float, dye: Color, flat: bool = false, segments: int = 12) -> void:
	var points := []
	for n in segments + 1:
		var radial := Vector2.from_angle(n * TAU / segments) * radius
		points.append(center + (Vector3(radial.x,0,radial.y) if flat else Vector3(radial.x,radial.y,0)))
	tube(points,[width],dye,5)

func disc(x: float, y: float, z: float, radius: float, height: float, dye: Color, segments: int = 10) -> void:
	loft([[y,radius,radius,x,z],[y+height,radius,radius,x,z]],dye,segments)

func jewel(center: Vector3, radius: float, half_height: float, dye: Color) -> void:
	var a := center + Vector3.UP*half_height
	var b := center - Vector3.UP*half_height
	for n in 6:
		var v := Vector2.from_angle(n * TAU / 6.0)
		var w := Vector2.from_angle((n+1)*TAU/6.0)
		var c := center+Vector3(v.x,0,v.y)*radius
		var d := center+Vector3(w.x,0,w.y)*radius
		tri(a,d,c,dye.lightened(0.11*(n%3)))
		tri(b,c,d,dye.darkened(0.08*(n%4)+0.12))

func spindle(center: Vector3, radius: float, color: Color, count: int = 6) -> void:
	rim(center,radius,radius*0.11,color,false,16)
	for i in count:
		var dir := Vector2.from_angle(i*TAU/count)
		tube([center,center+Vector3(dir.x,dir.y,0)*radius],[radius*0.082,radius*0.067],color,5)
	tube([center-Vector3.BACK*0.035,center+Vector3.BACK*0.074],[radius*0.24],color,8)

# The two wheels have equal pitch and teeth spaced for a 12:8 reduction.
func cog(radius: float, teeth: int, brass: Color, steel: Color, light: Color) -> void:
	spindle(Vector3.ZERO,radius*0.88,brass,teeth >> 1)
	for n: int in teeth:
		var angle := TAU*n/teeth
		var p := Vector3(cos(angle),sin(angle),0)*radius
		beam(p,Vector3(0.046,0.043,0.067),steel,Vector3(0,0,angle))
		beam(p+Vector3.BACK*0.034,Vector3(0.044,0.037,0.009),brass,Vector3(0,0,angle))
	tube([Vector3.BACK*0.05,Vector3.BACK*0.105],[0.028],steel,6)
	beam(Vector3(0,radius*0.75,0.04),Vector3(0.04,0.074,0.021),light)
