extends Button
## Local relief, aligned to the world camera. One orthographic survey mesh is
## rendered only when its contents change. Walking shifts a window over it.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Southbank = preload("res://world/southbank.gd")
const Tiles = preload("res://pilgrimage3d/relief_tiles.gd")
const People = preload("res://pilgrimage3d/relief_people.gd")
const Touch = preload("res://ui/touch.gd")
const Nodes = preload("res://journey/nodes.gd")
const RIGHT := Vector2(0.70710678,-0.70710678)
const DOWN := Vector2(0.70710678,0.70710678)
const PROJECTION := Vector2i(560,320)
# Same render budget as the desktop lens; a square texture prevents stretching
# people and terrain vertically while the camera orbits.
const DIAL_PROJECTION := Vector2i(416,416)
var _resolution := PROJECTION
const SPAN := 30.0
const HOLD_SECONDS := .36
const NO_POINTER := -2
const MOUSE := -1
const Streets = preload("res://pilgrimage3d/district_streets.gd")
const Glacier = preload("res://pilgrimage3d/lys_surface.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const ICE_SCALE := .65
const RANGE := 18.0
const RADIUS := 12
const GOLD := Color("#ffcf68")
const GLINT := Color("#c6ffff")
const DARK := Color("#071720")
const MASK := """
shader_type canvas_item;
render_mode unshaded;
uniform vec2 shift = vec2(0.0);
uniform float span = 0.62;
void fragment(){
	vec2 xy = (UV - 0.5)*2.0;
	float r = length(xy);
	if (r > 1.0) {discard;}
	vec2 uv = 0.5 + (UV - 0.5)*span + shift;
	vec4 ground = texture(TEXTURE, uv);
	// Four diagonal taps pick out the window lights and glowing rooflines.
	vec2 d = 1.55 * TEXTURE_PIXEL_SIZE;
	vec3 glow = texture(TEXTURE,uv+d).rgb + texture(TEXTURE,uv-d).rgb;
	glow += texture(TEXTURE,uv+vec2(d.x,-d.y)).rgb + texture(TEXTURE,uv+vec2(-d.x,d.y)).rgb;
	ground.rgb += max(vec3(0.),glow*0.25-0.31) * vec3(.22,.46,.55);
	vec3 bg = vec3(0.014,0.077,0.112);
	float vignette = 1.0-smoothstep(0.77,0.965,r);
	vec3 ink = mix(bg, ground.rgb, ground.a*vignette);
	ink += vec3(0.015,0.14,0.155)*smoothstep(0.75,0.945,r);
	ink *= 0.96+0.04*cos(UV.y*358.14);
	float border = smoothstep(0.945,0.964,r) * (1.0-smoothstep(0.964,0.982,r));
	ink = mix(ink,vec3(0.35,0.89,0.87),border);
	ink += vec3(0.02,0.23,0.35)*(1.0-smoothstep(0.,0.057,abs(r-0.953)));
	COLOR = vec4(ink, 0.96*(1.0-smoothstep(0.985,1.0,r)));
}
"""
signal map_requested
var _projector: SubViewport
var _down := DOWN
var _right := RIGHT
var _camera: Camera3D
var _mesh: MeshInstance3D
var _crowd: People
var _people: Dictionary[String,Vector2]:
	get: return _crowd.positions
var _stride: Dictionary[String,float]:
	get: return _crowd.stride
var _lens: TextureRect
var _mask: ShaderMaterial
var _marks: Control
var _anchor := Vector2i.MAX
var _angle := 0.69
var _stamp: Array = []
var _shift := Vector2.INF
var _covered: Dictionary[Vector2i,bool] = {}
var _heights: Dictionary[Vector2i,int] = {}
var _position := Vector2.ZERO
var _direction := Vector2.DOWN
var _goal := Vector2.INF
var _pulse := 0
var _chunks: Dictionary[Vector2i,bool] = {}
var _forest: Dictionary[Vector2i,bool] = {}
var _bakes := 0
var _distance := RANGE
var _sheet: Glacier
var _datum := 0.0
var _small := Rect2()
var _large := Rect2()
var _pointer := NO_POINTER
var _held := 0.0
var _enlarged := false

func _init() -> void:
	name = "SurveyRelief"
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "Open map"
	accessibility_description = "Tap to open the atlas. Hold to enlarge the live map, then release to return."
	tooltip_text = "Tap for atlas  ·  Hold to enlarge"
	hide()

func _ready() -> void:
	set_process(false)
	pressed.connect(map_requested.emit)
	visibility_changed.connect(_visibility)
	get_viewport().size_changed.connect(_release)
	for key: String in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())

