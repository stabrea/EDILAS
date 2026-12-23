extends RefCounted
## Growth forms are immutable. An instance only owns its transform so that the
## actor can shake or fell it without rebuilding its neighbors or advancing RNG.
const Builder = preload("res://pilgrimage3d/tree_builder.gd")
const KINDS := ["tree","stump","bush","ore","herb","mushroom","roots"]
static var _meshes: Dictionary = {}
static var _woodland: StandardMaterial3D

static func make(kind: String, seed_value: int, region: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Woodland" + kind.capitalize()
	if not KINDS.has(kind):
		return pivot
	var biome := clampi(region,0,6)
	var stamp := hash(Vector2i(seed_value,biome)) & 0x7fffffff
	var form := stamp % (7 if kind in ["tree","stump"] else 3)
	var key := Vector3i(KINDS.find(kind),biome,form)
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
	var form_mesh := MeshInstance3D.new()
	form_mesh.name = "Growth"
	form_mesh.mesh = _meshes[key]
	if kind=="tree":
		var small := Vector3i(KINDS.find("roots"),biome,form)
		if not _meshes.has(small):
			var base := Builder.new().build("roots",biome,form)
			base.surface_set_material(0,_woodland)
			_meshes[small] = base
		form_mesh.set_meta(&"roots",_meshes[small])
		form_mesh.set_meta(&"crown",_meshes[key])
	form_mesh.rotation.y = TAU * float((stamp >> 4) & 511) / 512.0
	var spread := 0.92 + float((stamp >> 13) & 15) * 0.01
	form_mesh.scale = Vector3(spread,0.93 + float((stamp >> 17) & 15) * 0.01,spread)
	if kind in ["herb","mushroom","stump"]:
		form_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(form_mesh)
	return pivot
