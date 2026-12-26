extends RefCounted
## Persistent surface per chunk. All coordinates are absolute so roads, floor
## joints, wind on water and seams agree even across a negative chunk index.

const State = preload("res://core/state.gd")
const FINISH: Shader = preload("res://pilgrimage3d/ground_finish.gdshader")
const DIRECTIONS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const MEADOW := [Color("4b6847"),Color("606e42"),Color("966f42"),Color("9eb5bc")]
const WILD := [Color("63904e"),Color("386957"),Color("854736"),Color("477970"),
	Color("ba9259"),Color("423656"),Color("76a482")]
const ROCK := [Color("756f70"),Color("545b54"),Color("804f43"),Color("627981"),
	Color("a7886b"),Color("493d63"),Color("aaa394")]
const FIRE := [Color("cc601e"),Color("96b93b"),Color("e24317"),Color("0d8897"),
	Color("e99c39"),Color("8926ba"),Color("fabf46")]
const FLOWERS := [Color("fff1ad"),Color("ffad62"),Color("f08776"),Color("dfb3ee")]
const LEAVES := [Color("d66a32"),Color("e7a436"),Color("ae4227"),Color("f3bc5b")]
enum Climate { DRY, MIST, RAIN, STORM, FROST, SNOW }
const TIMBER := Color("57322a")
const OAK := Color("895238")
const COPPER := Color("c58a50")
const BRASS := Color("e1b865")
const IRON := Color("35333b")
const UP := Vector3.UP
const EAST := Vector3.RIGHT
const SOUTH := Vector3.BACK
enum Kind { MATTE, GRASS, LANE, STONE, PINE, RUG, WATER, RIFT, LIGHT, MASONRY }

static var _materials: Dictionary = {}
static var _cut_materials: Dictionary = {}
# Only these two 8 m terrain chunks cross the length of the Old Mines ramp.
const ADIT_TILES:=[Vector2i(1,-1),Vector2i(1,-2)]
static var _grain: ImageTexture

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _faces := PackedInt32Array()
var _colors := PackedColorArray()
var _type := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var rows_ready := 0
var _season := 0
var _room := false
var _thresholds: Array[Rect2i] = []
var _foundation:=Rect2i()
var _windows := PackedVector3Array()
var _below := false
var _keeper := ""
var _wide := EAST
var _in := SOUTH

static func build(world: RefCounted, s: State, rect: Rect2i) -> Node3D:
	var builder := new()
	return builder.finish(world,s,rect)

static func climate(s: State) -> int:
	if s.mode!="field": return Climate.DRY
	match s.weather:
		"storm": return Climate.STORM
		"rain","drizzle": return Climate.RAIN
		"snow": return Climate.SNOW
	if int((s.day-1)/7.0)%4 == 3: return Climate.FROST
	return Climate.MIST if s.weather=="fog" else Climate.DRY

# A shift in weather swaps surfaces across the visible cells. Mesh geometry,
# neighbouring sessions and the world generator remain untouched.
static func apply_climate(chunks: Dictionary, s: State) -> void:
	var paint := _material(s.flags.get("reduced",false),climate(s))
	for tile: MeshInstance3D in chunks.values():
		if tile.mesh:
			tile.set_surface_override_material(0,paint)

# Terrain remains a continuous physical surface for all overworld walking.
# Only the two batches covering the shaft receive the aperture material.
# Weather changes can replace their material in-place at any time.
static func expose_mine(chunks:Dictionary,opened:bool)->void:
	for key:Vector2i in ADIT_TILES:
		var tile:=chunks.get(key) as MeshInstance3D
		if not tile or not tile.mesh:continue
		var material:=tile.get_active_material(0) as ShaderMaterial
		if not material:continue
		if material.has_meta("ground_paint"):
			if not opened:tile.set_surface_override_material(0,material.get_meta("ground_paint"))
			continue
		if not opened:continue
		if not _cut_materials.has(material):
			var cut:=material.duplicate() as ShaderMaterial
			cut.set_shader_parameter("open_mine",true)
			cut.set_meta("ground_paint",material)
			_cut_materials[material]=cut
		tile.set_surface_override_material(0,_cut_materials[material])

