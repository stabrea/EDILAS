extends Node2D
## Field, rooms and dungeons share one camera and one foot-sorted actor pass.
## No drawing callback may give items, unlock the map or advance the session.

const State = preload("res://core/state.gd")
const Art = preload("res://art/environment.gd")
const Grid = preload("res://view/grid.gd")
const Ground = preload("res://view/ground.gd")
const Habitation = preload("res://view/habitation.gd")
const Motion = preload("res://view/motion.gd")
const Air = preload("res://view/air.gd")
const Entry = Grid.Entry
const Nodes = preload("res://journey/nodes.gd")
const Water = preload("res://journey/swimming.gd")
const WorldView = preload("res://pilgrimage3d/world_view.gd")
var use_3d := DisplayServer.get_name() != "headless"
var _scene: WorldView
const BUILDINGS := ["town", "home", "shop", "tavern"]
const WARM := ["stove", "lantern", "lamp", "hearth", "furnace", "campfire"]
const DUSK := Color("271930")
const GOLD := Color("ffde85")
const CLEAR := Color("82ffcd")
const BLOCKED := Color("ff8a70")

var marker_exclusions: Array[Rect2] = []
var _world: RefCounted
var _actors: RefCounted
var _combat: RefCounted
var _craft: RefCounted
var _puzzle: RefCounted
var _cache_collected: Callable
var _art := Art.new()
var _grid := Grid.new()
var _air := Air.new()
var _motion := Motion.new()
var _ground := Ground.new()
var _s: State
var _target: Dictionary
var _destination: Dictionary = {}
var _guidance := true
var _label_scale := 1.0
var touch_markers:=false
var _waypoint := preload("res://view/waypoint.gd").new()
var _build: String
var _cursor: Vector2i
var _valid: bool
var _plan: Dictionary = {}
var _visible_rows: Array[Grid.Entry] = []
var _hero: Vector2
var angling := preload("res://view/angling.gd").new()
var interaction_center := Vector2.ZERO
var dungeon_zoom := 3.0
var orbit := preload("res://view/orbit.gd").new()
var valve_board := false
var kitchen_route := ""
var bedside := false
var water_route := ""
var water_dt := 0.0
var pantry_open := false
var family_open := false
var evening_open := false
var market_focus := Vector2.INF
var yard_open := false
var kitchen_dt := 0.0
var service_board := false
var _diners: Dictionary = {}
# Keep table animation running while the open counter pauses the simulation.
var _service_clock := 0.0
var _service_id := 0

func show_service(patron: int, slot: int, dish: String) -> void:
	if slot>=0 and slot<Habitation.SEATS.size() and patron in range(8):
		_diners[slot] = {"patron":patron,"dish":dish,"age":0.0}

func update_service(s: State, dt: float) -> void:
	if s.mode!="room" or s.place!="tavern":
		if _service_id!=0 or not _diners.is_empty():
			_diners.clear()
			_service_clock = 0.0
			_service_id = 0
		return
	if _service_id!=0 and _service_id!=s.get_instance_id():
		_diners.clear()
		_service_clock = 0.0
	_service_id = s.get_instance_id()
	_service_clock += dt
	if _diners.is_empty(): return
	var inn: Dictionary = s.social.inn
	for slot: int in _diners.keys():
		var meal: Dictionary = _diners[slot]
		meal.age += dt
		var occupied: bool = inn.table>=0 and (int(inn.get("seat_slot",0))==slot or inn.table==meal.patron)
		for guest: Dictionary in inn.get("waiting",[]):
			if guest.get("slot")==slot or guest.patron==meal.patron: occupied=true
		if occupied or meal.age>=5.0: _diners.erase(slot)
var _valves := Vector3.ZERO
var _drain_room := ""
var _drain_clock := 0.0
var _berry_cell := Vector2i.ZERO
var _berry_at := -10.0

func show_berries(point: Vector2i) -> void:
	_berry_cell = point
	_berry_at = _s.elapsed if _s != null else -10.0