func _visibility() -> void:
	if not is_visible_in_tree(): _release()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_MOUSE_EXIT and _pointer==MOUSE: _release()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_PAUSED]:
		_release()

func _release() -> void:
	_pointer = NO_POINTER
	_held = 0.
	set_process(false)
	if _enlarged:
		_enlarged = false
		_fit(_small)
		_projector.size = _resolution
		_projector.render_target_update_mode = SubViewport.UPDATE_ONCE

func _fit(area: Rect2) -> void:
	if get_rect()!=area:
		position = area.position
		size = area.size

func _process(delta: float) -> void:
	if _pointer==NO_POINTER: return
	_held += delta
	if _held<HOLD_SECONDS: return
	set_process(false)
	_enlarged = true
	_fit(_large)
	_projector.size = _resolution*2
	_projector.render_target_update_mode = SubViewport.UPDATE_ONCE

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _projector or disabled: return
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _pointer!=NO_POINTER and ((event is InputEventScreenDrag and event.index==_pointer) or (event is InputEventMouseMotion and _pointer==MOUSE)):
			get_viewport().set_input_as_handled()
		return
	if event is not InputEventScreenTouch and not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		return
	var id: int = event.index if event is InputEventScreenTouch else MOUSE
	var inside := _has_point(get_global_transform_with_canvas().affine_inverse()*event.position)
	# Native touch and the synthetic mouse may both arrive. Only one contact
	# can own the survey. A release remains ours even outside the moved lens.
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		if inside or _pointer!=NO_POINTER: get_viewport().set_input_as_handled()
		return
	if event.pressed and not event.canceled:
		if not inside: return
		if _pointer==NO_POINTER:
			_pointer = id
			_held = 0.
			set_process(true)
		get_viewport().set_input_as_handled()
	elif id==_pointer:
		get_viewport().set_input_as_handled()
		var open: bool = inside and not event.canceled and not _enlarged
		_release()
		if open: map_requested.emit()

static func inspection_frame(clock: Rect2, canvas: Vector2, mobile: bool) -> Rect2:
	var safe := Touch.safe_bounds(canvas) if mobile else Rect2(Vector2.ZERO,canvas)
	if mobile:
		var side:=minf(620.,floorf(minf(safe.size.y*.67,safe.size.x*.50)))
		return Rect2((safe.get_center()-Vector2.ONE*side*.5).round(),Vector2.ONE*side)
	var top := maxf(safe.position.y+8.,clock.end.y+10.)
	var bottom := safe.end.y-(Touch.toolbar_side(safe)+20. if mobile else 82.)
	var width := floorf(minf(640.,minf(safe.size.x*.57,(bottom-top)*1.75))/7.)*7.
	var extent := Vector2(width,width/1.75).floor()
	return Rect2((Vector2(safe.get_center().x,(top+bottom)*.5)-extent*.5).floor(),extent)

func _create_lens() -> void:
	_projector = SubViewport.new()
	_camera = Camera3D.new()
	_mesh = MeshInstance3D.new()
	_lens = TextureRect.new()
	_mask = ShaderMaterial.new()
	_marks = Control.new()
	_projector.name = "TerrainSurvey"
	_projector.size = _resolution
	_projector.own_world_3d = true
	_projector.transparent_bg = true
	_projector.gui_disable_input = true
	_projector.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_projector.positional_shadow_atlas_size = 0
	add_child(_projector)
	_projector.add_child(_camera)
	_projector.add_child(_mesh)
	_crowd = People.new()
	_projector.add_child(_crowd)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.size = SPAN
	_camera.far = 74.0
	_camera.current = true
	_mask.shader = Shader.new()
	_mask.shader.code = MASK
	_lens.texture = _projector.get_texture()
	_lens.material = _mask
	_lens.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lens.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for piece: Control in [_lens,_marks]:
		add_child(piece)
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_paint)
	resized.connect(_marks.queue_redraw)

func _has_point(point: Vector2) -> bool:
	return size.x>0.0 and size.y>0.0 and ((point/size-Vector2.ONE*0.5)*2.0).length_squared()<=1.0

static func diameter(safe:Rect2)->float:
	return floorf(minf(164.,minf(safe.size.x*.149,safe.size.y*.23)))