static func _material(still: bool, sky: int = Climate.DRY) -> ShaderMaterial:
	var key := 2*sky+int(still)
	if _materials.has(key):
		return _materials[key]
	if _grain == null:
		# A small, tileable field shared by all finishes. Channels vary in
		# spatial frequency so thin woodgrain and pooled shadow don't coincide.
		var rng := RandomNumberGenerator.new()
		rng.seed = 82918
		var source := Image.create(96,96,false,Image.FORMAT_RGB8)
		for y: int in 96:
			for x: int in 96:
				source.set_pixel(x,y,Color(rng.randf(),rng.randf(),rng.randf()))
		var tex := Image.create(96,96,false,Image.FORMAT_RGB8)
		for y: int in 96:
			for x: int in 96:
				var v := source.get_pixel(x,y)
				var u := x % 6
				var w := y % 6
				var x1 := x-u
				var y1 := y-w
				var x2 := (x1+6)%96
				var y2 := (y1+6)%96
				var a := lerpf(source.get_pixel(x1,y1).g,source.get_pixel(x2,y1).g,u/6.0)
				var b := lerpf(source.get_pixel(x1,y2).g,source.get_pixel(x2,y2).g,u/6.0)
				v.g = lerpf(a,b,w/6.0)
				tex.set_pixel(x,y,v)
		tex.generate_mipmaps()
		_grain = ImageTexture.create_from_image(tex)
	var paint := ShaderMaterial.new()
	paint.shader = FINISH
	paint.set_shader_parameter("fleck",_grain)
	paint.set_shader_parameter("flow",0.0 if still else 1.0)
	paint.set_shader_parameter("rain",[0.0,0.21,0.77,1.0,0.0,0.0][sky])
	paint.set_shader_parameter("frost",1.0 if sky==Climate.SNOW else 0.62 if sky==Climate.FROST else 0.0)
	_materials[key] = paint
	return paint

# A single builder owns one rectangle. A moving camera can budget rows on
# earlier frames. The same row order and per-cell RNG are used for teleports.
func prepare_rows(world: RefCounted, s: State, rect: Rect2i, count: int) -> void:
	if rows_ready >= rect.size.y or count <= 0: return
	_season = int((s.day-1)/7.0)%4
	_room = s.mode == "room"
	if rows_ready==0 and s.mode=="field" and "anchors" in world:
		# Check the whole footprint even if the portal lives in the next
		# chunk. Only loose decoration yields to steps, footings and rails.
		for a:Dictionary in world.anchors:
			if a.id=="home" and a.get("full_size",false):
				_foundation=preload("res://world/southbank.gd").footprint(a.p)
			if not a.has("approach"): continue
			var footprint := Rect2i(a.p,Vector2i.ONE).grow(2 if a.id=="dungeon0" else 1)
			if rect.intersects(footprint): _thresholds.append(footprint)
	_below = s.mode == "dungeon"
	_keeper = s.flags.get("law","")
	var stop := mini(rows_ready+count,rect.size.y)
	for y: int in range(rect.position.y+rows_ready,rect.position.y+stop):
		for x: int in range(rect.position.x,rect.end.x):
			var p := Vector2i(x,y)
			# The inclined mine floor is one continuous mesh.
			if _below and s.place=="dungeon0" and s.floor_no==1 and y>=12 and absi(x+11)<=1:continue
			var tile: Dictionary = world.tile(p)
			if tile.ground == "wall":
				continue
			_rng.seed = (s.seed_value ^ x*338357 ^ y*3817237) & 0x7fffffff
			_cell(p,tile,world,s)
	rows_ready = stop

func finish(world: RefCounted, s: State, rect: Rect2i) -> MeshInstance3D:
	prepare_rows(world,s,rect,rect.size.y)
	var out := MeshInstance3D.new()
	if _verts.is_empty():
		return out
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_INDEX] = _faces
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _type
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_material(s.flags.get("reduced",false),climate(s)))
	out.mesh = mesh
	if not _windows.is_empty():
		out.set_meta(&"panes",_windows)
	return out

