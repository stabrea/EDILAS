extends RefCounted
## Growth forms are immutable. An instance only owns its transform so that the
## actor can shake or fell it without rebuilding its neighbors or advancing RNG.
const Builder = preload("res://pilgrimage3d/tree_builder.gd")
const KINDS := ["tree","stump","bush","ore","herb","mushroom","roots"]
static var _meshes: Dictionary = {}
static var _woodland: StandardMaterial3D

static var _sprigs: ImageTexture
var _canopy := ShaderMaterial.new()

func _init() -> void:
	_canopy.shader = preload("res://pilgrimage3d/canopy.gdshader")
	if not _sprigs:
		_sprigs = _atlas()
	_canopy.set_shader_parameter(&"sprigs",_sprigs)

func sync(elapsed: float, reduced: bool) -> void:
	_canopy.set_shader_parameter(&"breeze", Vector2.ZERO if reduced else Vector2(elapsed,1.0))

# Prime at most one new form per call. Use the same finite form palette
# and mesh builder as a visible tree, without instantiating a scene node.
func warm(kind: String, seed_value: int, region: int) -> bool:
	var biome := clampi(region,0,6)
	var form := _form(kind,seed_value,biome)
	var key := Vector3i(KINDS.find(kind),biome,form)
	if _meshes.has(key):return false
	_prepare(kind,biome,form,key)
	return true

static func _form(kind: String, seed_value: int, biome: int) -> int:
	var stamp := hash(Vector2i(seed_value,biome)) & 0x7fffffff
	return stamp % (7 if kind in ["tree","stump"] else 3)

func _prepare(kind: String, biome: int, form: int, key: Vector3i) -> void:
	if not _meshes.has(key):
		if not _woodland:
			_woodland = StandardMaterial3D.new()
			_woodland.vertex_color_use_as_albedo = true
			_woodland.vertex_color_is_srgb = true
			_woodland.cull_mode = BaseMaterial3D.CULL_DISABLED
			_woodland.roughness = 0.94
			_woodland.metallic_specular = 0.16
		var mesh := Builder.new().build(kind,biome,form)
		mesh.surface_set_material(0,_woodland)
		_meshes[key] = mesh
	if kind=="tree":
		var small := Vector3i(KINDS.find("roots"),biome,form)
		if not _meshes.has(small):
			var base := Builder.new().build("roots",biome,form)
			base.surface_set_material(0,_woodland)
			_meshes[small] = base

func make(kind: String, seed_value: int, region: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Woodland" + kind.capitalize()
	if not KINDS.has(kind):
		return pivot
	var biome := clampi(region,0,6)
	var stamp := hash(Vector2i(seed_value,biome)) & 0x7fffffff
	var form := _form(kind,seed_value,biome)
	var key := Vector3i(KINDS.find(kind),biome,form)
	_prepare(kind,biome,form,key)
	var form_mesh := MeshInstance3D.new()
	form_mesh.name = "Growth"
	form_mesh.mesh = _meshes[key]
	if kind in ["tree","bush","roots","stump"]:
		form_mesh.material_override = _canopy
		form_mesh.extra_cull_margin = 0.06
	if kind=="tree":
		var small := Vector3i(KINDS.find("roots"),biome,form)
		form_mesh.set_meta(&"roots",_meshes[small])
		form_mesh.set_meta(&"crown",_meshes[key])
	form_mesh.rotation.y = TAU * float((stamp >> 4) & 511) / 512.0
	var spread := 0.92 + float((stamp >> 13) & 15) * 0.01
	form_mesh.scale = Vector3(spread,0.93 + float((stamp >> 17) & 15) * 0.01,spread)
	if kind in ["herb","mushroom","stump"]:
		form_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(form_mesh)
	return pivot

# Draw two small botanical silhouettes once. Each pair of channels stores
# coverage and premultiplied luminance, preserving leaf edges in mipmaps.
static func _atlas() -> ImageTexture:
	var image := Image.create(96,96,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,0))
	for fir: bool in [false,true]:
		_blade(image,Vector2(48,0),Vector2(48,83),2.5,0.27,fir)
		var count := 8 if fir else 3
		for i: int in count:
			for side: int in [-1,1]:
				var phase := (float(i)+0.16*side)/count
				var root := Vector2(48,7+phase*64)
				var reach := 41.0-phase*(23.0 if fir else 14.0)
				var tip := root+Vector2(reach*side,18.0+phase*10.0+side*3.0)
				_blade(image,root,tip,3.7 if fir else 12.5-phase*2.4,0.4+phase*0.11+side*0.024,fir)
		_blade(image,Vector2(48,64 if fir else 54),Vector2(45,94),5.1 if fir else 11.6,0.54,fir)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _blade(image: Image,start: Vector2,end: Vector2,width: float,value: float,fir: bool) -> void:
	var axis := end-start
	var reach := axis.length()
	axis /= reach
	var lower := start.min(end)-Vector2.ONE*width
	var upper := start.max(end)+Vector2.ONE*width
	for y in range(maxi(0,floori(lower.y)),mini(96,ceili(upper.y))):
		for x in range(maxi(0,floori(lower.x)),mini(96,ceili(upper.x))):
			var delta := Vector2(x,y)-start
			var t := delta.dot(axis)/reach
			if t<=0.0 or t>=1.0: continue
			var lateral := delta.cross(axis)/width
			var span := sqrt(4.0*t*(1.0-t))*(1.13-0.34*t)
			if absf(lateral)>span: continue
			var tone := value+0.12*(t-0.5)+0.045*lateral
			if not fir and absf(lateral)<0.058: tone+=0.062
			var old := image.get_pixel(x,y)
			image.set_pixel(x,y,Color(old.r,old.g,1,tone) if fir else Color(1,tone,old.b,old.a))