static func frame(clock: Rect2, canvas: Vector2, mobile: bool) -> Rect2:
	var safe := Touch.safe_bounds(canvas) if mobile else Rect2(Vector2.ZERO,canvas)
	var top := clock.end.y+7.0
	var bottom := safe.end.y-82.0
	if mobile:
		if safe.size.x<700.:return Rect2()
		var side:=clock.size.x if clock.size.y==0. and clock.size.x>0. else diameter(safe)
		return Rect2(Vector2(clock.end.x-side,clock.end.y+4.).round(),Vector2.ONE*side)
	var height := minf(bottom-top,minf(182.0,clock.size.x*0.665))
	if height<100.0 or safe.size.x<700.0:
		return Rect2()
	var extent := Vector2(height*float(PROJECTION.x)/PROJECTION.y,height).floor()
	return Rect2(Vector2(clock.end.x-extent.x,top).floor(),extent)

func sync(s: State, world: World, track: String, clock: Rect2, mobile: bool, reduced: bool,
		allowed: bool, toast: Label = null, scene: Node = null, route_point:=Vector2.INF) -> void:
	if not allowed or not s or s.mode=="arena" or not is_node_ready():
		hide()
		return
	var canvas := get_parent_control().size if get_parent_control() else get_viewport_rect().size
	var area := frame(clock,canvas,mobile)
	if not area.has_area() or (toast and toast.visible and toast.get_rect().intersects(area)):
		hide()
		return
	var desired:=DIAL_PROJECTION if mobile else PROJECTION
	if _resolution!=desired:
		_resolution=desired
		if _projector:
			_release()
			_projector.size=_resolution
			_projector.render_target_update_mode=SubViewport.UPDATE_ONCE
	if not _projector:
		_create_lens()
	_small = area
	_large = inspection_frame(clock,canvas,mobile)
	_fit(_large if _enlarged else _small)
	show()
	var outdoor := s.mode in ["field","shadow_field"]
	var visited: Dictionary = s.visited
	if s.mode=="shadow_field":
		visited = s.flags.get("beyond",{}).get("shadow_world",{}).get("visited",{})
	var player := Vector2i(s.pos.round())
	var anchor := Vector2i((player.x+2)>>2,(player.y+2)>>2)*4
	var stamp := [s.get_instance_id(),world.get_instance_id(),s.seed_value,s.mode,s.place,
		s.floor_no,s.unlocked,s.day,s.flags.get("rift_tier",1),anchor,visited.size(),
		s.blocks.size(),Nodes.store(s).size(),int(s.elapsed*4.0)]
	# Only compare local changes. A large save may contain a whole continent
	# of charted ground, far more than the area covered by the lens.
	if stamp!=_stamp:
		if _stamp.is_empty() or stamp.slice(0,6)!=_stamp.slice(0,6):
			_crowd.clear()
		var changed := _stamp.is_empty() or stamp.slice(0,10)!=_stamp.slice(0,10)
		if not changed:
			changed = stamp[10]!=_stamp[10] or stamp[11]!=_stamp[11]
		if not changed and outdoor:
			changed = _local_edit(s,visited)
		if changed:
			_anchor = anchor
			_angle = 0.83 if s.mode=="dungeon" else 0.77 if s.mode=="room" else 0.69
			_distance = 20.5 if s.mode=="room" else RANGE
			_bake(s,world,visited,outdoor,scene)
		_stamp = stamp
	if _crowd.sync(scene,world.anchors,s.place,_anchor,_covered,reduced):
		_projector.render_target_update_mode = SubViewport.UPDATE_ONCE
	var goal := Vector2.INF
	var site := world.lookup(track)
	if not site.is_empty() and (s.mode!="field" or site.get("region",0)<=s.unlocked):
		if not outdoor or s.mode=="field" or _covered.has(site.p):
			goal = route_point if route_point.is_finite() else _people.get(track,Vector2(site.p))
	var pulse := 0 if reduced else floori(s.elapsed*8.0)%16
	var look := _project(s.facing).normalized()
	if look.is_zero_approx():
		look = Vector2.DOWN
	if _position!=s.pos or _direction!=look or _goal!=goal or pulse!=_pulse:
		_position = s.pos
		_direction = look
		_goal = goal
		_pulse = pulse
		_marks.queue_redraw()
	var shift := _project(s.pos-Vector2(_anchor))/SPAN
	if _sheet: shift.y -= (_sheet.ground(s.pos)-_datum)*ICE_SCALE*cos(_angle)/SPAN
	shift.y *= float(_resolution.x)/_resolution.y
	if shift!=_shift:
		_shift = shift
		_mask.set_shader_parameter("shift",shift)

