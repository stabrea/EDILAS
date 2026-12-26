extends RefCounted
## Single static surface for the rotating survey. Roads share their margins,
## and both gables and all four walls stay closed at every compass heading.
const X := Vector3.RIGHT
const Z := Vector3.BACK
const Y := Vector3.UP
const DIRS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const HEX := [Vector3(.5,0,.866),Vector3(-.5,0,.866),-X,Vector3(-.5,0,-.866),Vector3(.5,0,-.866),X]
const GROUND := Color("#092330")
const CURB := Color("#4fb4bf")
const STONE := Color("#174554")
const ROAD := Color("#266477")
const WATER := Color("#0b5a9c")
const RIFT := Color("#724c8c")
const EARTH := Color("#112b3a")
const SHADOW := Color("#0b202e")
const FACE := Color("#256378")
const SIDE := Color("#164155")
const ROOF := Color("#24b7cd")
const LIGHT := Color("#83ecf0")
const LINE := Color("#c7ffff")

static var _ink: StandardMaterial3D
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func tile(cell: Vector2i, ground: String, kind: String, layers: int, detail: Dictionary = {},
		edges: int = 0, seedling: int = 0, stack: Array = []) -> void:
	var p := Vector3(cell.x,0,cell.y)
	var tone := GROUND.lerp(Color("#1c5161"),0.32*float(seedling)/63.0)
	var wet := ground in ["water","hazard"]
	match ground:
		"stone": tone = STONE
		"road": tone = ROAD
		"water": tone = WATER.lerp(Color("#092c60"),clampf(detail.get("depth",0)/3.0,0,1))
		"hazard": tone = RIFT
		"wall":
			_box(p,1.0,1.0,0.58,FACE,SIDE,EARTH)
			return
	# Bank faces close the gap between the water and the higher promenade.
	var floor_at := p-Y*.065 if wet else p
	_plane(floor_at,X*.5,Z*.5,tone)
	if wet or ground=="road":
		for i: int in 4:
			if not (edges & (1<<i)): continue
			var side := Vector3(DIRS[i].x,0,DIRS[i].y)
			var along := side.cross(Y)*.5
			if wet:
				_plane(p+side*.5-Y*.033,along,Y*.033,FACE)
			_plane(floor_at+side*.448+Y*.01,along,side*.052,ROOF if wet else CURB)
		if wet and seedling%3==0:
			_plane(floor_at+Y*.02,(X-Z)*.23,(X+Z)*.046,ROOF)
	if detail.has("ridge"):
		_spire(p,.62,detail.ridge*.79,STONE,ROOF)
	elif detail.get("bridge",false) or kind=="bridge":
		_box(p,.99,.99,.105,ROAD,FACE,SIDE)
		for i: int in 3: _plane(p+Y*.12+X*(i-1)*.35,X*.05,Z*.48,LIGHT)
	elif layers>0:
		var h := .13 if stack==["floor"] else 1.67 if "wall" in stack or "door" in stack else .57
		_box(p,.99,.99,h,ROOF,FACE,SIDE)
		if "roof" in stack: _roof(p+Y*h,.51,.52,.32,LIGHT)
		if "door" in stack: _plane(p+Z*.51+Y*.68,X*.28,Y*.68,SHADOW)
		if "flag" in stack: _standard(p+Y*h)
	else:
		_landmark(p,kind,seedling)

