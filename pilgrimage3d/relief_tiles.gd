extends RefCounted
## A single unlit relief. The fixed survey camera looks from +X, +Z, so
## buildings only need their two visible walls and the upward faces.
const X := Vector3.RIGHT
const Z := Vector3.BACK
const Y := Vector3.UP
const GROUND := Color("#113847")
const STONE := Color("#174554")
const ROAD := Color("#498f9c")
const WATER := Color("#115481")
const RIFT := Color("#724c8c")
const EARTH := Color("#112b3a")
const SHADOW := Color("#0b202e")
const FACE := Color("#256378")
const SIDE := Color("#164155")
const ROOF := Color("#3da9bd")
const LIGHT := Color("#83ecf0")
const LINE := Color("#c7ffff")

static var _ink: StandardMaterial3D
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func tile(cell: Vector2i, ground: String, kind: String, layers: int) -> void:
	var p := Vector3(cell.x,0,cell.y)
	var seedling := (cell.x*41+cell.y*131+cell.x*cell.y*19)&63
	var tone := GROUND
	match ground:
		"stone": tone = STONE
		"road": tone = ROAD
		"water": tone = WATER
		"hazard": tone = RIFT
		"wall":
			_box(p,1.0,1.0,0.52,FACE,SIDE,EARTH)
			return
	# Continuous faces avoid subpixel black seams at phone scale. Give
	# adjoining areas slight value changes instead of dividing lines.
	if ground=="grass":
		tone = GROUND.lerp(Color("#1c5161"),0.32*float(seedling)/63.0)
	_plane(p,X*0.5,Z*0.5,tone)
	if layers>0:
		_box(p,0.91,0.91,minf(1.25,0.12+0.3*layers),LIGHT,FACE,SIDE)
		return
	match kind:
		"home","tavern","shop","town","room":
			_house(p,kind)
		"well":
			_box(p,0.98,0.98,0.34,LIGHT,FACE,SIDE)
			_plane(p+Y*0.35,X*0.305,Z*0.305,WATER)
			for x: int in [-1,1]:
				_plane(p+X*(0.41*x)+Y*0.66,X*0.058,Y*0.32,LIGHT)
			_roof(p+Y*0.98,0.61,0.47,0.34,ROOF)
		"dungeon","gate","rift","shadow","exit","shrine","altar":
			_arch(p)
		"stairs":
			for i: int in 3:
				_box(p+Z*(0.42-i*0.42),1.20,0.42,0.17+0.24*i,LIGHT,FACE,SIDE)
		"tree":
			var peak := p+Y*(0.85+seedling*0.009)
			var a := p+X*0.45
			var b := p+Z*0.45
			var c := p-X*0.45
			var d := p-Z*0.45
			_triangle(a,b,peak,Color("#28858a"))
			_triangle(b,c,peak,Color("#52c4b6"))
			_triangle(c,d,peak,FACE)
			_triangle(d,a,peak,SIDE)
		"solid","wall","ore","block","stove","furnace","hearth","crate","table","bed","chest","bar","workbench":
			_box(p,0.84,0.84,0.36,ROOF,FACE,SIDE)
		"bridge": _box(p,0.95,0.95,0.09,ROAD,FACE,SIDE)
		_:
			if ground=="water" and seedling%4==0:
				_plane(p+Y*0.02,(X-Z)*0.24,(X+Z)*0.052,ROOF)

func finish() -> ArrayMesh:
	if _points.is_empty():
		return null
	if not _ink:
		_ink = StandardMaterial3D.new()
		_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ink.vertex_color_use_as_albedo = true
		_ink.vertex_color_is_srgb = true
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_ink)
	return mesh

func _house(p: Vector3, kind: String) -> void:
	var h := 1.04 if kind in ["town","tavern"] else 0.85
	var tint := LIGHT if kind=="home" else ROOF
	_box(p,2.1,1.8,h,FACE,FACE,SIDE)
	_plane(p+Z*0.912+Y*0.357,X*0.208,Y*0.355,SHADOW)
	for i: int in [-1,1]:
		_plane(p+Z*0.915+X*(0.66*i)+Y*0.44,X*0.136,Y*0.176,LINE)
	_roof(p+Y*h,1.24,1.04,0.64,tint)
	if kind=="town" or kind=="tavern":
		_box(p-X*0.78+Y*h,0.35,0.35,0.90,LINE,ROOF,FACE)
	if kind=="shop":
		_plane(p+Y*0.68+Z*0.99,X*0.77,Z*0.22-Y*0.08,LINE)

func _roof(p: Vector3, length: float, depth: float, height: float, tint: Color) -> void:
	var eave := Z*depth
	var apex := Y*height
	var ridge := X*length
	_plane(p+(apex+eave)*0.5,ridge,(apex-eave)*0.5,tint)
	_plane(p+(apex-eave)*0.5,ridge,(apex+eave)*0.5,FACE)
	_triangle(p+ridge+eave,p+ridge-eave,p+ridge+apex,SIDE)
	_plane(p+apex+Y*0.01,ridge,Z*0.073,LINE)

func _arch(p: Vector3) -> void:
	_plane(p+Y*0.45,X*0.57,Y*0.45,SHADOW)
	for i: int in [-1,1]:
		var toe := p+X*(0.55*i)
		_box(toe,0.31,0.6,0.86,LIGHT,ROOF,FACE)
		var slant := X*(0.305*i)-Y*0.235
		var mid := p+Y*1.085+X*(0.305*i)
		_plane(mid,slant,Z*0.32,LIGHT)
		_plane(mid+Z*0.32-Y*0.11,slant,Y*0.11,ROOF)
	_plane(p+Y*1.20+Z*0.347,(X+Y)*0.113,(Y-X)*0.113,LINE)

func _box(p: Vector3,width: float,depth: float,height: float,cap: Color,front: Color,right: Color) -> void:
	var x := X*(width*0.5)
	var z := Z*(depth*0.5)
	var y := Y*(height*0.5)
	_plane(p+y+y,x,z,cap)
	_plane(p+z+y,x,y,front)
	_plane(p+x+y,z,y,right)

func _triangle(a: Vector3,b: Vector3,c: Vector3,tone: Color) -> void:
	var start := _points.size()
	_points.append(a)
	_points.append(b)
	_points.append(c)
	for i: int in 3:
		_colors.append(tone)
		_indices.append(start+i)

func _plane(p: Vector3,u: Vector3,v: Vector3,tone: Color) -> void:
	var start := _points.size()
	_triangle(p-u-v,p+u-v,p+u+v,tone)
	_points.append(p-u+v)
	_colors.append(tone)
	_indices.append(start)
	_indices.append(start+2)
	_indices.append(start+3)