func _cell(p: Vector2i,tile: Dictionary,world: RefCounted,s: State) -> void:
	var center := Vector3(p.x,0,p.y)
	if _foundation.has_point(p):
		# Keep grass, wet cobbles and autumn leaves off the timber floor.
		_flat(center-UP*.055,TIMBER,Kind.MATTE,0)
		return
	var biome: int = tile.region
	var ground: String = tile.ground
	var mask := 0
	var wet := ground in ["water","hazard"]
	# Low four bits mark exposed edges. The upper four mark water beside
	# dry ground, or a diagonal bank around a bend on the water surface.
	var waterside := 0
	var depths := Vector4.ZERO
	for side: int in 4:
		var d: Vector2i = DIRECTIONS[side]
		var next: Dictionary = world.tile(p+d)
		var outward := Vector3(d.x,0,d.y)
		if next.ground == "water":
			waterside |= 1 << (side+4)
			if ground == "water":
				depths[side] = float(next.get("depth",0))
		if next.ground == "wall":
			var first:=_type.size()
			if _room and side==2 and p.y==5 and abs(p.x)<=1 and s.flags.get("southbank",false) and s.place in ["home","tavern","shop"]:
				# Clear 1.58 m between jambs, in the same place as the street shell.
				if p.x!=0:
					_wide=EAST
					_in=SOUTH
					_box(center+outward*.54+Vector3(signi(p.x)*.15,1.4,0),.7,2.84,.18,Color("ab896a"))
			else:
				_wall(center+outward*0.54,side,biome,s.place)
			if _room:
				# Mark the complete wall, including posts and trim, so a
				# camera outside this particular face sees cleanly inside.
				for k in range(first,_type.size()):
					_type[k].y=-float(side+1)
		elif wet and not next.ground in ["water","hazard"]:
			_bank(center+outward*0.5,-outward,ground=="water")
		# Indoors the navigation lane under the runner is still the same
		# timber floor. Only real walls should darken the boards.
		if (not _room and (wet or ground=="road") and next.ground != ground) or next.ground == "wall":
			mask |= 1 << side
	_wide = EAST
	_in = SOUTH
	if _room:
		_plank(center,p,s.place,mask)
		# A one-sided ceiling and underside joists stay in this same batch.
		# Above the roof plane a camera looks straight into the room.
		_face(center+UP*2.78,SOUTH*.505,EAST*.505,-UP,Color("775039"),Kind.PINE,-8)
		if posmod(p.x,3)==0:
			_face(center+UP*2.61,SOUTH*.501,EAST*.083,-UP,TIMBER,Kind.PINE,-8)
			for d: float in [-1.,1.]:
				_face(center+UP*2.695+EAST*.082*d,SOUTH*.501*d,UP*.085,EAST*d,OAK,Kind.PINE,-8)
	elif ground == "water":
		var base := Color("114154")
		_flat(center-UP*0.065,base,Kind.WATER,mask)
		var start := _colors.size()-4
		var depth := float(tile.get("depth",0))
		for i: int in 4:
			# NW, NE, SE, SW. Share one depth sample between adjoining
			# chunks and round the shallows around projecting banks.
			var before := (i+3)%4
			var open_corner := (mask & ((1<<i)|(1<<before))) == 0
			if depth==0.0 and not open_corner: continue
			var diagonal: Dictionary = world.tile(p+DIRECTIONS[before]+DIRECTIONS[i])
			if open_corner and diagonal.ground != "water":
				mask |= 1 << (i+4)
			if depth>0.0:
				var total := depth+depths[before]+depths[i]+float(diagonal.get("depth",0))
				_colors[start+i] = Color(base,1.0-total/12.0)
		for i: int in 4:
			_type[start+i] = Vector2(Kind.WATER,mask)
	elif wet:
		_flat(center-UP*0.065,FIRE[biome],Kind.RIFT,mask)
	elif tile.has("ridge"):
		_flat(center,ROCK[biome],Kind.STONE,mask|waterside)
		_ridge(center,tile.ridge)
	elif tile.get("bridge",false):
		_crossing(center)
	elif _below or ground=="stone":
		var tone: Color = ROCK[biome]
		if ground=="road":
			tone = tone.lerp(Color("bd976d"),0.23)
		if ground=="grass":
			tone = tone.lerp(WILD[biome],0.4)
		_flat(center,tone,Kind.STONE,mask|waterside)
		if _below:
			_weathered_stone(center,tone,mask)
		elif _rng.randf()<0.16:
			_gravel(center,tone)
	elif ground == "grass" or ground == "road":
		var tone: Color = MEADOW[_season] if biome==0 else WILD[biome]
		if _keeper=="heal" and biome==1:
			tone = tone.lerp(MEADOW[0],0.48)
		if _keeper=="haven" and ground=="road":
			tone = tone.lerp(Color("66eacf"),0.4)
		_flat(center,tone,Kind.LANE if ground=="road" else Kind.GRASS,mask|waterside)
		for footprint:Rect2i in _thresholds:
			if footprint.has_point(p): return
		if tile.get("ivy",false):
			_ivy(center)
		elif ground=="grass" and not tile.solid:
			_blades(center,tone)
		if biome==0 and _season==2 and (ground=="grass" or mask!=0):
			_litter(center)
		elif ground=="road" and _rng.randf()<0.14:
			_gravel(center,Color("96765b"))