func _berry_drop() -> void:
	if _s.mode != "field": return
	var age := _s.elapsed - _berry_at
	if age < 0 or age >= 0.8: return
	var root := _grid.to_canvas(Vector2(_berry_cell))
	for i in 3:
		var start := root + Vector2((i-1)*6,-13-2*(i%2))
		var foot := root + Vector2((i-1)*10,1)
		var t := clampf(age*2.8-i*0.09,0,1)
		var at := start.lerp(foot,t*t)-Vector2(0,sin(PI*t)*4)
		at = at.lerp(_hero-Vector2(0,11),smoothstep(0.42,0.8,age))
		if _air.quiet: at = foot
		at = at.round()
		draw_rect(Rect2(at-Vector2(3,2),Vector2(6,5)),Color("#41293b"))
		draw_rect(Rect2(at-Vector2(2,1),Vector2(4,3)),Color("#e46367"))
		draw_rect(Rect2(at-Vector2(1,3),Vector2(2,2)),Color("#adc68a"))

func update_valves(s: State, dt: float, reduced: bool) -> void:
	if s.mode != "dungeon" or s.place != "dungeon0" or s.floor_no != 2 or _puzzle._rule(s) != 1:
		_drain_room = ""
		return
	var room := "%d/%d" % [s.seed_value,s.cycle]
	var bits: int = _puzzle._read(s)
	for i in 3:
		var open := 1.0 if (bits & (1<<i)) == 0 else 0.0
		_valves[i] = open if reduced or room != _drain_room else move_toward(_valves[i],open,dt*3.0)
	_drain_room = room
	_drain_clock = 0.0 if reduced else fmod(_drain_clock+dt,4.0)
var _occlude: Array[Vector2] = []
var _landmarks: Array[Vector2] = []

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2.ONE * Grid.ZOOM
	_ground.paper = _art
	_ground.show_behind_parent = true
	add_child(_ground)

func bind(world: RefCounted, actors: RefCounted, combat: RefCounted, craft: RefCounted,
		puzzle: RefCounted = null, cache_collected: Callable = Callable()) -> void:
	_world = world
	_actors = actors
	_combat = combat
	_craft = craft
	_puzzle = puzzle
	_cache_collected = cache_collected

# Use the same destination as the HUD, including pins and interior exits.
func set_guidance(destination: Dictionary, free: bool, text_scale: float = 1.0) -> void:
	_destination = destination if free else {}
	_guidance = free
	_label_scale = text_scale

func refresh(s: State, target: Dictionary, build: String, cursor: Vector2i, valid: bool, reduced: bool) -> void:
	_s = s
	_target = target
	_build = build
	_cursor = cursor
	_valid = valid
	if s == null or s.mode == "arena":
		_ground.hide()
		if is_instance_valid(_scene):
			_scene.hide()
		queue_redraw()
		return
	if use_3d:
		if not is_instance_valid(_scene):
			_scene = WorldView.new()
			_scene.show_behind_parent = true
			add_child(_scene)
		_ground.hide()
		_plan = _craft.footprint(s,_cursor,_build) if _build != "" else {}
		scale = Vector2.ONE
		_scene.show()
		_scene.sync(self,s,reduced)
		queue_redraw()
		return
	if is_instance_valid(_scene):
		_scene.hide()
	_ground.show()
	# A shorter camera travel in small rooms keeps the door and furniture in view.
	var focus := s.pos * 0.45 if s.mode == "room" else s.pos
	var viewport_size := get_viewport_rect().size
	var limit := maxf(Grid.ZOOM,minf(viewport_size.x/(9*32.0),viewport_size.y/(6*32.0)))
	_grid.zoom = minf(dungeon_zoom,limit) if s.mode == "dungeon" else Grid.ZOOM
	if valve_board:
		_grid.zoom = minf(_grid.zoom,maxf(1.5,interaction_center.x*2.0/256))
	scale = Vector2.ONE*_grid.zoom
	_grid.frame(focus, s.mode not in ["field", "shadow_field"], viewport_size)
	if angling.active or angling.landing > 0.0:
		var bank_eye := _grid.raw(s.pos.lerp(Vector2(angling.pool),0.5))-interaction_center/_grid.zoom
		var blend := 1.0 if angling.active else (0.0 if reduced else smoothstep(0,0.45,angling.landing))
		_grid.eye = _grid.eye.lerp(bank_eye,blend).round()
		_grid.rect.position = _grid.eye
	elif valve_board:
		var center: Dictionary = _world.lookup("shrine")
		_grid.eye = (_grid.raw(Vector2(center.p)-Vector2(1,-1))-interaction_center/_grid.zoom).round()
		_grid.rect.position = _grid.eye
	elif service_board:
		_grid.eye = (_grid.raw(Vector2(0,1.2))-interaction_center/_grid.zoom).round()
		_grid.rect.position = _grid.eye
	_hero = _grid.to_canvas(s.pos)
	_plan = _craft.footprint(s, _cursor, _build) if _build != "" else {}
	_air.update(s, reduced, _grid.eye)
	_motion.advance(s)
	_ground.refresh(s, _world, _grid, _air.sun)
	queue_redraw()

