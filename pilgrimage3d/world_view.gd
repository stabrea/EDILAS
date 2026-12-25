extends SubViewportContainer
## Draw the actual campaign in metres. The session remains authoritative for
## floor plans, harvesting, build legality, interaction and combat.
const State = preload("res://core/state.gd")
const Harvest = preload("res://journey/nodes.gd")
const Homelife = preload("res://journey/homelife.gd")
const Districts = {
	"academy":preload("res://pilgrimage3d/academy.gd"),
	"bathhouse":preload("res://pilgrimage3d/bathhouse.gd"),
	"clinic":preload("res://pilgrimage3d/clinic.gd"),
	"world_tree":preload("res://pilgrimage3d/world_tree.gd"),
	"hours_palace":preload("res://pilgrimage3d/hours_palace.gd"),
	"moon_walk":preload("res://pilgrimage3d/moon_walk.gd"),
	"starport":preload("res://pilgrimage3d/starport.gd"),
	"rainmarket":preload("res://pilgrimage3d/rainmarket.gd"),
	"skyline":preload("res://pilgrimage3d/skyline.gd"),
	"beast_market":preload("res://pilgrimage3d/beast_market.gd")
}
const Waypoint = preload("res://view/waypoint.gd")
const WIDTH := 8
const TREE_TYPES := ["tree","ore","bush","mushroom","herb"]
const SITES := ["dungeon","ruin","gate","rift","shadow","shrine","stairs","mine_station","ledger","treasure","spirit"]
const RIGHT := Vector2(0.70710678,-0.70710678)
const DOWN := Vector2(0.70710678,0.70710678)
const INK := Color("#1d1822")
const GOLD := Color("#ffda87")

