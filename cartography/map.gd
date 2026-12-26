extends Control
## The chart is read-only. Pin and travel are requests, handled by the session owner.
signal closed
signal travel(id: String)
signal pinned(id: String)

const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Puzzle = preload("res://world/puzzles.gd")
const Legend = preload("res://cartography/legend.gd")
const Display = preload("res://fonts/Cinzel.ttf")
const Chart = preload("res://cartography/chart.gd")
const Ink = preload("res://cartography/ink.gd")
const Scenery = preload("res://art/frames.gd")
const LANDMARKS := preload("res://art/country.png")
const REGIONS := ["Haven", "Rotwood", "Ashlands", "Drowned Depths", "Bone Wastes", "Void", "EDILAS"]
const HINT := Color("b0c9cc")
const FILTERS := ["All", "Towns", "Hearth", "Passages", "People", "Relics"]
const PAN_KEYS := {KEY_LEFT:Vector2.LEFT, KEY_UP:Vector2.UP, KEY_RIGHT:Vector2.RIGHT, KEY_DOWN:Vector2.DOWN,
	KEY_A:Vector2.LEFT, KEY_W:Vector2.UP, KEY_D:Vector2.RIGHT, KEY_S:Vector2.DOWN}

var _chart := Chart.new()
var _state: State
var _north_up := false
var _objective: String
var _target: String
var _font_scale := 1.0
var _sites: Array[Dictionary] = []
var _choices: Array[Dictionary] = []
var _selected: Dictionary = {}
var _filter := 0
var _camera := Vector2.ZERO
var _bounds := Rect2()
var _scale := 1.0
var _board := Rect2()
var _transform := Transform2D.IDENTITY
var _hover := ""
var _confirm := false
var _drag := false
var _press := Vector2.ZERO
var _dragged := false
var _stick := Vector2.ZERO
var _stick_scroll := 0.0
var _pressing: Dictionary = {}
var _title_rect := Rect2()
var _background: Control
var _toolbar: HBoxContainer
var _side: ScrollContainer
var _columns: VBoxContainer
var _filter_btn: Button
var _close_btn: Button
var _screen_name := ""
var _shell_scale := 0.0
var _sidebar_key: Array = []
var _help_open := false
var _help_label: Label
var _input_mode := "touch" if OS.has_feature("mobile") else "keyboard"

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout)
	visibility_changed.connect(_visibility)
	set_process(false)

func _field() -> bool:
	return _state.mode in ["field", "shadow_field"]

func _visited() -> Dictionary:
	if _state.mode == "shadow_field":
		var beyond: Dictionary = _state.flags.get("beyond", {})
		var shadow: Dictionary = beyond.get("shadow_world", {})
		return shadow.get("visited", {})
	return _state.visited

func open_map(s: State, world: RefCounted, target_id: String, objective: String, scale_factor: float, use_3d: bool = false) -> void:
	_state = s
	_north_up = use_3d
	_objective = "Explore the Shadow World and find your way back." if s.mode == "shadow_field" else objective
	_target = "" if s.mode == "shadow_field" else ("dungeon0" if target_id == "strata" else target_id)
	_font_scale = clampf(scale_factor, 1.0, 2.0)
	_filter = 0
	_help_open = false
	_hover = ""
	_confirm = false
	_drag = false
	_stick = Vector2.ZERO
	_stick_scroll = 0.0
	_pressing.clear()
	_selected = {}
	_camera = s.pos
	_scale = 1.0
	_screen_name = "Shadow World" if s.mode == "shadow_field" else REGIONS[clampi(s.region, 0, 6)]
	if not _field():
		_screen_name = s.place.capitalize()
		for site: Dictionary in (world as World).sites():
			if site.id == s.place:
				_screen_name = site.name
				break
		if s.mode == "dungeon":
			if s.place == "strata":
				_screen_name = World.strata_name(s.floor_no)
			_screen_name += "  ·  F%d" % s.floor_no
			if (world as World).lookup(_target).is_empty():
				_target = "stairs" if Puzzle.new().solved(s) else "shrine"
		elif s.place == "tavern" and _target == "tavern":
			_target = "bar"
	_chart.survey(s, world as World)
	_populate(world as World)
	_shell()
	_layout()
	_recenter()
	_set_filter(0)
	show()
	set_process(true)
	queue_redraw()