func _crossing(center: Vector3) -> void:
	_flat(center,Color("39343d"),Kind.PINE)
	for i: int in 4:
		var deck := center+EAST*(i*0.25-0.375)+UP*0.049
		_box(deck,0.239,0.093,1.016,OAK.lightened(_rng.randf_range(0.03,0.14)))
		for sign_y: int in [-1,1]:
			_box(deck+SOUTH*(sign_y*0.397)+UP*0.049,0.027,0.012,0.027,IRON)
	if int(center.x)%2==0:
		for sign_y: int in [-1,1]:
			var at := center+SOUTH*sign_y*0.497
			_box(at+UP*0.17,0.136,0.55,0.113,TIMBER)
			_box(at+UP*0.36,0.147,0.07,0.126,COPPER)
			_box(at+UP*0.46,0.136,0.025,0.113,BRASS)

func _ridge(center: Vector3,rise: int) -> void:
	# Slate columns broken along a brass seam. Their bases remain impassable.
	var height := _rng.randf_range(0.68,0.90)*rise
	var spin := _rng.randf_range(-0.32,0.32)
	var peak := center+UP*height+Vector3(_rng.randf_range(-0.15,0.15),0,_rng.randf_range(-0.15,0.15))
	var hue := Color("565568").lerp(Color("817888"),_rng.randf())
	var crest := Color("d7e9ec") if rise==4 or _season==3 else hue.lightened(0.18)
	var ring := PackedVector3Array()
	for i: int in 7:
		var u := EAST.rotated(UP,spin+TAU*i/7.0)
		ring.append(u*_rng.randf_range(0.57,0.71))
	for i: int in 7:
		var a := ring[i]
		var b := ring[(i+1)%7]
		var shoulder := center.lerp(peak,0.76)
		var top_a := shoulder+a*0.67
		var top_b := shoulder+b*0.67
		var shade := hue.darkened(_rng.randf_range(0,0.24))
		_triangle(center+a,center+b,top_b,shade)
		_triangle(center+a,top_b,top_a,shade.lightened(0.08))
		_triangle(top_a,top_b,peak,crest.darkened(_rng.randf_range(0,0.12)))
		var mid := center.lerp(peak,0.41)
		var left := mid+a*0.855
		var right := mid+b*0.855
		_triangle(left,right,left+UP*0.058,Color("bf9364"))
		_triangle(left+UP*0.058,right,right+UP*0.056,Color("8b6044"))