func set_heading(heading: Vector2) -> void:
	if _down.is_equal_approx(heading):return
	_down=heading
	_right=Vector2(heading.y,-heading.x)
	if _projector:
		_aim()
		_marks.queue_redraw()

func _aim() -> void:
	_camera.look_at_from_position(Vector3(_down.x*cos(_angle),sin(_angle),_down.y*cos(_angle))*34.0,Vector3.ZERO)
	_projector.render_target_update_mode = SubViewport.UPDATE_ONCE

func _project(delta: Vector2) -> Vector2:
	return Vector2(delta.dot(_right),delta.dot(_down)*sin(_angle))

func _local_edit(s: State, visited: Dictionary) -> bool:
	# A false discovery and a true discovery are distinct even at equal size.
	for offset: Vector2i in _chunks:
		if bool(visited.get(offset,false))!=_chunks[offset]:
			return true
	for p: Vector2i in _heights:
		if s.blocks.get(p,[]).size()!=_heights[p]:
			return true
	for p: Vector2i in _forest:
		if Nodes.depleted(s,p)!=_forest[p]:
			return true
	return false

func _bake(s: State, world: World, visited: Dictionary, outdoor: bool, scene: Node) -> void:
	var tiles := Tiles.new()
	var deck := s.mode=="room" and s.place in ["skyline","rainmarket","starport"]
	_sheet = null
	_covered.clear()
	_heights.clear()
	_chunks.clear()
	_forest.clear()
	var structures: Dictionary[Vector2i,String] = {}
	var plots: Array[Dictionary] = []
	var cells: Dictionary[Vector2i,Dictionary] = {}
	for a: Dictionary in world.anchors:
		if a.kind=="npc" or a.kind in ["treasure","spirit","ledger"] or (s.mode=="field" and a.region>s.unlocked):
			continue
		if a.get("full_size",false):
			plots.append(a)
			continue
		structures[a.p] = str(a.art)
		if a.kind=="porch" and str(a.id).begins_with("porch_") and world.atlas.northgate_life:
			structures[a.p+World.Terrain.MarketLane.COUNTER] = "stall"
	for y: int in range(-RADIUS,RADIUS+1):
		for x: int in range(-RADIUS,RADIUS+1):
			var local := Vector2i(x,y)
			if local.length_squared()>RADIUS*RADIUS: continue
			var p := _anchor+local
			if outdoor:
				var chunk := Vector2i(p.x>>2,p.y>>2)
				_chunks[chunk] = bool(visited.get(chunk,false))
				if not _chunks[chunk] and local.length_squared()>25 and structures.get(p,"") not in ["tavern","home","town"]: continue
			var tile := world.tile(p)
			var ground: String = tile.ground
			if s.mode=="field" and tile.region>s.unlocked: continue
			if ground in ["wall","void"]:
				if not outdoor and not deck and _touches_path(world,p):
					tiles.tile(local,"wall","",0)
				continue
			_covered[p] = true
			cells[p] = tile
	if deck: _underpass(tiles,s.place,scene)
	if s.mode=="room" and s.place=="moon_walk":
		_glacier(tiles,s,scene,structures)
		cells.clear()
	# Draw curbs on the perimeter of paved streets, never across intersections
	# or over a continuation at the edge of the explored area.
	for p: Vector2i in cells:
		var tile := cells[p]
		var kind: String = structures.get(p,tile.get("object",""))
		if kind in ["tree","ore","bush","herb","mushroom"]:
			_forest[p] = Nodes.depleted(s,p)
			if _forest[p]: kind = ""
		var stack: Array = s.blocks.get(p,[]) if s.mode=="field" else []
		if stack: _heights[p] = stack.size()
		var edges := 0
		if tile.ground in ["road","water","hazard"]:
			for i: int in 4:
				var near: Vector2i = p+Tiles.DIRS[i]
				if cells.has(near) and cells[near].ground!=tile.ground:
					edges |= 1<<i
		tiles.tile(p-_anchor,tile.ground,kind,stack.size(),tile,edges,hash(p)&63,stack)
		if deck: _deck(tiles,s.place,p,cells)
	# A wide building can enter the lens well before its south door.
	for a: Dictionary in plots:
		var footprint := Southbank.footprint(a.p)
		var center := footprint.get_center()
		for p: Vector2i in cells:
			if footprint.has_point(p):
				var relative := center-_anchor
				tiles.house(Vector3(relative.x,0,relative.y),a.art,true)
				break
	_mesh.mesh = tiles.finish()
	_aim()
	_mask.set_shader_parameter("span",_distance/SPAN)
	_bakes += 1
	_marks.queue_redraw()

