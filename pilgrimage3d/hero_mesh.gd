extends RefCounted
## One indexed surface per mesh. Paint and relief are baked once, never per frame.
var sleepwear := false
var skin := Color("bc7750")
var hair := Color("392729")
var base := Color("30435d")
var trim := Color("76412d")
var cloth := Color("20304d")
var scarf := Color("ba2931")
var gold := Color("edb860")
var metal := Color("8098a5")
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
static var _pigment: StandardMaterial3D

# Roughness and metal content are constant across each triangle. A wrist,
# buckle and its straps can share one draw even when the hand turns in light.
const WOOL := Vector2(0.91,0.0)
const HIDE := Vector2(0.64,0.0)
const MAIL := Vector2(0.47,0.61)
const IRON := Vector2(0.38,0.73)
const BRASS := Vector2(0.29,0.82)
const HONED := Vector2(0.21,0.95)
const GLASS := Vector2(0.18,0.24)
var finish_type := Vector2.ZERO
var _finish_uv := PackedVector2Array()
static var _workshop: ShaderMaterial

func paint(look: Dictionary, skin_tone: Color, hair_tone: Color) -> void:
	skin = skin_tone
	hair = hair_tone
	base = [Color("344c63"), Color("336249"), Color("37455e"), Color("5c416c")][look.outfit]
	trim = [Color("7c442c"), Color("713e29"), Color("58322a"), Color("532e3d")][look.outfit]
	cloth = [Color("222f49"), Color("195362"), Color("355939"), Color("52365e")][look.cloak]
	scarf = [Color("c62d32"), Color("51bfc7"), Color("97b556"), Color("b179d8")][look.cloak]

func _v(point: Vector3, normal: Vector3, color: Color) -> void:
	_verts.append(point)
	_normals.append(normal)
	_colors.append(color)
	if finish_type != Vector2.ZERO:
		_finish_uv.append(BRASS if color==gold else finish_type)

func _face(i: int, j: int, k: int) -> void:
	_indices.append(i)
	_indices.append(k)
	_indices.append(j)

func tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.is_zero_approx():
		return
	var i := _verts.size()
	_v(a,n,color)
	_v(b,n,color)
	_v(c,n,color)
	_face(i,i+1,i+2)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	var n := (c-a).cross(d-b).normalized()
	if n.is_zero_approx():
		return
	var i := _verts.size()
	_v(a,n,color)
	_v(b,n,color)
	_v(c,n,color)
	_v(d,n,color)
	_face(i,i+1,i+2)
	_face(i,i+2,i+3)

func loft(rings: Array, color: Color, segments: int = 12, cap: bool = true) -> void:
	var centers: Array[Vector3] = []
	var radial: Array[Vector3] = []
	var lateral: Array[Vector3] = []
	for r: Array in rings:
		centers.append(Vector3(r[3],r[0],r[4]))
		radial.append(Vector3.RIGHT*r[1])
		lateral.append(Vector3.BACK*r[2])
	_sweep(centers,radial,lateral,color,segments,cap)

func ell(center: Vector3, radii: Vector3, color: Color, angles: Vector3 = Vector3.ZERO, segments: int = 10) -> void:
	var centers: Array[Vector3] = []
	var radial: Array[Vector3] = []
	var lateral: Array[Vector3] = []
	var frame := Basis.from_euler(angles)
	var levels := maxi(3,ceili(segments*0.55))
	for i in levels+1:
		var t := PI*(float(i)/levels-0.5)
		centers.append(center+frame.y*radii.y*sin(t))
		radial.append(frame.x*radii.x*maxf(cos(t),0.001))
		lateral.append(frame.z*radii.z*maxf(cos(t),0.001))
	_sweep(centers,radial,lateral,color,segments,false)

func tube(points: Array, radii: Array, color: Color, sides: int = 6) -> void:
	if points.size()<2:
		return
	var centers: Array[Vector3] = []
	var radial: Array[Vector3] = []
	var lateral: Array[Vector3] = []
	var side := Vector3.ZERO
	for i in points.size():
		var delta: Vector3 = points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		var axis := delta.normalized()
		if axis.is_zero_approx():
			axis = Vector3.UP
		side = side.slide(axis)
		if side.length_squared()<0.01:
			side = (Vector3.RIGHT if absf(axis.x)<0.85 else Vector3.UP).slide(axis)
		side = side.normalized()
		var radius := maxf(0.00002,radii[mini(i,radii.size()-1)])
		centers.append(points[i])
		radial.append(side*radius)
		lateral.append(side.cross(axis)*radius)
	_sweep(centers,radial,lateral,color,sides)

func _sweep(c: Array[Vector3],u: Array[Vector3],v: Array[Vector3],tint: Color,n: int,cap: bool=true) -> void:
	var start := _verts.size()
	for i in c.size():
		var bottom := maxi(i-1,0)
		var top := mini(i+1,c.size()-1)
		for j in n:
			var angle := TAU*j/n
			var radial := Vector2.from_angle(angle)
			var p := c[i]+u[i]*radial.x+v[i]*radial.y
			var along := c[top]-c[bottom]+(u[top]-u[bottom])*radial.x+(v[top]-v[bottom])*radial.y
			var normal := along.cross(v[i]*radial.x-u[i]*radial.y).normalized()
			if normal.is_zero_approx():
				normal = (p-c[i]).normalized()
			_v(p,normal,tint)
			if i>0:
				var a := start+(i-1)*n+j
				var b := start+(i-1)*n+(j+1)%n
				_face(a,a+n,b+n)
				_face(a,b+n,b)
	if cap:
		for j in n:
			var z := start+(c.size()-1)*n
			var end := (j+1)%n
			tri(c[0],_verts[start+j],_verts[start+end],tint)
			tri(c[-1],_verts[z+end],_verts[z+j],tint)