func project(p: Vector2) -> Vector2:
	if use_3d and is_instance_valid(_scene):
		return _scene.project(p)
	return _grid.project(p)

func interaction_point(a: Dictionary) -> Vector2:
	if use_3d and is_instance_valid(_scene):
		return _scene.project(_scene.interaction(a))
	# Wide buildings are rooted at their footprint, while players interact
	# with the door at the projected southwest edge.
	var point := project(Vector2(a.p))
	if a.get("kind", "") in ["room", "town"]:
		point += Vector2(-52, 25) * _grid.zoom
	return point

func unproject(screen: Vector2) -> Vector2:
	if use_3d and is_instance_valid(_scene):
		return _scene.unproject(screen)
	return _grid.unproject(screen)

func aim_at(origin: Vector2, screen: Vector2) -> Vector2:
	if use_3d and is_instance_valid(_scene):
		return _scene.aim_at(origin, screen)
	return direction(screen - project(origin))

func direction(screen_vec: Vector2) -> Vector2:
	if use_3d and is_instance_valid(_scene):
		return _scene.direction(screen_vec)
	return _grid.direction(screen_vec)

func _selection_visible() -> bool:
	return _guidance and _build.is_empty() and _target.has("p") and not (
		_target.get("id") == "fish" and Water.active(_s))

func _marker_layout() -> Dictionary:
	if not _guidance or not _build.is_empty() or not _s or _s.mode == "arena":
		return {}
	var selected := interaction_point(_target) if _selection_visible() else Vector2.INF
	# At a counter the selected person needs the space above the player.
	# Retain the actual destination on the compass and relief map.
	var nearby_turn:bool=use_3d and _destination.get("id")=="passage" and selected.is_finite()
	if nearby_turn or not _destination.has("p"):
		return {"selected":selected} if selected.is_finite() else {}
	var foot := interaction_point(_destination)
	var well: bool = _destination.id == "well"
	var rise := (50.0 if well else 35.0) * _grid.zoom
	if use_3d and is_instance_valid(_scene):
		var crown := _scene.project(_scene.interaction(_destination),2.35 if well else 1.65)
		rise = foot.y-crown.y
	return _waypoint.layout(_destination,foot,rise,selected,project(_s.pos),get_viewport_rect(),_label_scale,marker_exclusions)

func _draw_markers() -> void:
	var marks := _marker_layout()
	if marks.is_empty():
		return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE/scale)
	if touch_markers and use_3d:
		if preload("res://world/mine_walk.gd").first(_s) and _s.pos.y>11.5:marks.erase("rect")
		_waypoint.paint_touch(self,marks,project(_s.pos),_s.battle.get("aggro",false),marker_exclusions)
	else:
		_waypoint.paint(self,marks)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw() -> void:
	if not _s or _s.mode == "arena":
		return
	if use_3d and is_instance_valid(_scene):
		_scene.overlay(self,_s)
		return
	_collect()
	if _s.mode == "room" and _s.place == "tavern":
		Habitation.pennants(self, _s, _grid)
	_air.water(self, _grid, _ground.water)
	_floor_pass()
	_atmosphere()
	# The preview belongs to the terrain. Drawing it after the avatar used
	# to hide the face when selecting a floor one tile upscreen.
	if _build != "":
		_build_preview()
	for e in _visible_rows:
		if e.kind == Entry.Kind.HERO and _selection_visible() and _close_focus():
			_focus()
		match e.kind:
			Entry.Kind.PROP: _prop(e)
			Entry.Kind.STACK: _column(e)
			_:
				if e.data.has("dining"):
					Habitation.draw_diner(self,e,_air.quiet)
					continue
				var reach := Vector2.ZERO
				if e.kind == Entry.Kind.HERO:
					if angling.active or angling.landing > 0:
						reach = _grid.raw(Vector2(angling.pool)-_s.pos)
					elif _s.mode=="field" and _s.elapsed>=_berry_at and _s.elapsed-_berry_at<0.4:
						reach = _grid.raw(Vector2(_berry_cell)-_s.pos)
				_motion.draw(self, _s, _grid, _air, _actors, e,reach)
	_air.weather(self, _s, _grid)
	_berry_drop()
	angling.paint(self,_grid,_hero,_air.quiet)
	if _selection_visible() and not _close_focus():
		_focus()
	_draw_markers()
	# Danger cues are always brighter than darkness, fog and roofs.
	_combat.render_fx(self, _s, _grid.to_canvas)

