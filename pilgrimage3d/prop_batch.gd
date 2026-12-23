extends RefCounted
## Furniture is baked into at most one static mesh, one emissive mesh and
## a shared wind-driven surface for fire. No processing nodes per object.
const Surface = preload("res://pilgrimage3d/hero_mesh.gd")
var timber := Surface.new()
var lit := Surface.new()
var fire := Surface.new()
static var _glaze: StandardMaterial3D
static var _embers: ShaderMaterial

func box(at: Vector3, span: Vector3, tint: Color, rotation: Vector3 = Vector3.ZERO) -> void:
	_block(timber,at,span,tint,rotation)

func glow(at: Vector3, span: Vector3, tint: Color) -> void:
	_block(lit,at,span,tint,Vector3.ZERO)

func tube(a: Vector3,b: Vector3,base: float,tip: float,tint: Color,sides: int=10) -> void:
	timber.tube([a,b],[base,tip],tint,sides)

func pot(at: Vector3,radii: Vector3,tint: Color,sides: int=10) -> void:
	timber.ell(at,radii,tint,Vector3.ZERO,sides)

func _block(mesh: Surface, at: Vector3, span: Vector3, tint: Color, rotation: Vector3) -> void:
	var axes := Basis.from_euler(rotation)
	for i: int in 3:
		var j := (i+1)%3
		var k := (i+2)%3
		var u := axes[j]*span[j]*0.5
		var v := axes[k]*span[k]*0.5
		var t := axes[i]*span[i]*0.5
		mesh.quad(at+t-u-v,at+t+u-v,at+t+u+v,at+t-u+v,tint)
		mesh.quad(at-t-u+v,at-t+u+v,at-t+u-v,at-t-u-v,tint)

func bake(reduced: bool) -> Array[ArrayMesh]:
	if not _glaze:
		_glaze = StandardMaterial3D.new()
		_glaze.vertex_color_use_as_albedo = true
		_glaze.vertex_color_is_srgb = true
		_glaze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glaze.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := timber.finish()
	var light := lit.finish()
	var flame := fire.finish()
	if light.get_surface_count() > 0:
		light.surface_set_material(0,_glaze)
	if flame.get_surface_count() > 0:
		if reduced:
			flame.surface_set_material(0,_glaze)
		else:
			if not _embers:
				_embers = ShaderMaterial.new()
				var shader := Shader.new()
				shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	float phase = 8.5*TIME + VERTEX.x*10.5 + VERTEX.z*3.0;
	float t = 0.68*sin(phase) + 0.32*sin(1.7*phase);
	// Alpha here carries a constant birth phase for each tiny coal.
	if (COLOR.a < 0.95) {
		float lifespan = fract(TIME*0.93 + COLOR.a);
		VERTEX.y += 0.39*lifespan-0.25;
		VERTEX.x += 0.062*sin(4.0*lifespan+COLOR.a*7.0);
		COLOR.rgb *= 0.73 + 0.27*sin(lifespan*3.14159);
	} else {
		VERTEX.x += (0.022*t + 0.016*cos(phase*0.6)) * VERTEX.y;
		VERTEX.y += 0.048*t;
	}
	COLOR.g *= 1.0+0.085*t;
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
				_embers.shader = shader
			flame.surface_set_material(0,_embers)
	return [body,light,flame]