func _ivy(center: Vector3) -> void:
	for i: int in 5:
		var axis := EAST.rotated(UP,TAU*(i*0.2+_rng.randf_range(-0.04,0.04)))
		var stem := center+UP*0.021
		var tip := center+axis*0.24+UP*_rng.randf_range(0.14,0.33)
		_blade(stem,tip,Color("763531"),0.023)
		for k: int in [-1,0,1]:
			var toward := axis.rotated(UP,k*1.08)
			var across := UP.cross(toward)*0.074
			var point := tip+toward*0.233+UP*0.052
			var fold := tip.lerp(point,0.39)
			_triangle(tip,point,fold+across,Color("af2534"))
			_triangle(tip,fold-across,point,Color("ec6443"))
		_face(tip+UP*0.03,EAST*0.027,SOUTH*0.027,UP,Color("ffd06d"))

func _plank(center: Vector3,p: Vector2i,place: String,mask: int) -> void:
	var base := Color("755343") if place=="home" else Color("694c3b")
	_flat(center,base,Kind.PINE,mask)
	if absi(p.x)<=1 and p.y>=0 and p.y<=4:
		var carpet := Color("702935") if place=="home" else Color("196165") if place=="tavern" else Color("394469")
		var width := 1.0 if p.x==0 else 0.39
		var h := center+UP*0.013-EAST*signi(p.x)*0.305
		_face(h,EAST*width*0.5,SOUTH*0.5,UP,carpet,Kind.RUG)
		if p.y in [0,4]:
			_face(h+UP*0.003+SOUTH*(-0.43 if p.y==0 else 0.43),EAST*width*0.5,SOUTH*0.018,UP,BRASS)
	if p==Vector2i(0,5):
		_box(center+UP*0.02,1,0.05,0.54,OAK)
		for i: int in [-1,1]:
			_box(center+EAST*i*0.41+UP*0.046,0.052,0.012,0.55,BRASS)

func _wall(at: Vector3,side: int,biome: int,place: String) -> void:
	_in = [SOUTH,-EAST,-SOUTH,EAST][side]
	_wide = UP.cross(_in)
	var post := int(at.dot(_wide))
	var front := side==1 or side==2
	if _room:
		var tall := 2.81
		_box(at+UP*(tall*0.5-0.12),1.0,tall+0.24,0.19,Color("ab896a"))
		_box(at+UP*tall,1.0,0.13,0.25,TIMBER)
		_box(at+UP*0.105,1.0,0.21,0.24,OAK)
		_box(at+UP*0.65,1.0,0.072,0.24,OAK)
		_box(at+UP*2.19,1.0,0.085,0.22,OAK)
		if posmod(post,3)==0:
			_box(at+UP*1.19,0.18,2.48,0.32,TIMBER)
			_box(at+UP*0.31,0.23,0.14,0.36,OAK)
			_box(at+UP*1.93,0.20,0.065,0.35,COPPER)
		elif posmod(post,6)==1:
			_window(at+UP*1.51+_in*0.112,place)
	else:
		var tone: Color = ROCK[biome]
		var height := 0.26 if front else _rng.randf_range(1.48,1.70)
		_box(at+UP*(height*0.5-0.46),1.0,height+0.92,0.38,tone.darkened(0.23),Kind.MASONRY)
		_box(at+UP*height,1.005,0.11,0.48,tone.lightened(0.02),Kind.STONE)
		_box(at+UP*0.075,1.0,0.22,0.47,tone.darkened(0.35),Kind.MASONRY)
		if not front and posmod(post,4)==1:
			var point := at+_in*0.20
			_box(point+UP*(height*0.5),0.18,height+0.26,0.14,TIMBER)
			for n: float in [0.3,1.39]:
				_box(point+UP*n,0.20,0.082,0.18,IRON)
			var lamp := point+UP*1.08+_in*0.13
			_box(lamp,0.16,0.28,0.16,Color("ffbd56"),Kind.LIGHT)
			for k: int in [-1,1]:
				_box(lamp+UP*k*0.15,0.225,0.045,0.215,IRON)
				_box(lamp+_wide*k*0.08+_in*0.087,0.015,0.30,0.018,COPPER)