func _populate(world: World) -> void:
	_sites.clear()
	_bounds = Rect2(_state.pos, Vector2.ZERO)
	for cell: Vector2i in _chart.chunks:
		_bounds = _bounds.expand(Vector2(cell * Chart.CHUNK))
		_bounds = _bounds.expand(Vector2((cell + Vector2i.ONE) * Chart.CHUNK))
	for a: Dictionary in world.anchors:
		if _state.mode == "field":
			if a.region > _state.unlocked:
				continue
			var rumor: bool = a.id in [_target, _pin(), "home", "town0", "tavern"] or a.kind == "town"
			if not rumor and not bool(_state.visited.get(a.id, false)) and _chart.strength_at(a.p) < 0.54:
				continue
		elif _state.mode == "shadow_field":
			if not bool(_visited().get(a.id, false)) and _chart.strength_at(a.p) < 0.54:
				continue
		_sites.append(a)
		_bounds = _bounds.expand(Vector2(a.p))
	if _state.mode == "field":
		for key: Variant in _state.visited:
			if not (key is String or key is StringName) or not String(key).begins_with("wild:"):continue
			var site := world.lookup(key)
			if site.is_empty():continue
			_sites.append(site)
			_bounds = _bounds.expand(Vector2(site.p))
		for p: Vector2i in _state.blocks:
			if "flag" in _state.blocks[p]:
				_sites.append({"id":"claim:%s" % str(p), "kind":"flag", "name":"Your settlement", "p":p})
				_bounds = _bounds.expand(Vector2(p))
	_sites.sort_custom(_nearer)
	_bounds = _bounds.grow(4)

func _nearer(a: Dictionary, b: Dictionary) -> bool:
	return _state.pos.distance_squared_to(Vector2(a.p)) < _state.pos.distance_squared_to(Vector2(b.p))

func _pin() -> String:
	return _state.flags.get("pin", "") if _state.mode == "field" else ""

func _set_filter(index: int) -> void:
	_filter = posmod(index, FILTERS.size())
	_filter_btn.text = FILTERS[_filter] + "   ›"
	_choices.clear()
	for a: Dictionary in _sites:
		if _filter == 0 or Ink.family(a.kind) == FILTERS[_filter]:
			_choices.append(a)
	var pick: Dictionary = {} if _choices.is_empty() else _choices.front()
	for id: String in [_selected.get("id", ""), _pin(), _target]:
		var match_found := false
		for a: Dictionary in _choices:
			if a.id == id:
				pick = a
				match_found = true
				break
		if match_found:
			break
	_select(pick, _filter != 0)

func _select(site: Dictionary, focus: bool) -> void:
	_selected = site
	_hover = ""
	if focus and not site.is_empty():
		_camera = Vector2(site.p)
	_confirm = false
	_sidebar()
	queue_redraw()

func _step_site(direction: int) -> void:
	if _choices.is_empty():
		return
	_select(_choices[posmod(_choices.find(_selected) + direction, _choices.size())], true)

func _font(base: int) -> int:
	return roundi(base * _font_scale)

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