func _landmark(p: Vector3, kind: String, seedling: int) -> void:
	match kind:
		"home","tavern","shop","town","room":
			house(p,kind)
		"well":
			_box(p,.99,.99,.4,LIGHT,FACE,SIDE)
			_plane(p+Y*.41,X*.305,Z*.305,WATER)
			for x: int in [-1,1]:
				_box(p+X*(.41*x),.12,.12,1.25,LIGHT,LIGHT,ROOF)
			_roof(p+Y*1.25,.65,.51,.4,ROOF)
		"dungeon","gate","rift","shadow","exit","shrine","altar","washdoor":
			_arch(p)
		"stairs":
			for i: int in 4:
				_box(p+Z*(.51-i*.34),1.20,.34,.17+.23*i,LIGHT,FACE,SIDE)
		"tree","yggdrasil":
			var h := 2.02+seedling*.011 if kind=="tree" else 4.2
			_box(p,.19,.19,h*.45,FACE,FACE,SIDE)
			_spire(p+Y*h*.16,h*.31,h*.62,Color("116766"),Color("22aaa1"))
			_spire(p+Y*h*.42,h*.24,h*.58,Color("15877e"),Color("4ce4ba"))
		"bush","herb","mushroom":
			_spire(p,.41,.43,Color("187273"),Color("2db29d"))
		"ore","ice_fault","veil_nest":
			_spire(p,.55,.74,FACE,ROOF)
			_spire(p+X*.28+Z*.18,.28,.46,SIDE,LIGHT)
		"lamp","lantern","lens_pole":
			_box(p,.115,.115,1.13,FACE,ROOF,FACE)
			_box(p+Y*1.13,.29,.29,.34,LINE,LIGHT,LIGHT)
		"campfire","stove","furnace","hearth":
			_box(p,.91,.88,.31,FACE,SIDE,EARTH)
			_spire(p+Y*.32,.34,.82,LIGHT,LINE)
			if kind!="campfire": _box(p-Z*.29,.76,.38,1.56,LIGHT,FACE,SIDE)
		"solid","wall","block","crate","chest","bar","brew","linen_cupboard","market":
			_box(p,.9,.84,.78,ROOF,FACE,SIDE)
		"table","workbench","classmate","clinic_desk","apothecary","lender","lost":
			_box(p,.64,.48,.58,FACE,SIDE,EARTH)
			_box(p+Y*.58,1.49,.91,.13,LIGHT,ROOF,FACE)
		"bed","ward_bed":
			_box(p,1.25,1.84,.41,ROOF,FACE,SIDE)
			_box(p-Z*.83,1.26,.16,.86,LIGHT,FACE,SIDE)
			_box(p+Y*.42-Z*.53,.91,.36,.11,LINE,ROOF,FACE)
		"market_bakery","market_radio","orchard_stall","diner","market_bus","tram","stall":
			_awning(p,kind=="stall")
		"reflection","cold_cistern":
			_plane(p+Y*.016,X*.78,Z*.74,WATER)
		"shuttle","telescope","signal_array","research_lab","blackboard","shower","practice","demon_palace":
			_box(p,1.1,.77,.32,FACE,SIDE,EARTH)
			_spire(p+Y*.32,.46,1.29,ROOF,LIGHT)

func _spire(p: Vector3, radius: float, height: float, dark: Color, bright: Color) -> void:
	var apex := p+Y*height
	var a := p+X*radius
	for i: int in 6:
		var dir: Vector3 = HEX[i]
		var b: Vector3 = p+dir*radius
		_triangle(a,b,apex,dark.lerp(bright,.5+.36*dir.z-.14*dir.x))
		a = b

func _awning(p: Vector3, small: bool) -> void:
	var w := .49 if small else 1.2
	for i: int in [-1,1]:
		_box(p+X*w*i*.82,.12,.12,1.29,ROOF,ROOF,FACE)
	for i: int in 5:
		_plane(p+X*(i-2)*.4*w+Y*1.29,X*w*.2,Z*.59-Y*.16,LINE if i%2 else ROOF)
	_box(p,1.8*w,.74,.56,ROOF,FACE,SIDE)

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

func house(p: Vector3, kind: String, full: bool = false) -> void:
	# Preserve the footprint. Compress vertical dimensions so a high roof
	# cannot obscure the entire street on its far side.
	if full:
		_street_house(p,kind)
		return
	var w := 1.39
	var d := 1.39
	var h := 1.93 if kind=="town" else 1.82 if kind=="tavern" else 1.67
	var rise := .75 if kind=="shop" else 1.02
	var tint: Color = {"home":Color("29c8dc"),"shop":Color("2fa699"),"town":Color("578ed7"),"tavern":Color("467ec0")}.get(kind,ROOF)
	_box(p,w*2,d*2,h,FACE,FACE,SIDE)
	var entrance := p+Z*(d+.028)
	_plane(entrance+Y*.65,X*.43,Y*.65,LIGHT)
	_plane(entrance+Z*.02+Y*.59,X*.29,Y*.59,SHADOW)
	_plane(entrance+Z*.19+Y*.05,X*.44,Z*.23,LINE)
	for side: int in [-1,1]:
		var front := p+Z*side*(d+.018)
		var end := p+X*side*(w+.018)
		for i: int in [-1,1]:
			_plane(front+X*i*(w-.055)+Y*h*.5,X*.055,Y*h*.5,ROOF)
			_plane(front+X*i*.91+Y*.92,X*.19,Y*.28,LINE)
			_plane(end+Z*i*.67+Y*.9,Z*.17,Y*.26,LIGHT)
		_plane(front+Y*.26,X*w,Y*.057,ROOF)
		_plane(end+Y*.26,Z*d,Y*.057,FACE)
	var top := p+Y*h
	_roof(top,w+.13,d+.12,rise,tint)
	var flue := top+X*(w-.58)*(1 if kind=="tavern" else -1)-Z*.43
	_box(flue,.41,.4,rise+.37,LINE,ROOF,FACE)
	_box(flue+Y*(rise+.34),.53,.52,.14,LIGHT,FACE,SIDE)
	if kind=="town": _standard(top+Y*rise)
	if kind=="tavern":
		var dormer := top+Z*(d-.32)+Y*.19
		_box(dormer,.87,.66,.43,FACE,FACE,SIDE)
		_plane(dormer+Z*.34+Y*.24,X*.22,Y*.2,LINE)
		_roof(dormer+Y*.43,.56,.4,.34,ROOF)
	if kind=="shop":
		for i: int in 5:
			_plane(entrance+Y*1.28+X*(i-2)*.445+Z*.29,X*.224,Z*.33-Y*.13,LINE if i%2 else ROOF)