func _window(at: Vector3,place:String) -> void:
	_windows.append(at+_in*0.106)
	_windows.append(_in)
	_box(at,0.82,1.08,0.075,TIMBER)
	_box(at+_in*0.048,0.68,0.96,0.042,Color("f9b752") if place=="tavern" else Color("ffdf9c"),Kind.LIGHT)
	_box(at+_in*0.082,0.042,0.98,0.04,OAK)
	for sign_y: float in [-1.0,1.0]:
		_box(at+UP*0.15*sign_y+_in*0.082,0.71,0.038,0.04,OAK)
		_box(at+UP*0.535*sign_y,0.93,0.061,0.27,TIMBER)

func _bank(at: Vector3,inward: Vector3,water: bool) -> void:
	_in = inward
	_wide = UP.cross(_in)
	var dirt := Color("685040") if water else Color("372c39")
	_box(at+UP*(-0.065),1,0.126,0.065,dirt)
	for n: int in 3:
		var stone := at+_wide*(float(n-1)*0.305+_rng.randf_range(-0.05,0.05))+_in*_rng.randf_range(-0.015,0.065)
		var h := _rng.randf_range(0.08,0.17)
		_rock(stone-UP*0.056,_rng.randf_range(0.07,0.166),h,dirt.lightened(_rng.randf()*0.23))
	if water and _rng.randf()<0.45:
		for i: int in 5:
			var root := at+_wide*_rng.randf_range(-0.16,0.16)+_in*0.11-UP*0.07
			var end := root+UP*_rng.randf_range(0.18,0.37)+_wide*_rng.randf_range(-0.12,0.12)
			_blade(root,end,Color("929443"),0.027)

func _gravel(at: Vector3,base: Color) -> void:
	for i: int in 3:
		var p := at+Vector3(_rng.randf_range(-0.35,0.35),0.007,_rng.randf_range(-0.175,0.175))
		_face(p,EAST*_rng.randf_range(0.02,0.068),SOUTH*0.029,UP,base.lightened(_rng.randf_range(0.03,0.21)))

func _rock(p: Vector3,r: float,h: float,color: Color) -> void:
	var top := p+Vector3(r*0.18,h*0.84,r*0.097)
	var step := float(TAU/5.0)
	var side := EAST.rotated(UP,_rng.randf_range(0.0,TAU))*r
	var previous := p+side
	for i: int in range(1,6):
		var next := p+side.rotated(UP,step*i)
		_triangle(previous,next,top,color)
		previous = next