# Exterior districts have a lower city, water or a service trench under the
# walkway. The occupied grid alone contains none of this surrounding relief.
func _deck(tiles: Tiles, place: String, p: Vector2i, cells: Dictionary[Vector2i,Dictionary]) -> void:
	var local := p-_anchor
	var center := Vector3(local.x,0,local.y)
	var lane := Tiles.CURB if place=="starport" else Tiles.ROOF
	for i: int in 4:
		var step: Vector2i = Tiles.DIRS[i]
		if cells.has(p+step) or (local+step).length_squared()>RADIUS*RADIUS: continue
		var side := Vector3(step.x,0,step.y)
		var end := center+side*.48
		var reach := side.cross(Y)*.5
		tiles._plane(end-Y*.26,reach,Y*.26,Tiles.SIDE)
		tiles._plane(end+Y*.04,reach,side*.056,lane)
		tiles._plane(end+Y*.49,reach,Y*.038,Tiles.LIGHT)
		if (p.x+p.y)%2==0:
			tiles._plane(end+Y*.25,reach*.107,Y*.25,Tiles.ROOF)
	if place=="rainmarket" and (p.y>4 or p.x>6):
		tiles._plane(center+Y*.02,X*.48,Z*.047,Tiles.CURB)
	if place=="starport" and p.length()>9.:
		var radial := Vector3(p.x,0,p.y).normalized()
		if p.length()<16.:
			tiles._plane(center+Y*.024,radial*.047,radial.cross(Y)*.5,Tiles.LIGHT)
		elif (p.x+p.y)%4==0:
			tiles._plane(center+Y*.021,X*.082,Z*.082,Tiles.LINE)

func _underpass(tiles: Tiles, place: String, scene: Node) -> void:
	var sky := place=="skyline"
	var port := place=="rainmarket"
	var base := Vector3(_anchor.x,0,_anchor.y)
	var depth := -2.7 if sky else -.84 if port else -1.6
	tiles._plane(Y*depth,X*15,Z*15,Color("0a3855") if port else Color("061928"))
	if sky:
		# The lower cross streets sit below the glazed gallery.
		for j: int in range(-2,3):
			var road := Vector3(0,-1.85,j*8.+.43)-base
			tiles._plane(road,X*46,Z*1.51,Color("173d53"))
			for sign_z: int in [-1,1]:
				tiles._plane(road+Z*sign_z*1.39+Y*.01,X*46,Z*.057,Color("37718d"))
		for side: int in [-1,1]:
			for k: int in 4:
				var arch := Vector3(side*Streets.ARCADE,0,2.98+k*4.71)-base
				if arch.length_squared()>200.: continue
				for edge: int in [-1,1]:
					var foot := arch+X*edge*1.63
					tiles._box(foot,.18,.21,1.62,Tiles.LIGHT,Tiles.ROOF,Tiles.FACE)
					var top := foot+Y*1.62
					var crown := arch+Y*2.14
					tiles._plane((top+crown)*.5,(top-crown)*.5,Z*.117,Tiles.LIGHT)
					tiles._plane(top,Z*1.76,Y*.056,Tiles.ROOF)
	elif port:
		for edge: int in [-1,1]:
			for i in 5:
				var pier := Vector3(Streets.PIER*edge,0,10.14+i*1.6)-base
				for side: int in [-1,1]:
					tiles._box(pier+X*side*.84-Y*.92,.19,.19,1.37,Tiles.LIGHT,Tiles.SIDE,Tiles.FACE)
		for i: int in range(-4,5):
			tiles._landmark(Vector3(i*5,0,16.36)-base,"lamp",0)
	else:
		# The shuttle is moored on the east rim.
		var berth := Vector3(20.,0,0)-base
		tiles._box(berth+X*1.51,1.82,3.86,1.25,Tiles.LIGHT,Tiles.ROOF,Tiles.FACE)
		for sign_z: int in [-1,1]:
			tiles._plane(berth+X*1.69+Z*sign_z*2.+Y*.66,X*1.56,Z*.47,Tiles.ROOF)
			tiles._plane(berth+X*.58+Z*sign_z*.62+Y*.8,Z*.46,Y*.23,Tiles.LINE)
	if not (port or sky): return
	# Read the blocks the district builder actually chose, without rerolling
	# its streets or projecting its full-detail city into the small viewport.
	if scene and scene._dressing:
		for plot: AABB in scene._dressing._borough.plots:
			var center := plot.get_center()-base
			center.y = depth
			if center.length_squared()>196.: continue
			var height := clampf(plot.size.y*.31,.7,3.1)-depth
			var w := plot.size.x
			var d := plot.size.z
			tiles._box(center,w,d,height,Tiles.FACE,Tiles.SIDE,Tiles.EARTH)
			var top := center+Y*height
			if port:
				tiles._roof(top,w*.51,d*.51,.78,Tiles.FACE)
			else:
				tiles._box(top,w*.64,d*.58,.39,Tiles.CURB,Tiles.FACE,Tiles.STONE)
			for sign_i: int in [-1,1]:
				for j: int in 3:
					var band := top-Y*(.27+.49*j)
					tiles._plane(band+X*sign_i*(w*.5+.012),Z*d*.35,Y*.067,Tiles.CURB)
					tiles._plane(band+Z*sign_i*(d*.5+.012),X*w*.35,Y*.067,Tiles.ROOF)
	for i: int in range(-2,3):
		var front := Vector3(i*(5.89 if port else 5.74),0,19.26 if port else 21.92)-base
		tiles._box(front+Z*.39,5.43,.78,1.93,Tiles.ROOF,Tiles.FACE,Tiles.SIDE)
		for offset: int in [-2,-1,1,2]:
			tiles._plane(front+X*offset+Y*1.1-Z*.015,X*.34,Y*.36,Tiles.LIGHT)
		tiles._plane(front+Y*.61-Z*.015,X*.36,Y*.61,Tiles.SHADOW)