func _collect() -> void:
	_visible_rows.clear()
	_occlude.clear()
	_landmarks.clear()
	_occlude.append(_hero)
	if _build != "":
		_occlude.append(_grid.to_canvas(_cursor))
	var bounds := _grid.rect.grow_individual(45, 25, 45, 96)
	for prop in _ground.props:
		if not bounds.has_point(prop.foot) or Nodes.depleted(_s, prop.cell):
			continue
		_visible_rows.append(Entry.new(Entry.Kind.PROP, prop.foot - _grid.eye, prop.cell, prop.id,
				prop.region, prop.data, prop.variant))
	var broad := _grid.rect.grow_individual(108, 54, 108, 138)
	for site: Dictionary in _world.anchors:
		var p: Vector2i = site.p
		var foot := _grid.raw(p)
		if not broad.has_point(foot):
			continue
		if site.kind == "npc":
			if site.id == _s.companion:
				continue
			var npc := _motion.stride(_grid, site.id, p, true)
			var projected := _grid.to_canvas(npc.pos)
			var sprite: String=site.art
			if site.id.begins_with("vendor_"):
				sprite=["lily","harold","marcus","martha","silas","garrett","elena","marcus","rosalind","thomas"][int(site.id.get_slice("_",1))]
			_visible_rows.append(Entry.new(Entry.Kind.NPC, projected, p, sprite, site.region, npc))
			if _target.get("id", "") == site.id:
				_occlude.append(projected)
		else:
			if site.kind in ["dungeon", "gate", "ruin", "rift", "shadow"]:
				_landmarks.append(foot - _grid.eye)
			_visible_rows.append(Entry.new(Entry.Kind.PROP, foot - _grid.eye, p, site.art, site.region, site))
	# For very large settlements iterate the small visible cell set instead.
	if _s.mode == "field":
		var keys := _s.blocks.keys() if _s.blocks.size() <= _ground.cells.size() else _ground.cells.keys()
		for p: Vector2i in keys:
			if _s.blocks.has(p) and _ground.cells.has(p):
				_visible_rows.append(Entry.new(Entry.Kind.STACK, _grid.to_canvas(p), p, "", _ground.cells[p].region))
		Habitation.append_camp(_s, _grid, _visible_rows, _ground.cells)
	elif _s.mode == "room" and _s.place == "tavern":
		Habitation.append_inn(_s, _grid, _visible_rows)
		for slot: int in _diners:
			var seat: Vector2i = Habitation.SEATS[slot]
			_visible_rows.append(Entry.new(Entry.Kind.NPC,_grid.to_canvas(seat)-Vector2(0,5),seat,"diner",_s.region,{"dining":_diners[slot]}))
	if not _s.companion.is_empty() and _s.battle.has("companion"):
		var follower := _motion.stride(_grid, "follower", _s.battle.companion)
		_visible_rows.append(Entry.new(Entry.Kind.FRIEND, _grid.to_canvas(follower.pos),
				Vector2i(Vector2(follower.pos).round()), _s.companion, _s.region, follower))
	for mob: Dictionary in _s.battle.get("mobs", []):
		var foot := _grid.raw(mob.p)
		if not bounds.has_point(foot):
			continue
		var point := foot - _grid.eye
		_visible_rows.append(Entry.new(Entry.Kind.ENEMY, point, Vector2i(Vector2(mob.p).round()), mob.kind, mob.region, mob))
		if mob.active and (mob.tell > 0.0 or point.distance_to(_hero) < 135.0):
			_occlude.append(point)
	_visible_rows.append(Entry.new(Entry.Kind.HERO, _hero, Vector2i(_s.pos.round()), "hero", _s.region))
	_visible_rows.sort_custom(Entry.before)