func _street_house(p: Vector3, kind: String) -> void:
	# The opening, window bays, overhang, dormers and chimney share the
	# street house's plan. Only elevation is compressed at this scale.
	var h := 2.4 if kind=="tavern" else 2.22 if kind=="shop" else 2.28
	var rise := 2.4 if kind=="tavern" else 1.8 if kind=="shop" else 2.1
	var top := p+Y*h
	var tint := Color("346eac") if kind=="tavern" else Color("18978b") if kind=="shop" else Color("1897b0")
	_box(p,15.,11.,h,FACE,FACE,SIDE)
	for side: float in [-1,1]:
		var wall := p+Z*5.52*side
		var end := p+X*7.52*side
		for bay: float in [-5.9,-2.86,2.86,5.9]:
			_plane(wall+X*bay+Y*1.13,X*.51,Y*.46,LINE)
		for post: float in [-7.42,-4.36,-1.36,1.36,4.36,7.42]:
			_plane(wall+X*post+Y*h*.5,X*.091,Y*h*.5,ROOF)
		for bay: float in [-4.06,1.36]:
			_plane(end+Z*bay*side+Y*1.13,Z*.54,Y*.46,LIGHT)
		if kind=="shop":
			for k: int in 9:
				_plane(p+Z*6.03+X*(4.36*side+.62*(k-4))+Y*1.53,X*.31,Z*.51-Y*.16,LINE if k%2 else ROOF)
	var door := p+Z*5.56
	_plane(door+Y*.79,X*.94,Y*.79,LIGHT)
	_plane(door+Z*.02+Y*.73,X*.79,Y*.73,SHADOW)
	_plane(door+Z*.24+Y*.04,X*.92,Z*.31,LINE)
	_roof(top,7.84,6.,rise,tint)
	for side: float in [-1,1]:
		for k: int in [1,2,3]:
			_plane(top+Z*side*k*1.5+Y*(rise*(1.-k*.25)+.018),X*7.82,Z*.036,tint.lightened(.22))
	var flue := top+X*(5.12 if kind=="tavern" else -5.12)-Z*1.68
	_box(flue,.87,.81,rise+.49,LINE,ROOF,FACE)
	var windows: Array = [-3.92,3.92] if kind=="tavern" else [-3.92] if kind=="shop" else [0.]
	for x: float in windows:
		var dormer := top+X*x+Z*3.75+Y*rise*.25
		_box(dormer,1.96,1.5,.85,FACE,FACE,SIDE)
		_plane(dormer+Z*.77+Y*.43,X*.45,Y*.29,LINE)
		_roof(dormer+Y*.85,1.13,1.,.54,ROOF)

func _standard(p: Vector3) -> void:
	_box(p,.105,.105,1.12,LINE,LINE,LIGHT)
	_plane(p+Y*.86+X*.36,X*.36,Y*.24,Color("64ffe3"))

func _roof(p: Vector3, length: float, depth: float, height: float, tint: Color) -> void:
	var eave := Z*depth
	var apex := Y*height
	var ridge := X*length
	for i: int in [-1,1]:
		var slope := (apex-eave*i)*.5
		var center := p+(apex+eave*i)*.5
		_plane(center,ridge,slope,tint if i==1 else tint.darkened(.25))
		_plane(p+eave*i+Y*.025,ridge,Y*.067,LIGHT)
		_triangle(p+ridge*i+eave,p+ridge*i-eave,p+ridge*i+apex,SIDE)
		for j: int in [-1,1]:
			_plane(center+ridge*j+Y*.035,X*.067,slope,LIGHT)
	_plane(p+apex+Y*.02,ridge,Z*.092,LINE)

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
	_plane(p-z+y,x,y,front.darkened(.14))
	_plane(p-x+y,z,y,right.lightened(.08))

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