func _glacier(tiles: Tiles, s: State, scene: Node, sites: Dictionary[Vector2i,String]) -> void:
	# Reuse the exact frozen surface under the player's boots. The fallback
	# only runs in detached surveys which have no live district renderer.
	if scene and scene._dressing:
		_sheet = scene._dressing.sheet
	else:
		_sheet = Glacier.new()
		_sheet.rebuild(s.seed_value,s.pos)
	_datum = _sheet.ground(Vector2(_anchor))
	for z: int in range(-14,14,2):
		for x: int in range(-14,14,2):
			var a := _point(Vector2i(x,z))
			var b := _point(Vector2i(x+2,z))
			var c := _point(Vector2i(x,z+2))
			var d := _point(Vector2i(x+2,z+2))
			_facet(tiles,a,b,c)
			_facet(tiles,d,c,b)
			for end: Vector3 in [b,c]:
				var edge := (a-end)*.5
				tiles._plane((a+end)*.5+Y*.018,edge,edge.cross(Y)*.029,Color("418aa2"))
			if (_anchor.x+x)%6==0 and (_anchor.y+z)%6==0:
				tiles._spire(a,.27,.32,Tiles.ROOF,Tiles.LIGHT)
	for site: Vector2i in sites:
		var local := site-_anchor
		if local.length_squared()>225: continue
		var p := _point(local)
		match sites[site]:
			"crown_arch":
				for i: int in 12:
					var a := i*PI/12.
					var b := (i+1)*PI/12.
					var start := p+X*cos(a)*2.9+Y*2.46*sin(a)
					var end := p+X*cos(b)*2.9+Y*2.46*sin(b)
					tiles._plane((start+end)*.5,(end-start)*.5,Z*.43,Tiles.LIGHT)
					tiles._plane((start+end)*.5,(end-start)*.5,(end-start).cross(Z)*.56,Tiles.ROOF)
				for side: int in [-1,1]: tiles._landmark(p+X*side*1.21,"lamp",0)
			"sunken_relay":
				tiles._box(p,.27,.27,1.74,Tiles.LIGHT,Tiles.ROOF,Tiles.FACE)
				var dish := p+Y*1.74
				for i: int in 12:
					var first := X.rotated(Y,i*TAU/12.)
					var last := X.rotated(Y,(i+1)*TAU/12.)
					tiles._triangle(dish,dish+first*1.56+Y*.66,dish+last*1.56+Y*.66,Tiles.ROOF if i%2 else Tiles.LIGHT)
			_: tiles._landmark(p,sites[site],0)

