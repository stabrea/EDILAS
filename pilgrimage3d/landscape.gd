extends MeshInstance3D
## Low-detail terrain beyond the streamed field. All samples are fixed in map
## coordinates. Crossing a grid line replaces one strip, never the whole atlas.
const State = preload("res://core/state.gd")
const Atlas = preload("res://world/terrain.gd")
const Ground = preload("res://pilgrimage3d/terrain.gd")
const SIDE := 24
const STEP := 2
const ROW := 13
const REACH := 3
const TREES := 8
const POINTS := ROW*ROW+TREES*10
const INDEX_COUNT := (ROW-1)*(ROW-1)*6+TREES*24
const COUNT := (2*REACH+1)*(2*REACH+1)

class Patch:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var offsets := PackedVector2Array()

var _samples := FastNoiseLite.new()
var _center := Vector2i.MAX
var _patches: Dictionary[Vector2i,Patch] = {}
var _faces := PackedInt32Array()
var _paint := ShaderMaterial.new()
var _sky := MeshInstance3D.new()
var _air := ShaderMaterial.new()

func _init() -> void:
	name = "Distant hills"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_samples.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_samples.frequency = .058
	_samples.fractal_octaves = 2
	_paint.shader = preload("res://pilgrimage3d/landscape.gdshader")
	var grain: Texture2D = Ground._material(true).get_shader_parameter("fleck")
	_paint.set_shader_parameter("fleck",grain)
	material_override = _paint
	var sphere := SphereMesh.new()
	sphere.radius = 78.
	sphere.height = 156.
	sphere.radial_segments = 32
	sphere.rings = 12
	sphere.flip_faces = true
	_air.shader = preload("res://pilgrimage3d/far_hills.gdshader")
	_air.set_shader_parameter("fleck",grain)
	_sky.name = "Sky"
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.mesh = sphere
	_sky.material_override = _air
	add_child(_sky)
	_faces.resize(COUNT*INDEX_COUNT)
	var face := 0
	for k in COUNT:
		var base := k*POINTS
		for z in ROW-1:
			for x in ROW-1:
				var i := base+z*ROW+x
				_faces[face] = i
				_faces[face+1] = i+1
				_faces[face+2] = i+ROW+1
				_faces[face+3] = i
				_faces[face+4] = i+ROW+1
				_faces[face+5] = i+ROW
				face += 6
		for crown in TREES*2:
			var i := base+ROW*ROW+crown*5
			for side in 4:
				_faces[face] = i+side
				_faces[face+1] = i+(side+1)%4
				_faces[face+2] = i+4
				face += 3

func sync(s: State, haze: Color, day: float, rain: bool) -> void:
	var center := Vector2i((s.pos/SIDE).round())
	var key := s.seed_value & 0x7fffffff
	if _samples.seed != key:
		_samples.seed = key
		_patches.clear()
	if center != _center or _patches.is_empty():
		_stream(center)
	_sky.position = Vector3(s.pos.x,0,s.pos.y)
	_air.set_shader_parameter("haze",haze)
	_air.set_shader_parameter("sun",day)
	_air.set_shader_parameter("wet",float(rain))
	_air.set_shader_parameter("phase",(s.minute+s.clock)/1440.)
	_paint.set_shader_parameter("walker",s.pos)
	_paint.set_shader_parameter("wet",float(rain))
	_paint.set_shader_parameter("snow",1. if s.weather=="snow" else .55 if int((s.day-1)/7.)%4==3 else 0.)

func _stream(center: Vector2i) -> void:
	_center = center
	var next: Dictionary[Vector2i,Patch] = {}
	var batch := Patch.new()
	for z in range(-REACH,REACH+1):
		for x in range(-REACH,REACH+1):
			var key := center+Vector2i(x,z)
			var part: Patch = _patches.get(key)
			if not part:
				part = _sample(key)
			next[key] = part
			batch.points.append_array(part.points)
			batch.colors.append_array(part.colors)
			batch.offsets.append_array(part.offsets)
	_patches = next
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = batch.points
	arrays[Mesh.ARRAY_COLOR] = batch.colors
	arrays[Mesh.ARRAY_TEX_UV] = batch.offsets
	arrays[Mesh.ARRAY_INDEX] = _faces
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh = sheet

func _sample(key: Vector2i) -> Patch:
	var patch := Patch.new()
	var origin := key*SIDE-Vector2i(12,12)
	patch.points.resize(POINTS)
	patch.colors.resize(POINTS)
	patch.offsets.resize(POINTS)
	for j in ROW:
		var z := origin.y+j*STEP
		for i in ROW:
			var x := origin.x+i*STEP
			# Match the Atlas base field, before authored sites and local overrides.
			# No tile(), frontier stamps, gameplay chunks or simulation RNG.
			var field := _samples.get_noise_2d(x+117,z-285)
			var mass := _samples.get_noise_2d(x*.32,z*.32)
			var h := clampf(2.55+field*6.65+mass*8.8,.0,12.)
			var distance := Vector2(x,z).length()
			if distance<201.:distance += 2.5*_samples.get_noise_2d(x*.67,z*.67)
			var biome := clampi(1+floori((distance-28.)/34.),0,6)
			var tint: Color = Ground.WILD[biome] if biome else Ground.MEADOW[0]
			tint = tint.lerp(Ground.ROCK[biome],smoothstep(1.9,8.5,h))
			if field<-.24:tint = tint.lerp(Color("244e5c"),.74)
			# Keep the spine of the east road low through the passes.
			if x>=8 and x<=234 and absi(z)<=8:
				var curve: Array = Atlas.CURVES[floori(x/34.)]
				var u := (x%34)*.25
				var lane := lerpf(curve[floori(u)],curve[floori(u)+1],fmod(u,1.))+.5
				var span := absf(z-lane)
				h *= smoothstep(.85,6.,span)
				tint = tint.lerp(Color("af8b5c"),1.-smoothstep(.6,1.7,span))
			var index := j*ROW+i
			patch.points[index] = Vector3(x,h,z)
			patch.colors[index] = tint
	var rng := RandomNumberGenerator.new()
	rng.seed = _samples.seed ^ key.x*73097 ^ key.y*119963
	for tree in TREES:
		var root := patch.points[rng.randi_range(1,ROW-2)*ROW+rng.randi_range(1,ROW-2)]
		var height := rng.randf_range(1.65,3.25) if root.y>.2 and root.y<8. else 0.
		var pine := Color("183b38").lerp(Color("55704b"),rng.randf())
		for layer in 2:
			var start := ROW*ROW+tree*10+layer*5
			var radius := height*(.273-.084*layer)
			for tip in 5:
				var offset := height*((.68+.32*layer) if tip==4 else (.40*layer-.15))
				var across := Vector3.ZERO if tip==4 else Vector3.RIGHT.rotated(Vector3.UP,-tip*PI*.5)*radius
				patch.points[start+tip] = root+across+Vector3.UP*offset
				patch.colors[start+tip] = pine.lightened(.105 if tip==4 else .0)
				patch.offsets[start+tip] = Vector2(offset,1.)
	return patch