var viewport := SubViewport.new()
var camera := Camera3D.new()
var _stage := Node3D.new()
var _sun := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _env := Environment.new()
var _guide := OmniLight3D.new()
var _lanterns: Array[OmniLight3D] = []
var _terrain: GDScript
var _buildings: GDScript
var _props: GDScript
var _trees := preload("res://pilgrimage3d/trees.gd").new()
var _dungeon: GDScript
var _blocks: GDScript
var _timber: GDScript
var _cast: Node3D
var _fx: Node3D
var _atmosphere: Node3D
var _kitchen := preload("res://pilgrimage3d/kitchen_scene.gd").new()
var _haul := preload("res://pilgrimage3d/haul.gd").new()
var _orchard := preload("res://pilgrimage3d/orchard.gd").new()
var _wilds := preload("res://pilgrimage3d/wilds.gd").new()
var _contact := preload("res://pilgrimage3d/contact.gd").new()
var _keepsake := preload("res://pilgrimage3d/hearth_gift.gd").new()
var _waterworks := preload("res://pilgrimage3d/waterworks.gd").new()
var _pantry := preload("res://pilgrimage3d/pantry.gd").new()
var _climate := -1
var _ground: Dictionary = {}
var _objects: Dictionary = {}
var _stations: Array[Dictionary] = []
var _warm: Array[Vector3] = []
var _panes := PackedVector3Array()
var _zone := ""
var _cell := Vector2i.MAX
var _cache_size := Vector2.ZERO
var _cache_zoom := 0.0
var _session_id := 0
var _refresh := 0.0
var _stream_count := 0
var _visible_stacks: Dictionary[Vector2i,int] = {}
var _stack_count := 0
var _harvest_count := 0
var _day := 0
var _contacts_dirty := false
var _grid_center := Vector2.INF
var _grid_size := Vector2.ZERO
var _grid_pixels := 0.0
var _grid_lines := PackedVector2Array()
var _grid_cells: Dictionary[Vector2i,PackedVector2Array] = {}
var _last := 0.0
var _center := Vector2.ZERO
var _pixels := 1.0
var _pitch := 0.68
var _elevation := 0.0
var _wood := {}
var _quiet := false
var _shade: Texture2D
var _passengers: Node3D
var _dressing: Node3D
var _contacts := MultiMeshInstance3D.new()
var _cutaway := ShaderMaterial.new()
var _portals: Array[Vector2] = []
var _aura := GradientTexture2D.new()
var _haze := GradientTexture2D.new()
var _flares: Array[Dictionary] = []
var _depth := MeshInstance3D.new()
var _depth_ink := ShaderMaterial.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	size = get_viewport_rect().size
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	viewport.positional_shadow_atlas_size = 0
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("mobile") else Viewport.MSAA_2X
	add_child(viewport)
	viewport.add_child(_stage)
	_stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.15
	camera.far = 86.0
	camera.environment = _env
	camera.current = true
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_stage.add_child(_sun)
	_stage.add_child(_rim)
	_rim.name="Horizon"
	_rim.shadow_enabled=false
	_rim.rotation_degrees=Vector3(-12.0,154.0,0.0)
	_rim.light_specular=0.52
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 53
	_sun.shadow_opacity = 0.87
	_sun.shadow_normal_bias = 0.88
	_sun.shadow_bias = 0.067
	_sun.shadow_blur = 2.0
	_stage.add_child(_guide)
	_guide.light_color = Color("#ffe3ba")
	_guide.omni_range = 5.5
	for i in 4:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffb15d")
		lamp.omni_range = 3.5
		lamp.hide()
		_stage.add_child(lamp)
		_lanterns.append(lamp)
	_terrain = load("res://pilgrimage3d/terrain.gd")
	_buildings = load("res://pilgrimage3d/buildings.gd")
	_props = load("res://pilgrimage3d/props.gd")
	_dungeon = load("res://pilgrimage3d/dungeon.gd")
	_blocks = load("res://pilgrimage3d/blockart.gd")
	_timber = load("res://journey/timber.gd")
	_cast = load("res://pilgrimage3d/ensemble.gd").new()
	_stage.add_child(_cast)
	_stage.add_child(_kitchen)
	_stage.add_child(_haul)
	_stage.add_child(_orchard)
	_stage.add_child(_wilds)
	_stage.add_child(_contact)
	_stage.add_child(_waterworks)
	_stage.add_child(_keepsake)
	_stage.add_child(_pantry)
	_cutaway.shader = preload("res://pilgrimage3d/cutaway.gdshader")
	_contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contacts.multimesh = MultiMesh.new()
	_contacts.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_contacts.multimesh.mesh = _cast._shadow
	_stage.add_child(_contacts)
	_fx = load("res://pilgrimage3d/combat_effects.gd").new()
	_stage.add_child(_fx)
	_atmosphere = load("res://pilgrimage3d/atmosphere.gd").new()
	_stage.add_child(_atmosphere)
	var vignette := GradientTexture2D.new()
	vignette.fill = GradientTexture2D.FILL_RADIAL
	vignette.fill_from = Vector2(0.5,0.5)
	vignette.fill_to = Vector2(1,1)
	vignette.width = 256
	vignette.height = 256
	vignette.gradient = Gradient.new()
	vignette.gradient.offsets = PackedFloat32Array([0,0.48,0.76,1])
	vignette.gradient.colors = PackedColorArray([Color("#090f2400"),Color("#090f2400"),Color("#090f2428"),Color("#090f2480")])
	_shade = vignette
	for lamp_tex: GradientTexture2D in [_aura,_haze]:
		lamp_tex.width = 96
		lamp_tex.height = 96
		lamp_tex.fill = GradientTexture2D.FILL_RADIAL
		lamp_tex.fill_from = Vector2(0.5,0.5)
		lamp_tex.fill_to = Vector2(1,0.5)
		lamp_tex.gradient = Gradient.new()
	_aura.gradient.offsets = PackedFloat32Array([0,0.15,0.34,0.62,1])
	_aura.gradient.colors = PackedColorArray([Color("#fffdd4c7"), Color("#ffd77685"), Color("#ffad4e43"), Color("#ff993217"), Color("#ed781000")])
	_haze.gradient.offsets = PackedFloat32Array([0,0.47,0.78,1])
	_haze.gradient.colors = PackedColorArray([Color("#090f2400"),Color("#090f2400"),Color("#0c102047"),Color("#091322a2")])
	var below := PlaneMesh.new()
	below.size = Vector2(100,100)
	_depth.mesh = below
	_depth.position.y = -1.34
	_depth_ink.shader = preload("res://pilgrimage3d/undercroft.gdshader")
	_depth.material_override = _depth_ink
	_depth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_depth)

static func at(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x,y,p.y)

func project(p: Vector2, y: float = 0.0) -> Vector2:
	var d := p-_center
	return size*0.5+Vector2(d.dot(RIGHT),d.dot(DOWN)*sin(_pitch)+(_elevation-y)*cos(_pitch))*_pixels

func unproject(point: Vector2) -> Vector2:
	var d := (point-size*0.5)/_pixels
	return _center+RIGHT*d.x+DOWN*((d.y-_elevation*cos(_pitch))/sin(_pitch))

func direction(axis: Vector2) -> Vector2:
	return (RIGHT*axis.x+DOWN*(axis.y/sin(_pitch))).normalized()

func interaction(anchor: Dictionary) -> Vector2:
	if anchor.get("kind","")=="npc" and _cast and _cast._bodies.has(anchor.id):
		return _cast._bodies[anchor.id].pos
	return Vector2(anchor.p)+(Vector2(0,1.58) if anchor.get("kind","") in ["town","room"] else Vector2.ZERO)