func _point(local: Vector2i) -> Vector3:
	return Vector3(local.x,(_sheet.ground(Vector2(_anchor+local))-_datum)*ICE_SCALE,local.y)

func _facet(tiles: Tiles, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c-a).cross(b-a).normalized()
	var shade := clampf(.4+.13*(a.y+b.y+c.y)/3.+normal.x*.72-normal.z*.42,.0,1.)
	tiles._triangle(a,b,c,Color("0c2a52").lerp(Color("54c2cd"),shade))

func _touches_path(world: World, p: Vector2i) -> bool:
	for dir: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
		if world.interior.cells.has(p+dir): return true
	return false

func _paint() -> void:
	var mid := _marks.size*0.5
	if mid.y<=0: return
	if _resolution==DIAL_PROJECTION:
		_marks.draw_arc(mid,mid.x*.992,0,TAU,80,Color("#04121ddb"),6.,true)
		_marks.draw_arc(mid,mid.x,0,TAU,80,Color("#efcf8dcc"),1.8,true)
		_marks.draw_arc(mid,mid.x+3.,0,TAU,80,Color("#071c25b0"),3.,true)
	var ticks := PackedVector2Array()
	for i in 36:
		var v := Vector2.from_angle(i*TAU/36)
		ticks.append(mid+mid*v*0.924)
		ticks.append(mid+mid*v*(0.865 if i%3==0 else 0.907))
	_marks.draw_multiline(ticks,Color("#a5f5f0b8"),1.2,true)
	var north := _project(Vector2.UP)
	north.y *= mid.x/mid.y
	var pole := (mid+mid*north.normalized()*0.787).round()
	var font := get_theme_default_font()
	var px := roundi(clampf(mid.y*0.21,12,16))
	var at := pole+Vector2(-px,px*0.37)
	_marks.draw_string_outline(font,at,"N",HORIZONTAL_ALIGNMENT_CENTER,2*px,px,3,DARK)
	_marks.draw_string(font,at,"N",HORIZONTAL_ALIGNMENT_CENTER,2*px,px,GLINT)
	if _goal.is_finite():
		var relative := _project(_goal-_position)*_marks.size.x/_distance
		if _sheet and _goal.distance_squared_to(_position)<196.:
			relative.y -= (_sheet.ground(_goal)-_sheet.ground(_position))*ICE_SCALE*cos(_angle)*_marks.size.x/_distance
		var ratio := (relative/mid).length()
		var halo := sin(_pulse*TAU/16.0)*1.5
		if ratio>0.72:
			# An offscreen destination is a bearing at the dial's rim, never
			# a misplaced waypoint over a completely different building.
			var edge := mid+relative*(0.873/ratio)
			var aim := relative.normalized()
			var side := aim.orthogonal()
			var chevron := PackedVector2Array([edge-aim*6+side*5,edge+aim*(1.0+halo),edge-aim*6-side*5])
			_marks.draw_polyline(chevron,DARK,6.5,true)
			_marks.draw_polyline(chevron,GOLD,3.0,true)
		else:
			var base := mid+relative
			var diamond := base-Vector2(0.0,clampf(13.0+minf(0.0,relative.y+mid.y*0.5),4.0,13.0))
			var gem := PackedVector2Array([diamond+Vector2.UP*6,diamond+Vector2.RIGHT*4.5,diamond+Vector2.DOWN*6,diamond+Vector2.LEFT*4.5])
			_marks.draw_line(base,diamond,GOLD,1.8,true)
			_marks.draw_circle(diamond,9.0+halo,Color("#ffaf2e60"),true,-1,true)
			_marks.draw_polyline(gem+PackedVector2Array([gem[0]]),DARK,4.5,true)
			_marks.draw_colored_polygon(gem,GOLD)
			_marks.draw_circle(diamond,1.8,DARK)
	var u := _direction
	var v := u.orthogonal()
	_marks.draw_circle(mid,10.5,Color("#70f8fc4c"))
	var arrow := PackedVector2Array([mid+u*10,mid-u*6+v*6,mid-u*3,mid-u*6-v*6,mid+u*10])
	_marks.draw_polyline(arrow,DARK,4,true)
	_marks.draw_colored_polygon(arrow.slice(0,4),Color.WHITE)