func _button(parent: Control, label: String, callback: Callable, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	if parent == _columns:
		button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(46, 44)
	button.add_theme_font_size_override("font_size", _font(16))
	button.add_theme_color_override("font_color", Chart.GOLD if accent else Ink.PALE)
	button.add_theme_stylebox_override("normal", _style(Color("263443") if accent else Ink.SEA, Color("a58b62") if accent else Color("405964")))
	button.add_theme_stylebox_override("hover", _style(Color("265268"), Chart.GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color("407988"), Ink.PALE))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _text(line: String, base: int = 16, color: Color = Ink.PALE) -> Label:
	var label := Label.new()
	label.text = line
	if base >= 24:
		label.add_theme_font_override("font", Display)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", _font(base))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_columns.add_child(label)
	return label

func _divider() -> void:
	var rule := ColorRect.new()
	rule.color = Color("36505a")
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_columns.add_child(rule)

func _clear_boxes(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _shell() -> void:
	if _shell_scale == _font_scale and is_instance_valid(_toolbar):
		return
	_shell_scale = _font_scale
	_sidebar_key = []
	_clear_boxes(self)
	_background = Control.new()
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.show_behind_parent = true
	_background.draw.connect(_draw_chart_paper)
	add_child(_background)
	_toolbar = HBoxContainer.new()
	_toolbar.add_theme_constant_override("separation", 6)
	add_child(_toolbar)
	_button(_toolbar, "−", _zoom.bind(0.8))
	_button(_toolbar, "+", _zoom.bind(1.25))
	_button(_toolbar, "Center", _recenter)
	_button(_toolbar, "Find", _focus_site)
	_filter_btn = _button(_toolbar, "All   ›", _next_filter)
	_button(_toolbar, "‹", _step_site.bind(-1))
	_button(_toolbar, "›", _step_site.bind(1))
	_side = ScrollContainer.new()
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_side)
	_columns = VBoxContainer.new()
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override("separation", 11)
	_side.add_child(_columns)
	_close_btn = _button(self, "Close map", _close)

func _focus_site() -> void:
	if not _selected.is_empty():
		_camera = Vector2(_selected.p)
		queue_redraw()

func _layout() -> void:
	if not _state or not _toolbar or size.x < 1 or size.y < 1:
		return
	var width := minf(376 + 125 * (_font_scale - 1), size.x * 0.44)
	_board = Rect2(Vector2.ZERO, Vector2(size.x - width, size.y))
	_background.size = _board.size
	_background.queue_redraw()
	var heading_width := minf(_board.size.x - 116, Display.get_string_size(_screen_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _font(25)).x + 48)
	var height := Display.get_multiline_string_size(_screen_name,HORIZONTAL_ALIGNMENT_LEFT,heading_width-42,_font(25)).y + 18
	_title_rect = Rect2(0, 0, heading_width, height)
	var row := maxf(48, _font(22) + 18)
	_toolbar.position = Vector2(19, size.y - row - 15)
	_toolbar.size = Vector2(0, row)
	_close_btn.position = Vector2(_board.end.x + 21, size.y - row - 15)
	_close_btn.size = Vector2(width - 42, row)
	_side.position = Vector2(_board.end.x + 21, 21)
	_side.size = Vector2(width - 37, size.y - row - 53)
	queue_redraw()

func _sidebar() -> void:
	_side.scroll_vertical = 0
	var key: Array = [_state.get_instance_id(), _state.mode, _state.place, _state.floor_no,
		_state.pos, _state.day, _state.minute, _state.weather, _visited().hash(),
		_state.battle.get("aggro", false), _filter, _confirm, _objective, _target,
		_pin(), _selected.get("id", ""), _choices.hash(), _input_mode, _help_open, _north_up]
	if key == _sidebar_key:
		return
	_sidebar_key = key
	_clear_boxes(_columns)
	_help_label = null
	if not _selected.is_empty():
		var a := _selected
		var chosen := "   /   PINNED" if a.id == _pin() else ("   /   OBJECTIVE" if a.id == _target else "")
		_text("%s   %02d / %02d%s" % [FILTERS[_filter].to_upper(), _choices.find(a) + 1, _choices.size(), chosen], 14, Chart.GOLD)
		_text(a.name, 25)
		var distance := ceili(_state.pos.distance_to(Vector2(a.p)))
		var condition := _status(a)
		_text("%s   ·   %d m   ·   %s" % [condition, distance, _bearing(Vector2(a.p) - _state.pos)], 16, HINT)
		if _state.mode == "field" and a.kind != "flag":
			var label := "Clear pin" if _pin() == a.id else "Pin destination"
			_button(_columns, label, _request_pin, true)
		if _state.mode == "field" and a.kind == "town":
			if _can_travel():
				_button(_columns, "Confirm travel" if _confirm else "Travel   ·   30 min", _request_travel)
			else:
				_text("Leave combat to travel." if _state.battle.get("aggro", false) else "Visit this town on foot to open fast travel.", 16, HINT)
	else:
		_text("No sites in this group yet.")
	_divider()
	_text("THE PILGRIMAGE", 14, Chart.GOLD)
	_text(_objective if _objective != "" else "The road is yours to choose.")
	_text("Day %d   ·   %02d:%02d   ·   %s" % [_state.day, floori(_state.minute / 60.0), _state.minute % 60, _state.weather.capitalize()], 16, HINT)
	_divider()
	_text("MAP KEY", 14, Chart.GOLD)
	_legend()
	_text("White arrow: you   ·   Gold: objective", 16, HINT)
	var help := _button(_columns, "Hide map help  ▾" if _help_open else "Map help  ▸", _toggle_help)
	help.name = "MapHelp"
	if _help_open:
		_help_label = _text(_help_text(), 16, HINT)
	_divider()
	_text("PLACES", 14, Chart.GOLD)
	for a: Dictionary in _choices:
		var btn := _button(_columns, a.name, _select.bind(a, true), a == _selected)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_color_override("font_color", Ink.color(a.kind))

func _toggle_help() -> void:
	_help_open = not _help_open
	_sidebar()
	if _help_open:
		_reveal_help.call_deferred()

func _reveal_help() -> void:
	# Containers calculate their new height on the following frame.
	await get_tree().process_frame
	if _help_open and is_instance_valid(_help_label) and is_instance_valid(_side) and visible:
		var top := _help_label.global_position.y - _columns.global_position.y
		_side.scroll_vertical = maxi(0, roundi(top))

func _set_input_mode(mode: String) -> void:
	if mode == _input_mode or mode not in ["touch", "keyboard", "gamepad"]:
		return
	_input_mode = mode
	if is_instance_valid(_help_label) and _state != null:
		_help_label.text = _help_text()

func _help_text() -> String:
	var guide := "White arrow: you. Gold marks the objective."
	if _state.mode == "field":
		guide += " Roads are ochre and dotted rings mark rumors."
	elif _state.mode == "shadow_field":
		guide += " The chart records the ground and sites discovered here."
	elif _state.mode == "dungeon":
		guide += " Ochre paths connect chambers. Solve the shrine to unlock the stairs."
	else:
		guide += " The arrow in a ring marks the exit."
	if _input_mode == "touch":
		guide += "\n\nDrag the map to pan. Tap a marker or a place in the list to select it. Use + and − to zoom, Center to return to your position, Find to center the selection, and the filter button to change groups. Swipe the list to scroll."
		if _state.mode == "field":
			guide += " Tap Pin destination to pin a site. Tap Travel twice to confirm an eligible town."
	elif _input_mode == "gamepad":
		guide += "\n\nSticks pan and scroll. Bumpers cycle sites, triggers zoom. Y filters, L3 centers, R3 finds, B closes, and Start toggles map help."
		if _state.mode == "field":
			guide += " A pins a site. X travels; press again to confirm."
	else:
		guide += "\n\nDrag or use arrows to pan. Mouse wheel or + / − zooms. C centers on you, Z on your selection. F filters, Tab cycles sites, H toggles map help, and Page Up and Page Down scroll."
		if _state.mode == "field":
			guide += " Enter pins a site. T travels; press again to confirm."
	return guide

func _legend() -> void:
	var grid := GridContainer.new()
	grid.columns = 2 if _font_scale <= 1.5 else 1
	_columns.add_child(grid)
	var samples := ["town", "room", "dungeon", "npc", "shrine"]
	if _state.mode == "dungeon":
		samples = ["shrine", "treasure", "stairs", "exit"]
		if _state.place == "strata":
			samples.append("ledger")
	elif _state.mode == "room":
		samples = ["npc", "workbench", "exit"]
	elif _state.mode == "shadow_field":
		samples = ["treasure", "exit"]
	for kind: String in samples:
		var family := Ink.family(kind)
		var index := FILTERS.find(family)
		var key := Legend.new()
		key.mouse_filter = Control.MOUSE_FILTER_PASS
		if _state.mode in ["dungeon", "shadow_field"]:
			var title: String = {"shrine":"Shrine", "treasure":"Cache", "stairs":"Stairs", "exit":"Exit", "ledger":"Ledger"}[kind]
			key.setup(kind, title, _font(16), _selected.get("id", "") == kind)
			key.pressed.connect(_focus_key.bind(kind))
		else:
			key.setup(kind, family, _font(16), index == _filter)
			key.pressed.connect(_set_filter.bind(0 if index == _filter else index))
		grid.add_child(key)

func _focus_key(kind: String) -> void:
	if _filter != 0:
		_set_filter(0)
	for site: Dictionary in _choices:
		if site.kind == kind:
			_select(site, true)
			break

func _status(site: Dictionary) -> String:
	if _state.mode == "shadow_field":
		return "Visited" if bool(_visited().get(site.id, false)) else "In sight"
	if _state.mode != "field":
		return "On this floor"
	if site.kind == "flag":
		return "Founded"
	if bool(_state.visited.get(site.id, false)):
		return "Visited"
	if _chart.strength_at(site.p) < 0.54:
		return "Rumor"
	return "In sight"

func _bearing(direction: Vector2) -> String:
	if direction.length() < 0.7:
		return "Here"
	var angle := _basis().basis_xform(direction).angle()
	var index := posmod(roundi(angle * 8.0 / TAU), 8)
	return ["E", "SE", "S", "SW", "W", "NW", "N", "NE"][index]

func _basis() -> Transform2D:
	if _field():
		# Match the fixed compass and the rotating relief map's world north.
		# The square keeps the same area per metre as the original diamond.
		if _north_up:
			return Transform2D.IDENTITY.scaled(Vector2.ONE * (34.0 * _scale))
		return Transform2D(Vector2(34,17) * _scale, Vector2(-34,17) * _scale, Vector2.ZERO)
	return Transform2D(Vector2(24,0) * _scale, Vector2(0,24) * _scale, Vector2.ZERO)

func _matrix() -> Transform2D:
	var t := _basis()
	t.origin = _board.get_center() - t.basis_xform(_camera)
	return t

func _pan(screen_delta: Vector2) -> void:
	_camera = _bounds_clamp(_camera + _basis().affine_inverse().basis_xform(screen_delta))
	_hover = ""
	queue_redraw()

func _bounds_clamp(p: Vector2) -> Vector2:
	return p.clamp(_bounds.position, _bounds.end)

func _zoom(factor: float, around: Vector2 = Vector2.INF) -> void:
	if not around.is_finite():
		around = _board.get_center()
	var before := _matrix().affine_inverse() * around
	_scale = clampf(_scale * factor, 0.065 if _field() else 0.42, 3.0)
	var after := _matrix().affine_inverse() * around
	_camera = _bounds_clamp(_camera + before - after)
	queue_redraw()

func _recenter() -> void:
	_camera = _state.pos
	_scale = 1.0
	if not _field():
		_camera = Vector2.ZERO
		var cells := Vector2(18, 14) if _state.mode == "room" else Vector2(34, 26)
		if _state.mode == "room" and not _chart.coverage.is_empty():
			# Fit the terrain already surveyed, including shorelines and
			# platforms which continue beyond the old room boundaries.
			var extent := Rect2(Vector2.ZERO,Vector2.ZERO)
			for p: Vector2i in _chart.coverage:
				extent = extent.expand(Vector2(p))
			cells = cells.max(extent.size+Vector2(2,2))
			_camera = extent.get_center()
		elif _state.place == "strata":
			cells = Vector2(38, 32)
		_scale = minf((_board.size.x - 80) / cells.x, (_board.size.y - 180) / cells.y) / 24.0
	queue_redraw()

func _next_filter() -> void:
	for i: int in range(1, FILTERS.size() + 1):
		var index := (_filter + i) % FILTERS.size()
		if index == 0 or _sites.any(func(a: Dictionary) -> bool: return Ink.family(a.kind) == FILTERS[index]):
			_set_filter(index)
			return

func _can_travel() -> bool:
	return (_state.mode == "field" and _selected.get("kind", "") == "town"
		and _state.visited.get(_selected.id, false) and _selected.region <= _state.unlocked
		and not _state.battle.get("aggro", false))

func _visibility() -> void:
	if visible:
		return
	set_process(false)
	_chart.detach()
	_state = null
	_selected = {}
	_sites.clear()
	_choices.clear()

func _close() -> void:
	hide()
	closed.emit()

func _request_pin() -> void:
	if _selected.is_empty() or _selected.kind == "flag" or _state.mode != "field":
		return
	var id: String = "" if _pin() == _selected.id else _selected.id
	hide()
	pinned.emit(id)

func _request_travel() -> void:
	if not _can_travel():
		return
	if _confirm:
		var id: String = _selected.id
		hide()
		travel.emit(id)
	else:
		_confirm = true
		_sidebar()

func _draw_chart_paper() -> void:
	if _board.size.x >= 1 and _board.size.y >= 1:
		Ink.background(_background, _board)

# A selected site can share the pilgrim’s tile. Keep both silhouettes
# readable and attach the displaced symbol to its true position.
func _symbol(site: Dictionary, matrix: Transform2D) -> Vector2:
	var p := matrix * Vector2(site.p)
	if site != _selected and site.id not in [_target, _pin()]:
		return p
	var hero := matrix * _state.pos
	var delta := p - hero
	if delta.length_squared() >= 42.0 * 42.0:
		return p
	var direction := delta.normalized() if delta.length_squared() > 1.0 else Vector2.UP
	var shifted := hero + direction * 44.0
	return shifted if _inside(shifted) else p

func _landmark(site: Dictionary, point: Vector2) -> void:
	if _state.mode != "field" or site.get("region",-1) != 0 or _scale < 0.65 or _status(site) == "Rumor":
		return
	var key: String = site.id
	if site.kind in ["town","dungeon","gate","ruin"]:
		key = site.kind + ":0"
	elif key not in ["home","tavern","shop","well","campfire","workbench","furnace","altar"]:
		return
	var frames: Array = Scenery.SPRITES.get(key,[])
	if frames.is_empty(): return
	var frame: Array = frames[0]
	var extent := Vector2(frame[2],frame[3])
	var icon_size := (extent*32.0/maxf(extent.x,extent.y)).round()
	draw_texture_rect_region(LANDMARKS,Rect2((point-icon_size*0.5).round(),icon_size),Rect2(frame[0],frame[1],extent.x,extent.y))

func _draw() -> void:
	if _state == null or _board.size.x < 1.0 or _board.size.y < 1.0:
		return
	_transform = _matrix()
	_chart.paint(self, _transform, _board)
	var player := _transform * _state.pos
	var priority: Array[Dictionary] = []
	var placed: Array[Vector2] = []
	var chosen_label: Dictionary = {}
	for a: Dictionary in _choices:
		if a == _selected or a.id in [_hover, _target, _pin()]:
			priority.append(a)
	for a: Dictionary in priority:
		placed.append(_symbol(a, _transform))
	placed.append(player)
	for a: Dictionary in _choices:
		if a in priority:
			continue
		var pixel := _transform * Vector2(a.p)
		if not _inside(pixel):
			continue
		var crowded := false
		for p: Vector2 in placed:
			if pixel.distance_squared_to(p) < 27.0 * 27.0:
				crowded = true
				break
		if crowded:
			draw_circle(pixel, 3, Ink.color(a.kind))
			continue
		placed.append(pixel)
		Ink.marker(self, pixel, a.kind, 13, false, false, false, _status(a) == "Rumor")
		_landmark(a,pixel)
	for a: Dictionary in priority:
		var p := _symbol(a, _transform)
		if _inside(p):
			var actual := _transform * Vector2(a.p)
			if actual != p:
				draw_line(actual, p, Chart.INK, 4.0, true)
				draw_line(actual, p, Chart.GOLD, 1.5, true)
			Ink.marker(self, p, a.kind, 15, a == _selected, a.id == _target, a.id == _pin(), _status(a) == "Rumor")
			_landmark(a,p)
			if a.id == _hover or (_hover == "" and a == _selected):
				chosen_label = a
		elif a == _selected:
			_edge_arrow(p, Chart.GOLD)
	if _inside(player):
		Ink.pilgrim(self, player, _transform.basis_xform(_state.facing))
	else:
		_edge_arrow(player, Color.WHITE)
	if not chosen_label.is_empty():
		var p := _symbol(chosen_label, _transform)
		_tag(chosen_label.name, p)
	var compass_radius := 32.0
	var compass_center := Vector2(_board.end.x - 60, 76)
	Ink.compass(self, compass_center, compass_radius)
	_line("N", compass_center - Vector2(11, compass_radius + 9), 14, Chart.GOLD, 22, HORIZONTAL_ALIGNMENT_CENTER)
	var title_size := _font(25)
	draw_rect(_title_rect, Color("0b1928eb"))
	draw_line(_title_rect.end, Vector2(0,_title_rect.end.y), Color("94774a"))
	draw_multiline_string(Display, Vector2(21, Display.get_ascent(title_size) + 9), _screen_name, HORIZONTAL_ALIGNMENT_LEFT, _title_rect.size.x - 42, title_size, -1, Chart.GOLD)
	# Repaint a full strip beneath the controls. No clickable marks in the strip.
	draw_rect(Rect2(0, _toolbar.position.y - 9, _board.end.x, size.y - _toolbar.position.y + 9), Color("0b1928ed"))
	draw_rect(Rect2(_board.end.x, 0, size.x - _board.end.x, size.y), Color("0d1e2f"))
	draw_line(Vector2(_board.end.x, 0), _board.end, Color("94774a"), 2.0)

func _tag(title: String, pixel: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var fs := _font(16)
	var width := minf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24, _board.size.x - 28)
	var height := font.get_height(fs) + 12
	var y := pixel.y - height - 27
	var above := Rect2(pixel.x - width/2, y, width, height)
	var arrow := _transform * _state.pos
	if y < 8 or _title_rect.grow(8).intersects(above) or above.grow(22).has_point(arrow):
		y = pixel.y + 27
	if y + height >= _toolbar.position.y - 10:
		return
	var x := clampf(pixel.x - width / 2, 12, _board.end.x - width - 12)
	var rect := Rect2(x, y, width, height)
	draw_rect(rect, Chart.INK)
	draw_rect(rect, Color("957646"), false, 1.0)
	_line(title, rect.position + Vector2(12, 6 + font.get_ascent(fs)), 16, Ink.PALE, width - 22)

func _line(title: String, p: Vector2, base: int, tint: Color, width: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, p, title, align, width, _font(base), tint)

func _edge_arrow(destination: Vector2, color: Color) -> void:
	var ray := (destination - _board.get_center()).normalized()
	var edge := _board.grow_individual(-18, -110, -18, -90)
	var ratio := minf((edge.size.x / 2) / maxf(absf(ray.x), 0.001), (edge.size.y / 2) / maxf(absf(ray.y), 0.001))
	var at := edge.get_center() + ray * ratio
	draw_circle(at, 14, Chart.INK)
	draw_colored_polygon(PackedVector2Array([at + ray * 11, at - ray * 6 + ray.orthogonal() * 7, at - ray * 6 - ray.orthogonal() * 7]), color)

func _inside(p: Vector2) -> bool:
	if _title_rect.grow(15).has_point(p):
		return false
	if p.x > _board.end.x - 108 and p.y < 124:
		return false
	return _board.grow(-15).has_point(p) and p.y < _toolbar.position.y - 24

func _hit(position_local: Vector2) -> Dictionary:
	if not _board.has_point(position_local) or position_local.y >= _toolbar.position.y - 9:
		return {}
	var closest := 22.0
	var result: Dictionary = {}
	var xform := _matrix()
	for a: Dictionary in _choices:
		var p := _symbol(a, xform)
		if not _inside(p):
			continue
		var distance := minf(position_local.distance_to(p), position_local.distance_to(xform * Vector2(a.p)))
		if distance < closest:
			result = a
			closest = distance
	return result

func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _state:
		return
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_RIGHT and m.pressed:
			accept_event()
			_close()
			return
		if m.button_index == MOUSE_BUTTON_LEFT and not m.pressed and _drag:
			_drag = false
			var site := _hit(m.position)
			if not _dragged and not site.is_empty():
				_select(site, false)
			accept_event()
			return
		if not m.pressed or not _board.has_point(m.position):
			return
		match m.button_index:
			MOUSE_BUTTON_WHEEL_UP: _zoom(1.25, m.position)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(0.8, m.position)
			MOUSE_BUTTON_LEFT:
				_drag = true
				_press = m.position
				_dragged = false
		accept_event()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _drag and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_dragged = _dragged or motion.position.distance_to(_press) > 5
			if _dragged:
				_pan(-motion.relative)
		else:
			var mark: String = _hit(motion.position).get("id", "")
			if mark != _hover:
				_hover = mark
				mouse_default_cursor_shape = CURSOR_ARROW if _hover == "" else CURSOR_POINTING_HAND
				queue_redraw()
		accept_event()
	elif event is InputEventMagnifyGesture:
		_zoom(event.factor, event.position)
		accept_event()
	elif event is InputEventPanGesture:
		_pan(event.delta * 12)
		accept_event()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _state == null:
		return
	if event is InputEventScreenTouch:
		_set_input_mode("touch")
	elif event is InputEventMouseButton and event.device >= 0:
		_set_input_mode("keyboard")
	if event is InputEventKey:
		_set_input_mode("keyboard")
		var key := event as InputEventKey
		get_viewport().set_input_as_handled()
		var code := key.keycode if key.keycode != 0 else key.physical_keycode
		if key.pressed and not key.echo and InputMap.has_action("ed_map") and key.is_action("ed_map"):
			_close()
			return
		if code in PAN_KEYS:
			_hold(code, PAN_KEYS[code], key.pressed)
		elif key.pressed and not key.echo:
			match code:
				KEY_ESCAPE: _close()
				KEY_M:
					if not InputMap.has_action("ed_map"):
						_close()
				KEY_TAB: _step_site(-1 if key.shift_pressed else 1)
				KEY_ENTER, KEY_KP_ENTER: _request_pin()
				KEY_T: _request_travel()
				KEY_F: _next_filter()
				KEY_H: _toggle_help()
				KEY_C, KEY_HOME: _recenter()
				KEY_Z: _focus_site()
				KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: _zoom(1.25)
				KEY_MINUS, KEY_KP_SUBTRACT: _zoom(0.8)
				KEY_PAGEUP: _side.scroll_vertical -= int(_side.size.y * 0.8)
				KEY_PAGEDOWN: _side.scroll_vertical += int(_side.size.y * 0.8)
	elif event is InputEventJoypadButton:
		_set_input_mode("gamepad")
		var pad := event as InputEventJoypadButton
		get_viewport().set_input_as_handled()
		match pad.button_index:
			JOY_BUTTON_DPAD_LEFT: _hold(-1, Vector2.LEFT, pad.pressed)
			JOY_BUTTON_DPAD_RIGHT: _hold(-2, Vector2.RIGHT, pad.pressed)
			JOY_BUTTON_DPAD_UP: _hold(-3, Vector2.UP, pad.pressed)
			JOY_BUTTON_DPAD_DOWN: _hold(-4, Vector2.DOWN, pad.pressed)
		if pad.pressed:
			match pad.button_index:
				JOY_BUTTON_B, JOY_BUTTON_BACK: _close()
				JOY_BUTTON_A: _request_pin()
				JOY_BUTTON_X: _request_travel()
				JOY_BUTTON_Y: _next_filter()
				JOY_BUTTON_START: _toggle_help()
				JOY_BUTTON_LEFT_SHOULDER: _step_site(-1)
				JOY_BUTTON_RIGHT_SHOULDER: _step_site(1)
				JOY_BUTTON_LEFT_STICK: _recenter()
				JOY_BUTTON_RIGHT_STICK: _focus_site()
	elif event is InputEventJoypadMotion:
		_set_input_mode("gamepad")
		get_viewport().set_input_as_handled()
		var joy := event as InputEventJoypadMotion
		var pressure := joy.axis_value if absf(joy.axis_value) >= 0.23 else 0.0
		match joy.axis:
			JOY_AXIS_LEFT_X: _stick.x = pressure
			JOY_AXIS_LEFT_Y: _stick.y = pressure
			JOY_AXIS_RIGHT_Y: _stick_scroll = pressure
			JOY_AXIS_TRIGGER_RIGHT: _hold(-5, Vector2.ZERO, pressure >= 0.4)
			JOY_AXIS_TRIGGER_LEFT: _hold(-6, Vector2.ZERO, pressure >= 0.4)

func _hold(code: int, direction: Vector2, down: bool) -> void:
	if down:
		_pressing[code] = direction
	else:
		_pressing.erase(code)

func _process(delta: float) -> void:
	if not _state or not is_visible_in_tree():
		return
	if _chart.pending:
		queue_redraw()
	var movement := _stick
	for direction: Vector2 in _pressing.values():
		movement += direction
	if movement != Vector2.ZERO:
		_pan(movement.limit_length() * 475.0 * delta)
	if _stick_scroll != 0:
		_side.scroll_vertical += roundi(_stick_scroll * 560.0 * delta)
	if _pressing.has(-5) or _pressing.has(-6):
		_zoom(pow(2.8, delta if _pressing.has(-5) else -delta))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pressing.clear()
		_drag = false
		_stick = Vector2.ZERO
		_stick_scroll = 0.0