func _frame(field: Node2D,s: State) -> void:
	size = get_viewport_rect().size
	# Reuse the saved three-step camera preference without changing records.
	var zoom := clampf(field.dungeon_zoom-3.0,-1.0,1.0)
	var metres := 9.6-1.75*zoom
	_pitch = 0.69
	_center = s.pos
	_elevation = 0.72
	if s.mode == "field" and field._build != "":
		# Frame the six-tile build radius on the ground, leaving space for
		# tools along the bottom. The same projection drives picking.
		metres = 13.8
		_elevation = 0.05
	elif s.mode == "room":
		_pitch = 0.77
		metres = 9.5-1.55*zoom
		_center = s.pos*(0.68+0.12*zoom)
	elif s.mode == "dungeon":
		_pitch = 0.83
		metres = 12.0 - 1.6 * (field.dungeon_zoom-2.0)
	# Foldables reveal more depth without shrinking the usable horizontal span.
	var min_width := 13.8 if field._build!="" else 13.8-1.68*zoom
	camera.size = maxf(metres,min_width*size.y/maxf(size.x,1.0))
	if s.mode=="room" and Districts.has(s.place):
		_pitch=0.67
		_elevation=1.1
		_center=s.pos*0.46
		camera.size=maxf(11.5-1.25*zoom,16.8*size.y/maxf(1.0,size.x))
		match s.place:
			"rainmarket":
				_pitch=0.61
				_center=s.pos*0.41+Vector2(0,-1.2)
				_elevation=1.35
				camera.size=maxf(12.2-1.12*zoom,17.6*size.y/maxf(1.0,size.x))
			"world_tree":
				_pitch=0.60
				_elevation=1.55
				_center=Vector2(0,-0.7)+s.pos*0.28
				camera.size=maxf(13.4-1.25*zoom,18*size.y/maxf(1.0,size.x))
			"hours_palace":
				_center=s.pos*0.14
			"starport","moon_walk":
				_pitch=0.60
				_elevation=1.48
				camera.size=maxf(11.6-0.6*zoom,16*size.y/maxf(1.0,size.x))
	if _waterworks.active:
		camera.size = maxf(4.6,6.3*size.y/maxf(1.0,size.x))
		_elevation = 0.84
	elif _pantry.visible:
		camera.size = maxf(3.8,5.4*size.y/maxf(1.0,size.x))
		_elevation = 1.05
		_pitch = 0.55
	elif field.market_focus.is_finite():
		_pitch=0.46
		_elevation=1.04
		camera.size=maxf(4.35,5.9*size.y/maxf(1.0,size.x))
	elif field.evening_open:
		_pitch=0.52
		_elevation=1.14
		camera.size=maxf(3.15,4.4*size.y/maxf(1.0,size.x))
	elif field.family_open or field.yard_open:
		camera.size = maxf(5.6,7.9*size.y/maxf(1.0,size.x))
	elif _kitchen.visible:
		camera.size = maxf(4.1,5.65*size.y/maxf(1.0,size.x))
		_elevation = 1.0
	elif field.bedside:
		camera.size = maxf(5.6,8.0*size.y/maxf(1.0,size.x))
	elif field.valve_board:
		camera.size = maxf(7.7,9.8*size.y/maxf(1.0,size.x))
	_pixels = size.y/camera.size
	if field.market_focus.is_finite() or _kitchen.visible or field.bedside or _waterworks.active or _pantry.visible or field.family_open or field.yard_open:
		var delta: Vector2 = (size*0.5-field.interaction_center)/_pixels
		var focal := Vector2(-4.15,-2.9) if field.bedside else _kitchen.focus
		if _waterworks.active: focal = _waterworks.focus
		if _pantry.visible: focal = _pantry.focus
		if field.family_open: focal = Vector2(2,-.44) if field.evening_open else Vector2(2,0)
		if field.yard_open: focal = Vector2(0,5)
		if field.market_focus.is_finite():
			focal=field.market_focus.lerp(s.pos,0.32)
		_center = focal+RIGHT*delta.x+DOWN*delta.y/sin(_pitch)
	elif field.angling.active or field.angling.landing > 0 or field.valve_board or field.service_board:
		var anchor: Vector2 = field.interaction_center
		# The sheet may already have closed, or the phone may have unfolded
		# since the cast. Do not send a landed fish into a corner.
		if anchor.x<=0 or anchor.y<=0 or not Rect2(Vector2.ZERO,size).has_point(anchor):
			anchor = size*0.5
		var shift: Vector2 = (size*0.5-anchor)/_pixels
		var hint := s.pos
		if field.valve_board:
			hint = Vector2(field._world.lookup("shrine").p)
			if s.floor_no==2: hint += Vector2(-1,1)
		elif field.service_board:
			hint = Vector2(0,1.2)
		else:
			hint = s.pos.lerp(Vector2(field.angling.pool),0.5)
		var blend := 1.0
		if not field.angling.active and field.angling.landing > 0:
			blend = 0.0 if _quiet else smoothstep(0.0,0.45,field.angling.landing)
			shift *= smoothstep(0.68,1.20,field.angling.landing)
		_center = _center.lerp(hint+RIGHT*shift.x+DOWN*shift.y/sin(_pitch),blend)
	var focus := at(_center,_elevation)
	camera.look_at_from_position(focus+at(DOWN*cos(_pitch),sin(_pitch))*32.0,focus)