func _floor_pass() -> void:
	for e in _visible_rows:
		if e.kind == Entry.Kind.STACK:
			for id: String in _s.blocks[e.cell]:
				if _craft.layer(id) != 0:
					continue
				var variant := _variant(e.cell, id)
				if id == "garden" and variant % 3 == 2:
					var crop: String = _s.craft.plots[e.cell].get("crop", "carrot")
					if crop in ["berry", "herb"]:
						_art.draw_prop(self, e.foot, id, e.region, variant - 2, "field", _air.sun)
						_art.draw_prop(self, e.foot, "bush" if crop == "berry" else "herb", e.region, 0, "field", _air.sun)
						continue
				_art.draw_prop(self, e.foot, id, e.region, variant, "field", _air.sun)
		elif e.kind == Entry.Kind.PROP and e.id in BUILDINGS:
			_air.shadow(self, e.foot, 125)
		elif e.kind == Entry.Kind.PROP and e.id == "tree":
			_air.shadow(self, e.foot, 56)
	if _build != "":
		var center := Vector2i(_s.pos.round())
		for x in range(-6, 7):
			for y in range(-6, 7):
				var p := center + Vector2i(x, y)
				var distance := _s.pos.distance_to(Vector2(p))
				if distance <= 6.0:
					var line := _outline(_grid.to_canvas(p), 1.0)
					# Each shared edge is drawn once. Keep the player's floor
					# grain visible and feather the grid at the reach limit.
					var fade := 1.0 - smoothstep(4.0, 6.25, distance)
					var alpha := (0.09 if distance < 1.0 else 0.26) * fade
					draw_polyline(line.slice(0,3), Color("fff2c5", alpha), 1.0)

func _atmosphere() -> void:
	# Ground light is drawn first, underneath all physical objects.
	if _s.mode == "field":
		_air.wards(self, _s, _grid)
	for lamp in _ground.lamps:
		_air.fire(self, lamp - _grid.eye, Air.LANTERN, 1.3)
	if _air.night > 0.18:
		_air.glow(self, _hero, Vector2(155, 130), Color("ffb768", _air.night * 0.24))
	for e in _visible_rows:
		var light := e.id in WARM
		if e.kind == Entry.Kind.STACK:
			for id: String in _s.blocks[e.cell]:
				if id in WARM:
					light = true
					break
		if light:
			_air.glow(self, e.foot, Vector2(88, 52), Color(Air.LANTERN, 0.07 + 0.30 * _air.night))
		elif e.id in BUILDINGS:
			_air.glow(self, e.foot + Vector2(-46, 25), Vector2(104, 64), Color(Air.LANTERN, 0.10 + 0.23 * _air.night))
	if _selection_visible():
		_air.glow(self, _interaction_base(), Vector2(39, 21), Color(CLEAR, 0.33))

func _cut(p: Vector2, radius: float, height: float) -> float:
	var alpha := 1.0
	for actor: Vector2 in _occlude:
		alpha = minf(alpha, Grid.opacity(p - actor, radius, height))
	return alpha