static func _equipment_material() -> ShaderMaterial:
	if _workshop:
		return _workshop
	# One shared, mipmapped tile. The flecks in the alloy and the two
	# yarn directions in the twill are sampled in the joint's own space.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1917
	var grain := Image.create(64,64,false,Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var thread := 0.82 if ((x+2*y)%8)<4 else 0.18
			grain.set_pixel(x,y,Color(thread,rng.randf(),rng.randf()))
	grain.generate_mipmaps()
	var cast := Shader.new()
	cast.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.0;
uniform float mud = 0.0;
varying vec3 local_point;
void vertex() {
	local_point = VERTEX;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	vec2 textile = local_point.xy + local_point.z * vec2(0.61, -0.77);
	vec3 grain = texture(weave, textile * 2.3).rgb - vec3(0.5);
	float fabric = smoothstep(0.70, 0.90, UV.x);
	float edge = pow(1.0 - clamp(dot(n, VIEW),0.0,1.0), 3.0);
	// A broad cool sky and a fine warm horizon wrap the blade as it rolls.
	// World space keeps the highlight fixed when the orbit camera changes.
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
	float y = ray.y + 0.15*ray.x + grain.g*0.024;
	float band = 1.0 - smoothstep(0.017, 0.17, abs(y-0.36));
	float sky = smoothstep(-0.25,0.85,y);
	float hem = 1.0 - smoothstep(0.01,0.08,abs(y+0.44));
	float light = 0.72 + 0.40*sky + 0.26*band + 0.15*hem;
	vec3 tint = COLOR.rgb * mix(1.0,light,UV.y);
	tint *= 1.0 + grain.r*fabric*0.092 + grain.b*0.083;
	tint *= mix(vec3(1.0),vec3(0.82,0.91,1.0),UV.y*(1.0-sky));
	vec3 gleam = UV.y * (vec3(0.17,0.20,0.22)*band + vec3(0.17,0.092,0.042)*hem);
	gleam += edge*(0.042 + UV.y*0.19) * (vec3(0.60,0.72,0.88)+0.38*tint);
	// Two interlocking rows, fixed to the tunic. Fade links before they
	// become subpixel noise at the regular play distance.
	if (abs(UV.y - 0.61) < 0.01) {
		vec2 cell = UV2;
		float fade = 1.0-smoothstep(0.14,0.48,max(fwidth(cell.x),fwidth(cell.y)));
		vec2 a = fract(cell)-0.5;
		vec2 b = fract(cell+0.5)-0.5;
		vec2 ring = abs(length(a)-0.4)<abs(length(b)-0.4) ? a : b;
		float wire = 1.0-smoothstep(0.045,0.119,abs(length(ring)-0.4));
		tint *= mix(1.0,0.42+wire*(0.64+0.96*ring.y),fade);
		gleam += vec3(0.20,0.22,0.24)*wire*fade*max(0.0,ring.y);
	}
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? gleam : gleam*0.33;
	ROUGHNESS = clamp(UV.x+grain.g*0.076,0.16,0.98);
	SPECULAR = mix(0.47,0.19,fabric);
	METALLIC = UV.y*0.44;
	float soaked = wetness*(1.0-0.85*UV.y);
	ALBEDO *= 1.0-soaked*(0.13+0.18*fabric);
	ROUGHNESS = mix(ROUGHNESS,0.23+0.22*fabric,soaked*0.78);
	SPECULAR += soaked*0.14;
	float clay = mud*smoothstep(-0.23,0.03,-local_point.y+grain.r*0.17-0.12);
	ALBEDO = mix(ALBEDO,OUTPUT_IS_SRGB ? vec3(0.30,0.20,0.13) : vec3(0.071,0.029,0.011),clay*0.81);
}
"""
	_workshop = ShaderMaterial.new()
	_workshop.shader = cast
	_workshop.set_shader_parameter("weave",ImageTexture.create_from_image(grain))
	return _workshop

# Bake mail coordinates once in the rest pose so the rings move with
# the fabric through a twist. No atan in the fragment shader on mobile.
func _mail_weave() -> PackedVector2Array:
	var woven := PackedVector2Array()
	woven.resize(_verts.size())
	for i in _verts.size():
		if _finish_uv[i].y!=MAIL.y:
			continue
		var p := _verts[i]
		var arc := 0.10*atan2(p.x,p.z) if p.y<0.0 else 0.20*atan2(p.x,p.z*1.32)
		woven[i] = Vector2(arc*54.0,p.y*66.0)
	return woven

func finish(bones:=PackedInt32Array(), weights:=PackedFloat32Array()) -> ArrayMesh:
	var surface := ArrayMesh.new()
	if _verts.is_empty():
		finish_type = Vector2.ZERO
		return surface
	if not _pigment:
		_pigment = StandardMaterial3D.new()
		_pigment.vertex_color_use_as_albedo = true
		_pigment.vertex_color_is_srgb = true
		_pigment.cull_mode = BaseMaterial3D.CULL_DISABLED
		_pigment.roughness = 0.78
		_pigment.metallic_specular = 0.32
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	if not bones.is_empty():
		assert(bones.size()==_verts.size()*4 and weights.size()==bones.size())
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var equipment := not _finish_uv.is_empty()
	if equipment:
		assert(_finish_uv.size()==_verts.size(),"Set the finish before the first vertex of a joint")
		arrays[Mesh.ARRAY_TEX_UV] = _finish_uv
		if _finish_uv.has(MAIL):
			arrays[Mesh.ARRAY_TEX_UV2] = _mail_weave()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surface.surface_set_material(0,_equipment_material() if equipment else _pigment)
	finish_type = Vector2.ZERO
	_finish_uv.clear()
	_verts.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	return surface