func _light(s: State) -> void:
	var room := s.mode=="room"
	var deep := s.mode=="dungeon" or s.mode=="shadow_field"
	var t := (s.minute+s.clock-360.0)/720.0*PI
	var daylight := smoothstep(-0.19,0.34,sin(t))
	var overcast := 0.62 if s.weather in ["rain","storm","fog","snow"] else 1.0
	var sunrise := 1.0-smoothstep(0.05,0.9,sin(t))
	var source := Vector3(-cos(t),0.63+0.94*absf(sin(t)),0.53)
	if room or deep: source = Vector3(-0.6,1.6,0.4)
	_sun.look_at_from_position(source*20.0,Vector3.ZERO)
	_sun.light_color = Color("#a2baff").lerp(Color("#fff5dc").lerp(Color("#ffbf7b"),sunrise),daylight)
	_sun.light_energy = (0.33+daylight*0.69)*overcast
	_env.background_color = Color("#0d1423")
	_env.ambient_light_color = Color("#7084be").lerp(Color("#b0c6ef"),daylight)
	_env.ambient_light_energy = lerpf(0.49,0.61,daylight)
	if room or deep:
		_sun.light_color = Color("#8ba8dc").lerp(Color("#ffe1bf"),daylight) if room else Color("#92b0df")
		_sun.light_energy = 0.22+daylight*overcast*0.18 if room else 0.54
		_env.ambient_light_color = Color("#8188bb").lerp(Color("#a2b0ce"),daylight) if room else Color("#788dc0")
		_env.ambient_light_energy = 0.39+0.065*daylight if room else 0.40
	_guide.position = at(s.pos,2.35)+Vector3(0.55,0,0.61)
	_guide.light_energy = 1.32 if deep else 0.26 if room else lerpf(1.15,0.08,daylight)
	for i: int in _lanterns.size():
		var lamp := _lanterns[i]
		lamp.visible = i<_warm.size()
		if not lamp.visible: continue
		lamp.position = _warm[i]
		var candle := room and ((s.place=="tavern" and i<2) or (s.place=="home" and i==0 and Homelife.lit(s)))
		lamp.omni_range = 2.5 if candle else 3.5
		lamp.light_color = Color("#ffa14e") if candle else Color("#ffb15d")
		lamp.light_energy = (lerpf(1.68,1.18,daylight) if room else 1.48 if deep else lerpf(1.58,0.12,daylight))*(1.0 if _quiet else 1.0+0.05*sin(s.elapsed*6.6+i*3))
		if candle:
			lamp.light_energy *= 0.58 if s.place=="home" else 0.97
	if room and _objects.has("hearth"):
		var light := _objects.hearth.node.get_node_or_null("Hearthlight") as OmniLight3D
		if light:
			light.light_energy = 2.48 if _quiet else 2.48 + 0.14*sin(s.elapsed*6.2)+0.08*cos(s.elapsed*14.1)

func sync(field: Node2D,s: State,reduced: bool) -> void:
	_quiet = reduced
	_trees.sync(s.elapsed,reduced)
	_kitchen.sync(s,field._world,field.kitchen_route,field.kitchen_dt,reduced)
	_keepsake.sync(s,reduced,field.kitchen_dt)
	_waterworks.sync(s,field._world,field.water_route,field.water_dt,reduced)
	_pantry.sync(s,field.pantry_open,field.kitchen_dt,reduced)
	_frame(field,s)
	var zone := "%s:%s:%d:%d:%d:%s:%s:%s:%s"%[s.mode,s.place,s.floor_no,s.seed_value,s.cycle,s.flags.get("rift_tier",1),int((s.day-1)/7.0)%4,s.flags.get("law",""),reduced]
	zone += Homelife.signature(s)
	var district := s.mode=="room" and Districts.has(s.place)
	var dt := clampf(s.elapsed-_last,0.0,0.1)
	_last = s.elapsed
	if zone != _zone or _session_id != s.get_instance_id():
		_clear()
		_session_id = s.get_instance_id()
		_zone = zone
		_depth.visible = not district and s.mode in ["room","dungeon"]
		_depth_ink.set_shader_parameter("house",s.mode=="room")
		dt = 0.0
		if district:
			_dressing=Districts[s.place].new()
			if s.place=="rainmarket":
				_passengers=preload("res://pilgrimage3d/rain_people.gd").new()
				_dressing.add_child(_passengers)
		elif s.mode=="room":
			_dressing = _props.dressing(s.place)
		elif s.mode=="dungeon" and s.place=="dungeon0":
			_dressing = _dungeon.dressing(field._world,s)
		if _dressing: _stage.add_child(_dressing)
	var had_tree := not _wood.is_empty()
	_wood = _timber.frame_for(s)
	var cell := Vector2i(_center.round())
	_refresh -= dt
	var harvest_count := Harvest.store(s).size()
	var scan := cell != _cell or _cache_size != size or not is_equal_approx(_cache_zoom,camera.size)
	scan = scan or _refresh <= 0.0 or (had_tree and _wood.is_empty()) or s.day != _day or harvest_count != _harvest_count
	# Build mode freezes elapsed time. Changes to the stack under the cursor,
	# blueprint neighbours and Undo must still appear on the very next frame.
	if not scan and s.mode == "field":
		scan = s.blocks.size() != _stack_count or ((dt == 0.0 or field._build != "") and _stacks_changed(s))
	if district:
		_dressing.sync(s,reduced)
		if _passengers:_passengers.sync(s,reduced,field.kitchen_dt if field.market_focus.is_finite() else 0.0)
	elif scan:
		_refresh = 0.20
		_stream(field,s,cell)
		_stack_count = s.blocks.size()
		_harvest_count = harvest_count
		_day = s.day
		_cache_size = size
		_cache_zoom = camera.size
		_cell = cell
	var climate: int = _terrain.climate(s)
	if climate!=_climate:
		_climate = climate
		_terrain.apply_climate(_ground,s)
	_light(s)
	if district:
		_env.ambient_light_energy=0.61
		_sun.light_energy=0.76
		_guide.light_energy=0.6
	preload("res://pilgrimage3d/skylight.gd").apply(s,_env,_sun,_rim,reduced)
	for entry: Dictionary in _stations:
		_dungeon.sync(entry.node,entry.anchor,s,field._valves,field._drain_clock)
	_cast.sync(field,s,dt,reduced,_wood)
	_cast.hero.visible = not field.evening_open and not _pantry.visible and not preload("res://journey/bath.gd").bathing(s)
	if field.market_focus.is_finite():
		var gaze:=s.pos.direction_to(field.market_focus)
		_cast.hero.rotation.y=atan2(gaze.x,gaze.y)
		_cast.hero._weapon.hide()
	if district and s.place=="skyline": _dressing.pose_rider(_cast.hero,s,reduced)
	_waterworks.pose(_cast.hero,s)
	if _objects.has("well"): _objects.well.node.visible = not _waterworks.at_well
	if s.mode=="room" and _objects.has("chest"): _objects.chest.node.visible = not _pantry.visible
	_cutaways(s,dt)
	_orchard.sync(s,_objects,reduced,camera,_cast.hero)
	_wilds.sync(s,reduced)
	_contact.sync(s,reduced)
	_fx.sync(s,reduced)
	_atmosphere.sync(s,field.angling,reduced,camera,field._world)
	_haul.sync(s,reduced,camera)