func _prop(e: Grid.Entry) -> void:
	var ink := _air.sun
	if e.id in BUILDINGS:
		ink.a = _cut(e.foot, 84, 112)
		if ink.a < 0.95:
			# The foundation remains visible through the cutaway so the
			# three-by-three collision footprint never reads as open grass.
			var outline := _outline(e.foot, 3.0)
			draw_colored_polygon(outline.slice(0, 4), Color("28172e95"))
			draw_polyline(outline, Color("3c2135bd"), 2.0)
			draw_polyline(outline, Color("b3916dce"), 1.0)
	elif e.id in ["tree", "gate", "dungeon", "shadow", "rift"]:
		ink.a = _cut(e.foot, 34, 90)
		if e.id == "tree":
			for entrance in _landmarks:
				ink.a = minf(ink.a, Grid.opacity(e.foot - entrance, 36.0, 84.0))
	elif e.id not in ["fish", "exit", "stairs", "herb", "mushroom"]:
		ink.a = _cut(e.foot, 11, 44) if e.id == "lamp" else _cut(e.foot, 15, 36)
	if e.region == 1 and _s.flags.get("law", "") == "heal":
		ink *= Color("d2ffd2")
	if e.id == "gate" and e.region < _s.unlocked:
		ink = ink.lerp(Color("a3fff9", ink.a), 0.38)
	if _plan.has(e.cell):
		ink.a = minf(ink.a, 0.53)
	var opened := e.id == "treasure" and _cache_collected.is_valid() and bool(_cache_collected.call())
	if opened:
		ink *= Color("a1a9bc")
	if e.data.get("kind", "") == "mine_station":
		_mine_station_art(e,ink)
	else:
		_art.draw_prop(self, e.foot, e.id, e.region, e.variant, "field" if _s.mode == "shadow_field" else _s.mode, ink)
	if e.id=="table" and _s.mode=="room" and _s.place=="tavern":
		var slot := Habitation.SEATS.find(e.cell)
		if _diners.has(slot):
			var meal: Dictionary = _diners[slot]
			Habitation.place_setting(self,e.foot,meal.dish,meal.age,_air.quiet)
	if ink.a > 0.7 and _s.mode == "dungeon":
		_dungeon_signal(e, opened)
	if ink.a > 0.7:
		_light_prop(e.foot, e.id)
		if e.id in ["bar", "home", "tavern", "town", "furnace"]:
			Habitation.details(self, _s, e.id, e.foot)
		if e.region == 0 and e.id in ["shop", "furnace", "bar", "well", "altar"]:
			Habitation.restoration(self, _s, e.id, e.foot, _air)

# Original pixel geometry distinguishes mechanisms from generic furniture.
# Interaction labels and the menu fallback carry information beyond colour.
func _mine_station_art(e: Grid.Entry, ink: Color) -> void:
	var p := e.foot
	var dark := Color("201924") * ink
	var frame := Color("806052") * ink
	var bright := Color("d1ac78") * ink
	draw_rect(Rect2(p + Vector2(-13,-7),Vector2(26,7)),dark)
	draw_rect(Rect2(p + Vector2(-11,-6),Vector2(22,4)),frame)
	var id: String = e.data.get("id","")
	if id.begins_with("mine_valve_"):
		draw_rect(Rect2(p + Vector2(-5,-26),Vector2(10,20)),dark)
		draw_rect(Rect2(p + Vector2(-3,-25),Vector2(6,19)),frame)
		var n := int(id.trim_prefix("mine_valve_"))
		var opening := _valves[n]
		var hub := p+Vector2(0,-19)
		bright = bright.lerp(Color("#eac38b"),0.45)
		draw_arc(hub,8,0,TAU,16,dark,4)
		draw_arc(hub,8,0,TAU,16,bright,2)
		for spoke in 3:
			var angle := spoke*TAU/3+opening*1.65
			draw_line(hub,(hub+Vector2.from_angle(angle)*8).round(),bright,2)
		draw_rect(Rect2(hub-Vector2(2,2),Vector2(4,4)),frame)
		draw_rect(Rect2(p+Vector2(-7,-6),Vector2(14,11)),dark)
		draw_rect(Rect2(p+Vector2(-6,-5),Vector2(12,7*(1.0-opening)+1)),bright)
		if opening > 0.05:
			for stream in 3:
				var start := p+Vector2(-4+stream*4,-3)
				var end := start+Vector2(0,opening*(10+fposmod(_drain_clock*10+stream*2,5)))
				draw_line(start,end.round(),CLEAR,2)
	else:
		draw_rect(Rect2(p + Vector2(-10,-28),Vector2(20,22)),dark)
		draw_rect(Rect2(p + Vector2(-8,-26),Vector2(16,18)),frame)
		draw_rect(Rect2(p + Vector2(-6,-24),Vector2(12,14)),Color("76b8bc") * ink)
		for y: int in [-22,-18,-14]:
			draw_rect(Rect2(p + Vector2(-6,y),Vector2(5,1)),bright)