func _triangle(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	var i := _verts.size()
	for v: Vector3 in [a,b,c]:
		_verts.append(v)
		_colors.append(color)
		_normals.append(normal)
		_type.append(Vector2.ZERO)
	_faces.append(i)
	_faces.append(i+2)
	_faces.append(i+1)

func _weathered_stone(center: Vector3,tone: Color,mask: int) -> void:
	if _rng.randf()<0.22:
		var crack := center+Vector3(_rng.randf_range(-0.32,0.32),0.004,_rng.randf_range(-0.34,0.34))
		var stroke := EAST.rotated(UP,_rng.randf_range(0.0,TAU))
		for i: int in 4:
			var step := stroke.rotated(UP,_rng.randf_range(-0.78,0.78))*_rng.randf_range(0.025,0.073)
			_face(crack+step,step,step.cross(UP).normalized()*(0.015-0.003*i),UP,tone.darkened(0.56))
			crack += 2.0*step
	for i: int in 4:
		if mask&(1<<i):
			var wall := EAST.rotated(UP,(1-i)*PI/2.0)
			var side := wall.cross(UP)
			var near := center+wall*0.22+side*_rng.randf_range(-0.22,0.22)
			for j: int in _rng.randi_range(2,6):
				var r := _rng.randf_range(0.036,0.135)
				var p := near+wall*_rng.randf_range(-0.16,0.06)+side*_rng.randf_range(-0.185,0.185)
				_rock(p,r,r*_rng.randf_range(0.5,1.8),tone.darkened(_rng.randf_range(0.07,0.42)))
			if _rng.randf()<0.22:
				_blades(near,Color("48663e"))

func _litter(at: Vector3) -> void:
	if _rng.randf()>0.44: return
	var pile := at+Vector3(_rng.randf_range(-0.30,0.30),0.011,_rng.randf_range(-0.30,0.30))
	for i: int in _rng.randi_range(2,5):
		var root := pile+Vector3(_rng.randf_range(-0.21,0.21),i*0.001,_rng.randf_range(-0.21,0.21))
		var axis := EAST.rotated(UP,_rng.randf_range(0.0,TAU))
		var lean := axis.cross(UP)*_rng.randf_range(0.029,0.047)
		var tip := root+axis*_rng.randf_range(0.098,0.185)+UP*0.021
		var fold := root.lerp(tip,0.44)
		var hue: Color = LEAVES[_rng.randi_range(0,3)]
		_triangle(root,fold+lean,tip,hue)
		_triangle(root,tip,fold-lean,hue.darkened(0.19))

func _blades(at: Vector3,tint: Color) -> void:
	var softness := sin(1.07*at.x-0.23*at.z)+cos(at.z*1.59-at.x*0.19)
	var count := _rng.randi_range(2,5) if softness>0.05 else _rng.randi_range(0,1)
	var patch := at+Vector3(_rng.randf_range(-0.24,0.24),0,_rng.randf_range(-0.24,0.24))
	var bloom: bool = _rng.randf()<[0.46,0.32,0.09,0.0][_season]
	var petals: Color = FLOWERS[_rng.randi_range(0,3)]
	for i: int in count:
		var root := patch+Vector3(_rng.randf_range(-0.215,0.215),0.002,_rng.randf_range(-0.215,0.215))
		var growth := _rng.randf_range(0.11,0.23)
		if _season==3: growth*=0.52
		if _season==1: growth*=1.21
		for j: int in 4:
			var end := root+Vector3((j-1.5)*0.059,growth*_rng.randf_range(0.58,1.06),_rng.randf_range(-0.042,0.042))
			_blade(root,end,tint.lightened(_rng.randf_range(0.02,0.23)),0.023)
		if bloom and i%2==0:
			var tip := root+UP*growth
			for n: int in 4:
				var direction := EAST.rotated(UP,TAU*n*0.25+float(i))
				_face(tip+direction*0.033,direction*0.031+UP*0.014,direction.cross(UP)*0.023,UP,petals)
			_face(tip+UP*0.018,EAST*0.025,SOUTH*0.025,UP,Color("f7be39"))

func _blade(a: Vector3,b: Vector3,color: Color,radius: float) -> void:
	var offset := Vector3(radius,0,-radius)
	var i := _verts.size()
	for v: Vector3 in [a-offset,a+offset,b]:
		_verts.append(v)
		_normals.append(UP)
		_type.append(Vector2.ZERO)
	_colors.append(color.darkened(0.33))
	_colors.append(color.darkened(0.33))
	_colors.append(color)
	_faces.append(i)
	_faces.append(i+2)
	_faces.append(i+1)

func _flat(point: Vector3,tint: Color,kind: int,mask: int = 0) -> void:
	_face(point,EAST*0.5,SOUTH*0.5,UP,tint,kind,mask)

func _box(p: Vector3,w: float,h: float,d: float,tint: Color,kind: int = 0) -> void:
	var u := _wide*(w*0.5)
	var v := UP*(h*0.5)
	var f := _in*(d*0.5)
	_face(p+v,u,f,UP,tint,kind)
	_face(p+f,v,u,_in,tint,kind)
	_face(p-f,u,v,-_in,tint,kind)
	_face(p+u,f,v,_wide,tint,kind)
	_face(p-u,v,f,-_wide,tint,kind)

func _face(p: Vector3,u: Vector3,v: Vector3,normal: Vector3,tint: Color,kind: int = 0,mask: int = 0) -> void:
	var i := _verts.size()
	_verts.append(p-u-v)
	_verts.append(p+u-v)
	_verts.append(p+u+v)
	_verts.append(p-u+v)
	for corner: int in 4:
		_colors.append(tint)
		_normals.append(normal)
		_type.append(Vector2(kind,mask))
	_faces.append(i)
	_faces.append(i+1)
	_faces.append(i+2)
	_faces.append(i)
	_faces.append(i+2)
	_faces.append(i+3)