func _clear() -> void:
	_passengers=null
	if is_instance_valid(_dressing):
		_dressing.queue_free()
		_dressing = null
	for chunk: Node3D in _ground.values(): chunk.queue_free()
	_ground.clear()
	for item: Dictionary in _objects.values(): item.node.queue_free()
	_objects.clear()
	# Districts have their own geometry and skip _stream. Never retain the
	# previous region's occlusion markers, floor shadows or light positions.
	_contacts.multimesh.visible_instance_count=0
	_flares.clear()
	_portals.clear()
	_visible_stacks.clear()
	_stations.clear()
	_warm.clear()
	_panes.clear()
	_atmosphere.panes = _panes
	_cast.reset()
	_cell = Vector2i.MAX
	_refresh = 0.0
	_contacts_dirty = true
	_grid_center = Vector2.INF

func _stacks_changed(s: State) -> bool:
	# Never hash the entire settlement or its inventories on a cursor move.
	for cell: Vector2i in _visible_stacks:
		if not s.blocks.has(cell) or _blocks.signature(s,cell) != _visible_stacks[cell]:
			return true
	return false

func _stream(field: Node2D,s: State,center: Vector2i) -> void:
	_stream_count += 1
	_visible_stacks.clear()
	var world: RefCounted = field._world
	var span := Vector2(size.x/_pixels,camera.size/sin(_pitch))*0.5
	var radius := ceili((span.x+span.y)*0.71)+5
	var keep := {}
	var wanted := {}
	_warm.clear()
	var lights: Array[Vector3] = []
	# Use a signed shift for floor division, preserving seams west of Haven.
	var min_c := Vector2i((center.x-radius)>>3,(center.y-radius)>>3)
	var max_c := Vector2i((center.x+radius)>>3,(center.y+radius)>>3)
	var room := s.mode=="room"
	if room:
		# Small interiors all fit one batch. Skip outdoor streaming work
		# and avoid selecting different light sets across the same floor.
		min_c = Vector2i.ZERO
		max_c = Vector2i.ZERO
	for y in range(min_c.y,max_c.y+1):
		for x in range(min_c.x,max_c.x+1):
			var key := Vector2i(x,y)
			var rect := Rect2i(-7,-5,15,11) if room else Rect2i(key*WIDTH,Vector2i.ONE*WIDTH)
			var offset := Vector2(rect.get_center()-center)
			if absf(offset.dot(RIGHT))>span.x+7 or absf(offset.dot(DOWN))>span.y+10: continue
			keep[key] = true
			if not _ground.has(key):
				var mesh: Node3D = _terrain.build(world,s,rect)
				_stage.add_child(mesh)
				_ground[key] = mesh
				# Terrain data lives for the lifetime of this chunk. Harvest
				# claims and falling trees are evaluated separately below.
				var cells: Array[Dictionary] = []
				for j in range(rect.position.y,rect.end.y):
					for i in range(rect.position.x,rect.end.x):
						var cell := Vector2i(i,j)
						var tile: Dictionary = world.tile(cell)
						var art: String = tile.object
						if art.is_empty() or art=="fish": continue
						cells.append({"art":art,"id":art,"kind":art,"p":cell,"region":tile.region,"reduced":_quiet})
				mesh.set_meta("resources",cells)
			for resource: Dictionary in _ground[key].get_meta("resources"):
				var p: Vector2i = resource.p
				if not _near(p,span): continue
				if Harvest.depleted(s,p) and not _falling(p):
					if resource.art!="tree": continue
					_need(p,{"art":"stump","id":"stump","kind":"stump","p":p,"region":resource.region,"reduced":_quiet},s,wanted,lights)
				else:
					_need(p,resource,s,wanted,lights)
	for old: Vector2i in _ground.keys():
		if not keep.has(old):
			_ground[old].queue_free()
			_ground.erase(old)
	for anchor: Dictionary in world.anchors:
		if anchor.kind == "npc" or not _near(anchor.p,span): continue
		_need(str(anchor.id),anchor,s,wanted,lights)
	if s.mode == "field" and not s.blocks.is_empty():
		var small := s.blocks.size()<(radius*2+1)*(radius*2+1)
		if small:
			for p: Vector2i in s.blocks:
				if _near(p,span): _stack(p,s,wanted,lights)
		else:
			for dx in range(-radius,radius+1):
				for dy in range(-radius,radius+1):
					var p := center+Vector2i(dx,dy)
					if s.blocks.has(p) and _near(p,span): _stack(p,s,wanted,lights)
	_stations.clear()
	_portals.clear()
	_flares.clear()
	for old: Variant in _objects.keys():
		var object: Dictionary = _objects[old]
		if not wanted.has(old):
			object.node.queue_free()
			_objects.erase(old)
			_contacts_dirty = true
		elif object.dungeon:
			_stations.append(object)
			if object.anchor.kind in ["dungeon","gate","rift","shadow"]:
				_portals.append(object.p)
		elif object.anchor.art in ["lamp","campfire","hearth","lantern","stove","furnace","home","tavern","shop","town"]:
			_flares.append(object)
	if _contacts_dirty:
		_contact_shadows()
		_contacts_dirty = false
	lights.sort_custom(func(a:Vector3,b:Vector3)->bool: return a.distance_squared_to(at(s.pos)) < b.distance_squared_to(at(s.pos)))
	_warm = lights.slice(0,4)
	# The same four local lights follow the candles on the tables.
	# Keep both banks lit, independent of which guest is nearest.
	if s.mode=="room" and s.place=="tavern":
		_warm.assign([Vector3(-3.93,1.44,2.12),Vector3(3.67,1.44,2.12),
			Vector3(-1.9,1.67,-1.1),Vector3(2.08,1.67,-1.1)])
	elif s.mode=="room" and s.place=="home" and Homelife.lit(s):
		_warm.push_front(Vector3(1.63,1.32,0.22))
		if _warm.size()>4: _warm.resize(4)
	if s.mode=="room":
		_panes.clear()
		for chunk: Node3D in _ground.values():
			if chunk.has_meta(&"panes"):
				_panes.append_array(chunk.get_meta(&"panes"))
		_atmosphere.panes = _panes