func _dungeon_signal(e: Grid.Entry, opened: bool) -> void:
	var p := e.foot
	if e.data.get("kind", "") == "mine_station":
		var number := str(e.data.get("station_number", ""))
		var badge := Rect2(p + Vector2(8,-35),Vector2(16,14))
		draw_rect(badge,DUSK)
		draw_rect(badge,GOLD,false,1.0)
		draw_string(ThemeDB.fallback_font,p + Vector2(10,-24),number,HORIZONTAL_ALIGNMENT_CENTER,12,11,GOLD)
	if e.id == "treasure":
		if opened:
			# Dark, open lid and tarnished hinge instead of a bright lock.
			draw_rect(Rect2(p - Vector2(12,21), Vector2(24,13)), DUSK)
			draw_rect(Rect2(p - Vector2(10,20), Vector2(20,7)), Color("754947"))
			draw_rect(Rect2(p - Vector2(11,13), Vector2(22,2)), Color("b28a5d"))
			draw_rect(Rect2(p - Vector2(11,11), Vector2(22,9)), Color("1b1627"))
			draw_rect(Rect2(p - Vector2(4,4), Vector2(9,4)), Color("624447"))
		else:
			_air.fire(self, p - Vector2(0, 9), GOLD, 0.96)
	if e.data.get("kind", "") == "ledger":
		# A small open book differentiates a record from loose crates.
		draw_rect(Rect2(p - Vector2(10,19), Vector2(21,12)), DUSK)
		draw_rect(Rect2(p - Vector2(9,18), Vector2(19,10)), Color("ffe4af"))
		for x in [-8, 2]:
			for y in [-16, -14, -12]:
				draw_rect(Rect2(p + Vector2(x,y), Vector2(6,1)), Color("794d49"))
		draw_rect(Rect2(p - Vector2(0,18), Vector2(1,10)), Color("8b4c37"))
	if _puzzle == null or e.id not in ["shrine","stairs"]:
		return
	var solved: bool = _puzzle.solved(_s)
	if e.id == "shrine" and solved:
		_air.fire(self, p - Vector2(0, 30), GOLD, 1.55, true)
		draw_polyline(PackedVector2Array([p + Vector2(-6,-30), p + Vector2(-1,-25),
				p + Vector2(6,-35)]), GOLD, 2.0)
	elif e.id == "stairs":
		if solved and (_s.difficulty == 0 or _combat.cleared(_s)):
			_air.fire(self, p, GOLD, 1.2)
		else:
			draw_rect(Rect2(p - Vector2(15, 2), Vector2(30, 5)), DUSK)
			draw_line(p - Vector2(15,0), p + Vector2(15,0), Color("a89a9f"))
			draw_rect(Rect2(p - Vector2(5,6), Vector2(10,13)), DUSK)
			draw_rect(Rect2(p - Vector2(3,5), Vector2(6,7)), GOLD, false, 1)
			draw_rect(Rect2(p - Vector2(4,1), Vector2(8,6)), GOLD)
			draw_rect(Rect2(p + Vector2(-1,0),Vector2(2,3)), DUSK)

func _light_prop(p: Vector2, id: String) -> void:
	match id:
		"lamp", "lantern":
			_air.fire(self, p + Vector2(10, -34 if _grid.iso else -19), Air.LANTERN)
		"campfire", "furnace", "hearth", "stove":
			var wick := 8 if id == "campfire" else 3 if id == "hearth" else 6
			_air.fire(self, p - Vector2(0, wick), Air.LANTERN, 1.35, true)
			if id == "furnace":
				_air.smoke(self, p - Vector2(0, 40), true)
		"altar", "shrine", "spirit", "rift", "shadow", "arcane":
			var hue := GOLD if _s.flags.get("ritual", false) and id == "altar" else Air.TIDE
			_air.fire(self, p - Vector2(0, 29), hue, 1.2, true)
		"town", "home", "shop", "tavern":
			_air.house(self, p, id, _s.flags.get("ritual", false))

func _variant(p: Vector2i, id: String) -> int:
	if id == "garden":
		var bed: Dictionary = _s.craft.get("plots", {}).get(p, {})
		return int(bed.get("stage", 0)) + (3 if bed.get("wet", false) else 0)
	return int(_s.craft.get("rot", {}).get(p, 0))

