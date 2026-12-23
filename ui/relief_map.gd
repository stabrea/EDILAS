extends Button
## Local relief, aligned to the world camera. One orthographic survey mesh is
## rendered only when its contents change. Walking shifts a window over it.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Tiles = preload("res://pilgrimage3d/relief_tiles.gd")
const Touch = preload("res://ui/touch.gd")
const Nodes = preload("res://journey/nodes.gd")
const RIGHT := Vector2(0.70710678,-0.70710678)
const DOWN := Vector2(0.70710678,0.70710678)
const PROJECTION := Vector2i(352,240)
const SPAN := 29.0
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
	vec4 ground = texture(TEXTURE, 0.5 + (UV - 0.5)*span + shift);
	vec3 bg = vec3(0.014,0.077,0.112);
	float vignette = 1.0-smoothstep(0.70,0.976,r);
	vec3 ink = mix(bg, ground.rgb, ground.a*vignette);
	ink += vec3(0.015,0.14,0.155)*smoothstep(0.75,0.945,r);
	ink *= 0.96+0.04*cos(UV.y*229.34);
	float border = smoothstep(0.945,0.964,r) * (1.0-smoothstep(0.964,0.982,r));
	ink = mix(ink,vec3(0.35,0.89,0.87),border);
	COLOR = vec4(ink, 0.96*(1.0-smoothstep(0.985,1.0,r)));
}
"""
signal map_requested
var _projector: SubViewport
var _camera: Camera3D
var _mesh: MeshInstance3D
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

func _init() -> void:
	name = "SurveyRelief"
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "Open map"
	hide()

func _ready() -> void:
	pressed.connect(map_requested.emit)
	for key: String in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())

func _create_lens() -> void:
	_projector = SubViewport.new()
	_camera = Camera3D.new()
	_mesh = MeshInstance3D.new()
	_lens = TextureRect.new()
	_mask = ShaderMaterial.new()
	_marks = Control.new()
	_projector.name = "TerrainSurvey"
	_projector.size = PROJECTION
	_projector.own_world_3d = true
	_projector.transparent_bg = true
	_projector.gui_disable_input = true
	_projector.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_projector.positional_shadow_atlas_size = 0
	add_child(_projector)
	_projector.add_child(_camera)
	_projector.add_child(_mesh)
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

static func frame(clock: Rect2, canvas: Vector2, mobile: bool) -> Rect2:
	var safe := Touch.safe_bounds(canvas) if mobile else Rect2(Vector2.ZERO,canvas)
	var top := clock.end.y+7.0
	var bottom := safe.end.y-82.0
	if mobile:
		var reserve := Touch.toolbar_side(safe)+20.0
		var side := clampf(minf(safe.size.x/7.5,(safe.size.y-reserve)/3.3),40.0,108.0)
		bottom = safe.end.y-reserve-3.0*side-2.0*maxf(5.0,side*0.10)-8.0
	var height := minf(bottom-top,minf(150.0,clock.size.x*0.64))
	if height<100.0 or safe.size.x<700.0:
		return Rect2()
	var extent := Vector2(height*float(PROJECTION.x)/PROJECTION.y,height).floor()
	return Rect2(Vector2(clock.end.x-extent.x,top).floor(),extent)

func sync(s: State, world: World, track: String, clock: Rect2, mobile: bool, reduced: bool,
		allowed: bool, toast: Label = null) -> void:
	if not allowed or not s or s.mode=="arena" or not is_node_ready():
		hide()
		return
	var canvas := get_parent_control().size if get_parent_control() else get_viewport_rect().size
	var area := frame(clock,canvas,mobile)
	if not area.has_area() or (toast and toast.visible and toast.get_rect().intersects(area)):
		hide()
		return
	if not _projector:
		_create_lens()
	if get_rect()!=area:
		position = area.position
		size = area.size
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
		var changed := _stamp.is_empty() or stamp.slice(0,10)!=_stamp.slice(0,10)
		if not changed:
			changed = stamp[10]!=_stamp[10] or stamp[11]!=_stamp[11]
		if not changed and outdoor:
			changed = _local_edit(s,visited)
		if changed:
			_anchor = anchor
			_angle = 0.83 if s.mode=="dungeon" else 0.77 if s.mode=="room" else 0.69
			_distance = 20.5 if s.mode=="room" else RANGE
			_bake(s,world,visited,outdoor)
		_stamp = stamp
	var goal := Vector2.INF
	var site := world.lookup(track)
	if not site.is_empty() and (s.mode!="field" or site.get("region",0)<=s.unlocked):
		if not outdoor or s.mode=="field" or _covered.has(site.p):
			goal = Vector2(site.p)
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
	shift.y *= float(PROJECTION.x)/PROJECTION.y
	if shift!=_shift:
		_shift = shift
		_mask.set_shader_parameter("shift",shift)

func _project(delta: Vector2) -> Vector2:
	return Vector2(delta.dot(RIGHT),delta.dot(DOWN)*sin(_angle))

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

func _bake(s: State, world: World, visited: Dictionary, outdoor: bool) -> void:
	var tiles := Tiles.new()
	_covered.clear()
	_heights.clear()
	_chunks.clear()
	_forest.clear()
	var structures: Dictionary[Vector2i,String] = {}
	for a: Dictionary in world.anchors:
		if a.kind=="npc" or a.kind in ["treasure","spirit","ledger"] or (s.mode=="field" and a.region>s.unlocked):
			continue
		structures[a.p] = "town" if a.kind=="district" else str(a.art)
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
				if not outdoor and _touches_path(world,p):
					tiles.tile(local,"wall","",0)
				continue
			_covered[p] = true
			var kind: String = structures.get(p,tile.get("object",""))
			if kind in ["tree","ore","bush"]:
				_forest[p] = Nodes.depleted(s,p)
				if _forest[p]: kind = ""
			var layers := 0
			if s.mode=="field" and s.blocks.has(p):
				layers = s.blocks[p].size()
				_heights[p] = layers
			tiles.tile(local,ground,kind,layers)
	_mesh.mesh = tiles.finish()
	_camera.look_at_from_position(Vector3(DOWN.x*cos(_angle),sin(_angle),DOWN.y*cos(_angle))*34.0,Vector3.ZERO)
	_mask.set_shader_parameter("span",_distance/SPAN)
	_projector.render_target_update_mode = SubViewport.UPDATE_ONCE
	_bakes += 1
	_marks.queue_redraw()

func _touches_path(world: World, p: Vector2i) -> bool:
	for dir: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
		if world.interior.cells.has(p+dir): return true
	return false

func _paint() -> void:
	var mid := _marks.size*0.5
	if mid.y<=0: return
	var ticks := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(i*TAU/48)
		ticks.append(mid+mid*v*0.924)
		ticks.append(mid+mid*v*(0.84 if i%6==0 else 0.892))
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
	_marks.draw_circle(mid,12.0,Color("#70f8fc4c"))
	var arrow := PackedVector2Array([mid+u*10,mid-u*6+v*6,mid-u*3,mid-u*6-v*6,mid+u*10])
	_marks.draw_polyline(arrow,DARK,4,true)
	_marks.draw_colored_polygon(arrow.slice(0,4),Color.WHITE)