func _contact_shadows() -> void:
	var multi := _contacts.multimesh
	if multi.instance_count<_objects.size():
		multi.instance_count = _objects.size()+32
	var i := 0
	for item: Dictionary in _objects.values():
		var radius := 2.20 if item.width>2 else 0.91 if item.tree else 0.68 if item.dungeon else 0.52
		var transform_3d := Transform3D(Basis.from_scale(Vector3(2.24*radius,1,2.24*radius)),at(item.p,0.041))
		multi.set_instance_transform(i,transform_3d)
		i += 1
	multi.visible_instance_count = i

func _near(p: Vector2,span: Vector2) -> bool:
	var offset := p-_center
	var y := offset.dot(DOWN)
	return absf(offset.dot(RIGHT))<span.x+3 and y>-span.y-2 and y<span.y+6

func _falling(p: Vector2i) -> bool:
	return _wood.get("cut",false) and _wood.p==p and _wood.fall<1.0

func _stack(p: Vector2i,s: State,wanted: Dictionary,lights: Array[Vector3]) -> void:
	var key := "block:%s"%p
	var signature: int = _blocks.signature(s,p)
	_visible_stacks[p] = signature
	for kind: String in s.blocks[p]:
		if kind in ["stove","furnace","lamp","lantern","campfire"]:
			lights.append(at(p,1.2))
	wanted[key] = true
	if _objects.has(key) and _objects[key].sig==signature: return
	_register(key,_blocks.make(s,p),{"p":p,"art":"block"},false,signature)
	var high := 0.0
	for part: String in s.blocks[p]:
		if part in ["floor","garden","bridge"]: continue
		high = maxf(high,3.0 if part in ["roof","iron_beam","flag","wall","door","lantern"] else 1.1)
	_objects[key].height = high

