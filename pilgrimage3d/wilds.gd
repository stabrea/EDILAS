extends MeshInstance3D
## A single dynamic surface for the Moonwash reef shark and its wake.
const State = preload("res://core/state.gd")
const River = preload("res://journey/wilds.gd")
const UP := Vector3.UP
const BACK := Color("#355d70")
const FLANK := Color("#638f9d")
const BELLY := Color("#b2d8d2")
const TIP := Color("#1b394f")
const FOAM := Color("#b3f3e5a7")
const PROFILE := [
	[0.99,0.017,0.014],[0.85,0.149,0.055],[0.58,0.227,0.098],
	[0.19,0.255,0.118],[-0.14,0.22,0.114],[-0.52,0.16,0.078],
	[-0.89,0.077,0.044],[-1.12,0.032,0.024]
]
var _batch := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()
var _last := -1
var _origin := Vector3.ZERO
var _ahead := Vector3.FORWARD
var _side := Vector3.RIGHT
var _time := 0.0

func _init() -> void:
	mesh = _batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hide()

func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	_batch.surface_set_color(color)
	_batch.surface_add_vertex(a)
	_batch.surface_add_vertex(b)
	_batch.surface_add_vertex(c)

func _joint(x: float) -> Vector3:
	# Motion starts behind the gills and travels down the tail.
	var sway := sin(_time*5.1+x*2.48)*smoothstep(0.0,1.52,0.25-x)
	return _origin+_ahead*x+_side*sway*0.26

func sync(s: State,reduced: bool) -> void:
	if not River.nearby(s) or River.location(s).distance_squared_to(s.pos)>245:
		hide()
		return
	show()
	var warning := River.hazard(s)=="shark"
	var key := hash([s.get_instance_id(),floori(s.elapsed*24.0),warning,reduced])
	if key==_last: return
	_last = key
	_batch.clear_surfaces()
	_batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_paint)
	var p := River.location(s)
	var course := River.heading(s)
	_time = 0.0 if reduced else s.elapsed
	_origin = Vector3(p.x,0.014,p.y)
	_ahead = Vector3(course.x,0,course.y)
	_side = _ahead.cross(UP)
	_body()
	_fins(reduced)
	if warning: _warning()
	_batch.surface_end()

func _body() -> void:
	var previous := PackedVector3Array()
	for span: Array in PROFILE:
		var center := _joint(span[0])
		var section := PackedVector3Array()
		for i: int in 8:
			var theta := i*PI/4.0
			section.append(center+_side*(span[1]*sin(theta))+UP*(span[2]*cos(theta)))
		if not previous.is_empty():
			for i: int in 8:
				var j := (i+1)%8
				var color := BACK if i in [0,7] else FLANK if i in [1,6] else BELLY
				_tri(previous[i],previous[j],section[i],color)
				_tri(section[i],previous[j],section[j],color.darkened(0.07))
		previous=section
	for sign_x: float in [-1.0,1.0]:
		var edge := sign_x*_side
		var eye := _joint(0.724)+edge*0.164+UP*0.044
		_tri(eye-_ahead*0.065,eye+UP*0.037,eye+_ahead*0.046,TIP)
		_tri(eye+_ahead*0.016,eye+UP*0.024,eye+_ahead*0.032,Color("#ffe690"))
		for i: int in 3:
			var gill := _joint(0.37-i*0.065)+edge*0.229
			_tri(gill, gill+UP*0.091-edge*0.066, gill+_ahead*0.025,TIP)
		_tri(_joint(0.33)+edge*0.16,_joint(-0.31)+edge*0.67,_joint(0.02)+edge*0.18,FLANK)
		_tri(_joint(-0.51)+edge*0.10,_joint(-0.83)+edge*0.33,_joint(-0.68)+edge*0.062,BACK)

func _fins(still: bool) -> void:
	var fin := _joint(-0.23)+UP*0.472
	var front := _joint(0.17)+UP*0.081
	var end := _joint(-0.29)+UP*0.064
	for sign_x: float in [-1.0,1.0]:
		var edge := sign_x*_side
		var fold := _joint(-0.06)+edge*0.047+UP*0.17
		_tri(front,fin,fold,FLANK)
		_tri(end,fin,fold,TIP)
		_tri(fin,fin.lerp(front,0.21),fin.lerp(end,0.18),BELLY)
		if not still:
			var turn := 0.025*sin(_time*3.1)
			var wake := _joint(0.60)+edge*0.201
			_tri(wake,_joint(-0.26)+edge*(0.39+turn),_joint(0.33)+edge*0.295,FOAM)
	var base := _joint(-1.06)
	var peak := _joint(-1.55)+UP*0.31
	var notch := _joint(-1.27)+UP*0.073
	_tri(base,peak,notch,BACK)
	_tri(base,_joint(-1.49)+_side*0.19,notch,FLANK)
	_tri(peak,peak.lerp(notch,0.24),peak.lerp(base,0.28),BELLY)

func _warning() -> void:
	var center := _origin+_ahead*0.54
	for i: int in 32:
		var a := Vector3.RIGHT.rotated(UP,i*TAU/32)
		var b := Vector3.RIGHT.rotated(UP,(i+1)*TAU/32)
		var amber := Color("#ffb451")
		_tri(center+a*0.94,center+a*0.90,center+b*0.90,amber)
		_tri(center+b*0.94,center+a*0.94,center+b*0.90,amber)