func _column(e: Grid.Entry) -> void:
	for id: String in _s.blocks[e.cell]:
		var layer: int = _craft.layer(id)
		if layer < 1:
			continue
		var ink := _air.sun
		var at := e.foot - Vector2(0, Grid.LIFT[layer])
		var radius := 29 if layer >= 2 or id in ["wall", "door"] else 11 if id == "lantern" else 17
		ink.a = _cut(e.foot, radius, 40 + Grid.LIFT[layer])
		if layer == 3 and _s.pos.distance_to(Vector2(e.cell)) < 2.3 \
				and "roof" in _s.blocks.get(Vector2i(_s.pos.round()), []):
			ink.a = 0.22
		if _plan.has(e.cell):
			ink.a = minf(ink.a, 0.53)
		_art.draw_prop(self, at, id, e.region, _variant(e.cell, id), "field", ink)
		if ink.a > 0.7:
			_light_prop(at, id)
	if _s.craft.get("jobs", {}).has(e.cell):
		_air.fire(self, e.foot - Vector2(0, 26), Air.TIDE, 0.82, true)

func _outline(p: Vector2, extent: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for q: Vector2 in [Vector2(-0.5,-0.5), Vector2(0.5,-0.5), Vector2(0.5,0.5), Vector2(-0.5,0.5)]:
		points.append((p + _grid.raw(q * extent)).round())
	points.append(points[0])
	return points

func _interaction_base() -> Vector2:
	return interaction_point(_target) / _grid.zoom

func _close_focus() -> bool:
	return Rect2(_hero - Vector2(36, 58), Vector2(72, 74)).has_point(_interaction_base())

func _focus() -> void:
	# Four short corner marks keep interaction targets readable without
	# permanently floating a name label over every potential target.
	var p := _interaction_base()
	var ring := _outline(p, 0.67 if _air.quiet else 0.67 + 0.025 * sin(_air.time * 3.0))
	for i in 4:
		var q := ring[i]
		var arc := PackedVector2Array([q.lerp(ring[(i + 3) % 4], 0.28), q, q.lerp(ring[i+1], 0.28)])
		draw_polyline(arc, DUSK, 3.0)
		draw_polyline(arc, CLEAR, 1.35)

func _build_preview() -> void:
	var tint := CLEAR if _valid else BLOCKED
	if _build == "remove" and _valid:
		tint = GOLD
	var cells: Array = _plan.keys() if not _plan.is_empty() else [_cursor]
	for p: Vector2i in cells:
		var base := _grid.to_canvas(p)
		var path := _outline(base, 1.0)
		var near_hero := Rect2(_hero - Vector2(46, 63), Vector2(92, 85)).has_point(base)
		var intensity := 0.72 if near_hero else 1.0
		var accent := Color(tint, intensity)
		draw_colored_polygon(path.slice(0, 4), Color(tint, 0.18 * intensity))
		var turn := int(_s.craft.get("turn", 0))
		if _build == "blueprint":
			var offset := p - _cursor
			for n in turn:
				offset = Vector2i(offset.y, -offset.x)
			turn = (turn + int(_s.craft.get("print_rot", {}).get(offset, 0))) % 4
		for id: String in _plan.get(p, []):
			var layer: int = _craft.layer(id)
			if _valid and layer >= 0:
				var top := base - Vector2(0, Grid.LIFT[layer])
				_art.draw_prop(self, top, id, _s.region, turn if id in ["door", "hopper"] else 0,
						"field", Color(tint.lightened(0.34), 0.60 * intensity))
				if layer >= 2:
					draw_dashed_line(base, top, accent, 1.0, 3.0)
		draw_polyline(path, Color(DUSK, 0.86 * intensity), 2.5)
		draw_polyline(path, accent, 1.25)
		if not _valid and p == _cursor:
			# Move the cross toward the far corner, clear of the hood.
			var mark := base
			if near_hero:
				mark.x += 19 if base.x > _hero.x else -19
			for v: Vector2 in [Vector2(3,3), Vector2(-3,3)]:
				draw_line(mark - v, mark + v, Color(DUSK, intensity), 2.5)
				draw_line(mark - v, mark + v, accent, 1.35)