func _need(key: Variant,anchor: Dictionary,s: State,wanted: Dictionary,lights: Array[Vector3]) -> void:
	var id := str(anchor.get("art",anchor.id))
	wanted[key] = true
	if id in ["lamp","campfire","stove","furnace","lantern"] and (id!="lamp" or Homelife.lit(s)):
		lights.append(at(anchor.p,1.45))
	if _objects.has(key) and _objects[key].sig==id: return
	var node: Node3D
	var dungeon: bool = anchor.kind in SITES or (s.mode in ["dungeon","shadow_field"] and anchor.kind=="exit")
	if id in TREE_TYPES or id=="stump":
		node = _trees.make(id,absi(hash(anchor.p)^s.seed_value),anchor.region)
	elif anchor.kind in ["room","town"]:
		node = _buildings.make(anchor)
	elif dungeon:
		node = _dungeon.make(anchor,s)
	else:
		var detail := anchor.duplicate()
		detail.reduced = _quiet
		node = _props.make(detail,s.place,s)
	_register(key,node,anchor,dungeon,id)

func _register(key: Variant,node: Node3D,anchor: Dictionary,dungeon: bool,sig: Variant) -> void:
	_contacts_dirty = true
	if _objects.has(key): _objects[key].node.queue_free()
	node.position = at(anchor.p)
	_stage.add_child(node)
	var surfaces := {}
	if node is GeometryInstance3D: surfaces[node] = node.material_override
	for child: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false):
		surfaces[child] = child.material_override
	var tall: bool = anchor.get("kind","") in ["room","town"]
	var tree: bool = anchor.art=="tree"
	var width := 2.15 if tall else (1.45 if tree else 0.73)
	var height := 4.85 if tall or tree else (2.9 if dungeon or anchor.art in ["block","hearth","lamp","well"] else 1.15)
	if anchor.get("id","")=="dungeon0":
		width = 1.73
		height = 4.1
	if tree:
		var foliage := node.get_node("Growth") as MeshInstance3D
		height = foliage.get_aabb().end.y*foliage.scale.y
		width = 1.22
	if anchor.art in ["lamp","lantern"]:
		width = 0.29
		height = 1.55 if anchor.art=="lantern" else 2.20
	if anchor.art in ["herb","mushroom","bush","stump","exit","stairs","campfire"]:
		height = 0.0
	_objects[key] = {"node":node,"anchor":anchor,"sig":sig,"dungeon":dungeon,"tree":tree,
		"width":width,"height":height,"surfaces":surfaces,"fade":0.0,"p":Vector2(anchor.p)}

func _cutaways(s: State,dt: float) -> void:
	var eye := s.pos
	for item: Dictionary in _objects.values():
		var delta: Vector2 = item.p-eye
		if item.tree and not _wood.is_empty() and _wood.p==item.anchor.p:
			var axis := at(_wood.direction).cross(Vector3.UP).normalized()
			if not axis.is_zero_approx():
				var angle := -1.42*pow(float(_wood.fall),2) if _wood.cut else float(_wood.impact)*-0.04
				item.node.basis = Basis(axis,angle)
		elif item.tree and item.node.basis!=Basis.IDENTITY:
			item.node.basis = Basis.IDENTITY
		var f := delta.dot(DOWN)
		var overlap: bool = f>0.03 and absf(delta.dot(RIGHT))<item.width and f*tan(_pitch)+0.58<item.height
		if _kitchen.visible and item.p.is_equal_approx(_kitchen.focus):
			overlap = false
		if item.tree and _waterworks.at_well:
			var local: Vector2 = item.p-_waterworks.focus
			if local.dot(DOWN)>0 and absf(local.dot(RIGHT))<2.2 and local.dot(DOWN)<5.0:
				overlap = true
		if item.tree and not overlap:
			for door: Vector2 in _portals:
				var offset: Vector2 = item.p-door
				if offset.dot(DOWN)>0.0 and absf(offset.dot(RIGHT))<1.87 and offset.dot(DOWN)<4.3:
					overlap = true
					break
		if item.tree and not _wood.is_empty() and _wood.p==item.anchor.p and _wood.cut:
			overlap = false
		var target := 0.77 if overlap else 0.0
		var amount := target if _quiet or dt<=0.0 else move_toward(item.fade,target,dt*5.5)
		if is_equal_approx(item.fade,amount): continue
		var change_material: bool = (item.fade>0.23) != (amount>0.23)
		item.fade = amount
		if item.anchor.art=="ore":
			# Keep the mineral tips and the actual footprint when the camera
			# crosses a vein. A building cutaway would hide its identity.
			item.node.scale.y = 1.0-amount*0.67
			continue
		if not change_material: continue
		if item.tree:
			var form := item.node.get_node("Growth") as MeshInstance3D
			form.mesh = form.get_meta(&"roots" if amount>0.23 else &"crown")
			continue
		for surface: GeometryInstance3D in item.surfaces:
			if not is_instance_valid(surface): continue
			# Keep the visible footprint of player-built shelters, even when
			# their roof has to yield to the pilgrim or a danger marker.
			if item.anchor.art=="block" and surface.get_parent().name in [&"Floor",&"Bridge",&"Garden"]:
				continue
			# Keep the low sill and threshold without drawing a screen-space ghost.
			surface.material_override = _cutaway if amount>0.23 else item.surfaces[surface]

func overlay(canvas: Node2D,s: State) -> void:
	canvas.draw_texture_rect(_shade,Rect2(Vector2.ZERO,size),false)
	if s.mode=="room":
		canvas.draw_texture_rect(_haze,Rect2(-size*0.17,size*1.34),false)
	_glow(canvas,s)
	if canvas._build != "":
		_preview(canvas,s)
	else:
		if canvas._selection_visible():
			_marker(canvas,interaction(canvas._target))
		canvas._draw_markers()
	if not _wood.is_empty(): _chop(canvas)
	_fx.overlay(canvas,s,camera)

func _glow(canvas: Node2D,s: State) -> void:
	var night := smoothstep(300.0,460.0,absf(s.minute-750.0))
	var warm := 0.77 if s.mode in ["room","dungeon"] else lerpf(0.22,0.92,night)
	for item: Dictionary in _flares:
		if item.anchor.art=="lamp" and not Homelife.lit(s): continue
		if item.fade>0.23: continue
		var p: Vector2 = item.p
		var local := p
		var high := 0.65
		var radius := 0.81
		match str(item.anchor.art):
			"lamp","lantern":
				if s.mode=="room" or item.anchor.art=="lantern": high=1.23
				else:
					local.x += 0.34
					high = 1.635
			"home","tavern","town","shop":
				local += Vector2(0.6,1.72)
				high = 1.9
			"hearth":
				local.y += 0.51
				radius = 1.47
			"campfire":
				high = 0.46
				radius = 1.12
			"stove": high = 1.02
		var center := project(local,high)
		if center.distance_squared_to(project(s.pos,1.1)) < pow(_pixels*0.40,2): continue
		var extent := Vector2.ONE*_pixels*radius
		var flicker := 1.0 if _quiet else 0.95+0.05*sin(_last*6.8+local.y)
		canvas.draw_texture_rect(_aura,Rect2(center-extent,extent*2),false,Color(Color.WHITE,warm*flicker))

func _marker(c: Node2D,p: Vector2) -> void:
	var pulse := 1.0 if _quiet else 1.0+0.06*sin(_last*5)
	for j in 4:
		var arc := PackedVector2Array()
		for i in 9: arc.append(project(p+Vector2.from_angle(j*PI/2+0.2+i*0.14)*0.52*pulse,0.035))
		c.draw_polyline(arc,INK,4.5,true)
		c.draw_polyline(arc,Waypoint.MINT,2,true)

func _project_grid(s: State) -> void:
	# The six-tile lattice is fixed while the cursor moves. Batch its faint
	# outlines and project only once per camera or viewport change.
	if _grid_center==_center and _grid_size==size and _grid_pixels==_pixels: return
	_grid_center = _center
	_grid_size = size
	_grid_pixels = _pixels
	_grid_cells.clear()
	_grid_lines.clear()
	var origin := Vector2i(s.pos.round())
	for x in range(-6,7):
		for y in range(-6,7):
			var cell := origin+Vector2i(x,y)
			if Vector2(cell).distance_to(s.pos)>6: continue
			var points := PackedVector2Array()
			for p: Vector2 in [Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,0.5),Vector2(-0.5,0.5)]:
				points.append(project(Vector2(cell)+p))
			_grid_cells[cell] = points
			for i in 4:
				_grid_lines.append(points[i])
				_grid_lines.append(points[(i+1)%4])

func _preview(c: Node2D,s: State) -> void:
	_project_grid(s)
	c.draw_multiline(_grid_lines,Color("#ffeda331"),1.0,true)
	var color := Color("#81ffbf") if c._valid else Color("#ff6644")
	var active: Array = c._plan.keys()
	if not c._plan.has(c._cursor): active.append(c._cursor)
	for cell: Vector2i in active:
		if not _grid_cells.has(cell): continue
		var points: PackedVector2Array = _grid_cells[cell]
		c.draw_colored_polygon(points,Color(color,0.32))
		var outline := points.duplicate()
		outline.append(points[0])
		c.draw_polyline(outline,color,2.4,true)

func _chop(c: Node2D) -> void:
	var point := project(_wood.p,1.82)
	if not _wood.cut:
		c.draw_rect(Rect2(point-Vector2(34,5),Vector2(68,10)),INK)
		c.draw_rect(Rect2(point-Vector2(31,2),Vector2(62.0*_wood.progress,4)),GOLD)
	if not _quiet and _wood.impact>0.0:
		for i in 8:
			var t := 1.0-float(_wood.impact)
			var center := project(_wood.p,0.75)+Vector2((i-3.5)*13*t,70*t*t-(i%3+1)*22*t)
			c.draw_line(center,center+Vector2(4,-3),Color("#f1bc7e"),2.7,true)
