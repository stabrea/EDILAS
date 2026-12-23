extends Control
## Landscape touch controls emit the same actions as keyboard and gamepad.
## No saved gameplay state depends on this overlay.
signal interaction_started
const ACTIONS: Array[String] = ["up","left","down","right","switch","imprint","next","guard","attack","heavy","interact","dodge","pause"]
const LABELS := {"up":"▲","left":"◀","down":"▼","right":"▶","switch":"Swap","imprint":"Mark","next":"Next","guard":"Guard","attack":"Strike","heavy":"Heavy","interact":"Use","dodge":"Roll","pause":"Pause"}
const PLACES := {"up":Vector2i(1,0),"left":Vector2i(0,1),"down":Vector2i(1,2),"right":Vector2i(2,1),"switch":Vector2i(0,0),"imprint":Vector2i(1,0),"next":Vector2i(2,0),"guard":Vector2i(0,1),"attack":Vector2i(1,1),"heavy":Vector2i(2,1),"interact":Vector2i(0,2),"dodge":Vector2i(2,2),"pause":Vector2i(1,2)}
var _rects: Dictionary = {}
var _touches: Dictionary = {}
var _movement: Dictionary = {}
var _second: Dictionary = {}
var _stick := Vector2.ZERO
var _reach := 0.0
const PAD = preload("res://ui/touch_art.gd")
var _art := PAD.new()
var _use_icon := "key"
var _enabled := false
var _high_contrast := false
var _build_mode := false
var _idle_seconds := 0.0
const FADE_AFTER := 3.0
var _mouse_blocks: Dictionary = {}
var _last_bounds := Rect2()
var _compact := false
var _page := 0
const DIRECTIONS := ["up","left","down","right"]
const COMPACT_PAGES := [["guard","attack","next","interact","pause","dodge","page"], ["switch","imprint","heavy","page"]]
const COMPACT_POS := {"guard":Vector2i(0,0),"attack":Vector2i(1,0),"next":Vector2i(2,0),"interact":Vector2i(0,1),"pause":Vector2i(1,1),"dodge":Vector2i(2,1),"page":Vector2i(1,2),"switch":Vector2i(0,0),"imprint":Vector2i(1,0),"heavy":Vector2i(2,0)}

func _ready() -> void:
	if not InputMap.has_action("ed_touch_undo"):
		InputMap.add_action("ed_touch_undo")
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in ACTIONS + ["page"]:
		var block := Control.new()
		block.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(block)
		_mouse_blocks[id] = block
	resized.connect(_relayout)
	_relayout()

func action_ids() -> Array[String]:
	return ACTIONS.duplicate()

func button_rect(id: String) -> Rect2:
	return _rects.get(id,Rect2())

static func safe_bounds(canvas_size: Vector2) -> Rect2:
	var bounds := Rect2(Vector2.ZERO,canvas_size)
	# A desktop window can cross display boundaries. Its clipped monitor
	# rectangle is not a phone cutout and must never shift the pad over play.
	if not OS.has_feature("mobile"):
		return bounds
	# Godot reports the unobstructed region in screen pixels. Map it to the
	# current canvas only when it gives a usable intersection with this window.
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var window := Vector2(DisplayServer.window_get_size())
	if safe.has_area() and window.x > 0 and window.y > 0:
		safe.position -= Vector2(DisplayServer.window_get_position())
		safe.position *= canvas_size / window
		safe.size *= canvas_size / window
		var clipped := bounds.intersection(safe)
		if clipped.size.x >= 320 and clipped.size.y >= 240:
			bounds = clipped
	return bounds

static func compact_window_for(window: Vector2) -> bool:
	return window.x > 0 and window.x <= 400

static func compact_window() -> bool:
	return OS.has_feature("mobile") and compact_window_for(Vector2(DisplayServer.window_get_size()))

func compact_mode() -> bool:
	return _compact

func visible_ids() -> Array:
	return DIRECTIONS + COMPACT_PAGES[_page] if _compact else ACTIONS.duplicate()

func _relayout() -> void:
	layout_for(safe_bounds(size),compact_window())

static func toolbar_side(bounds: Rect2) -> float:
	return clampf(bounds.size.y*0.18-8.0,50.0,108.0)

func _process(delta: float) -> void:
	if _enabled:
		_update_fade(delta)
		var bounds := safe_bounds(size)
		if bounds != _last_bounds or compact_window() != _compact:
			layout_for(bounds,compact_window())

func layout_for(bounds: Rect2, compact: bool = false) -> void:
	_last_bounds = bounds
	if compact != _compact:
		_clear_fingers()
		_page = 0
	_compact = compact
	if compact:
		_layout_compact(bounds)
		_frame_stick()
		return
	var reserve := toolbar_side(bounds) + 20.0
	var side := clampf(minf(bounds.size.x/7.5,(bounds.size.y-reserve)/3.3),40.0,108.0)
	var gap := maxf(5.0,side*0.10)
	var step := side + gap
	var bottom := bounds.end.y - reserve
	var left := Vector2(bounds.position.x + 18.0,bottom - step*2.0 - side)
	var right := Vector2(bounds.end.x - 18.0 - step*2.0 - side,left.y)
	_rects.clear()
	if _mouse_blocks.has("page"):
		_mouse_blocks.page.hide()
	for id: String in ACTIONS:
		if _mouse_blocks.has(id):
			_mouse_blocks[id].show()
		var origin := left if id in ["up","left","down","right"] else right
		_rects[id] = Rect2(origin + Vector2(PLACES[id])*step,Vector2(side,side))
		if _mouse_blocks.has(id):
			_mouse_blocks[id].position = _rects[id].position
			_mouse_blocks[id].size = _rects[id].size
	_frame_stick()
	queue_redraw()

func _frame_stick() -> void:
	_stick = (button_rect("left").get_center()+button_rect("right").get_center())*0.5
	_reach = button_rect("right").get_center().x-_stick.x

func _clear_fingers() -> void:
	var held := _touches.values() + _second.values()
	_touches.clear()
	_second.clear()
	_movement.clear()
	for id: String in held:
		_release(id)

func _held(id: String) -> bool:
	return _touches.values().has(id) or _second.values().has(id)

func _steer(finger: int, point: Vector2) -> void:
	var offset := point-_stick
	var axes: Array[String] = []
	if offset.length() > 0.26*_reach:
		# Eight sectors, with a small neutral hub. Moving beyond the ring
		# keeps steering and cannot turn an overshoot into an attack.
		if absf(offset.x) > absf(offset.y)*0.414214:
			axes.append("right" if offset.x>0.0 else "left")
		if absf(offset.y) > absf(offset.x)*0.414214:
			axes.append("down" if offset.y>0.0 else "up")
	var prior: Array = [_touches.get(finger,""),_second.get(finger,"")]
	var first := axes[0] if not axes.is_empty() else ""
	var extra := axes[1] if axes.size()==2 else ""
	if _touches.has(finger) and prior==[first,extra]:
		return
	for id: String in axes:
		if not _held(id):
			_emit_action(id,true)
	_touches[finger] = first
	_second[finger] = extra
	for id: String in prior:
		_release(id)
	queue_redraw()

func _layout_compact(bounds: Rect2) -> void:
	var gap := 8.0
	var margin := 16.0
	var side := maxf(1.0,minf(192.0,minf((bounds.size.x-2.0*margin-4.0*gap)/6.0,(bounds.size.y-32.0-2.0*gap)/3.0)))
	var step := side + gap
	var grid := side * 3.0 + gap * 2.0
	var y := bounds.end.y - 32.0 - grid
	var left := Vector2(bounds.position.x+margin,y)
	var right := Vector2(bounds.end.x-margin-grid,y)
	_rects.clear()
	var visible := visible_ids()
	for id: String in ACTIONS + ["page"]:
		if _mouse_blocks.has(id):
			_mouse_blocks[id].visible = id in visible
		if id not in visible:
			continue
		var origin := left if id in DIRECTIONS else right
		var cell: Vector2i = PLACES[id] if id in DIRECTIONS else COMPACT_POS[id]
		_rects[id] = Rect2(origin + Vector2(cell)*step,Vector2(side,side))
		if _mouse_blocks.has(id):
			_mouse_blocks[id].position = _rects[id].position
			_mouse_blocks[id].size = _rects[id].size
	queue_redraw()

func _next_page() -> void:
	# Clear any held actions that will disappear when changing pages.
	for finger: Variant in _touches.keys():
		if not _movement.has(finger) and _touches[finger] not in DIRECTIONS:
			var id: String = _touches[finger]
			_touches.erase(finger)
			_release(id)
	_page = 1 - _page
	layout_for(_last_bounds,true)

func set_build_mode(value: bool) -> void:
	if _build_mode == value:
		return
	# Release only the remapped control under its old action; movement and
	# other held fingers remain active across the mode change.
	for finger: Variant in _touches.keys():
		if _touches[finger] == "next":
			_touches.erase(finger)
			_release("next")
	_build_mode = value
	reveal_controls()
	queue_redraw()

func reveal_controls() -> void:
	var was_faded := _idle_seconds >= FADE_AFTER
	_idle_seconds = 0.0
	if was_faded:
		queue_redraw()

func _update_fade(delta: float) -> void:
	var was_faded := _idle_seconds >= FADE_AFTER
	_idle_seconds = minf(FADE_AFTER, _idle_seconds + maxf(0.0, delta))
	if not was_faded and _idle_seconds >= FADE_AFTER:
		queue_redraw()

func set_active(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	if value:
		reveal_controls()
	visible = value
	if not value:
		_clear_fingers()
	queue_redraw()

func _emit_action(id: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = "ed_touch_undo" if _build_mode and id == "next" else "ed_" + id
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)

func _release(id: String) -> void:
	# A second finger can hold the same button without the first release
	# cancelling it. The caller removes the current finger first.
	if id != "" and not _held(id):
		_emit_action(id,false)

func _at(p: Vector2) -> String:
	for id: String in visible_ids():
		if button_rect(id).has_point(p):
			return id
	return ""

func _input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed and not e.canceled:
			reveal_controls()
			var id := _at(e.position)
			if id in DIRECTIONS or (id=="" and _reach>0.0 and e.position.distance_to(_stick)<1.34*_reach):
				interaction_started.emit()
				_movement[e.index] = true
				_steer(e.index,e.position)
				get_viewport().set_input_as_handled()
				return
			if id != "":
				interaction_started.emit()
			if id == "page":
				_next_page()
				get_viewport().set_input_as_handled()
			elif id != "":
				var first := not _held(id)
				_touches[e.index] = id
				if first:
					_emit_action(id,true)
				get_viewport().set_input_as_handled()
		elif _touches.has(e.index):
			var id: String = _touches[e.index]
			var extra: String = _second.get(e.index,"")
			_second.erase(e.index)
			_movement.erase(e.index)
			_touches.erase(e.index)
			_release(id)
			_release(extra)
			get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if _movement.has(e.index):
			_steer(e.index,e.position)
			get_viewport().set_input_as_handled()
			return
		if _touches.has(e.index):
			var old: String = _touches[e.index]
			var next := _at(e.position)
			if next == "page":
				next = ""
			if old != next:
				_touches.erase(e.index)
				_release(old)
				var first := not _held(next)
				_touches[e.index] = next
				if next != "" and first:
					_emit_action(next,true)
			get_viewport().set_input_as_handled()
			queue_redraw()

func set_high_contrast(value: bool) -> void:
	_high_contrast = value
	queue_redraw()

func show_context(held: String, focus: String) -> void:
	var next := "key"
	match focus:
		"tree": next = "axe"
		"fish": next = "fish"
		"hearth","campfire": next = "campfire"
		"stove": next = "stew"
		"exit","shop","home","tavern": next = "door"
		"well": next = "waystone"
		"garden","plant": next = "garden_fork"
		"chest","treasure": next = "chest"
		"build": next = "build"
		"ore": next = "prospector_pick"
		"bush": next = "berry"
		"npc": next = "book"
	if _use_icon!=next or _art.weapon!=held:
		_use_icon = next
		_art.weapon = held
		_art.use_icon = next
		queue_redraw()

func visual_style(pressed: bool) -> Dictionary:
	# Independent from input hitboxes. High contrast is an explicit accessibility option.
	var faded := not _high_contrast and not pressed and _idle_seconds >= FADE_AFTER
	var fill := Color("#10262f20") if faded else Color("#10262f55")
	if _high_contrast:
		fill = Color("#10262fc9")
	if pressed:
		fill = Color("#254950e6")
	var outline := Color("#e7d2a4")
	var label := Color("#fff0ca")
	if faded:
		outline.a = 0.62
		label.a = 0.62
	return {"fill":fill, "outline":outline,
		"outline_width":3.5 if pressed else 1.5, "label":label}

func _draw() -> void:
	if not _enabled:
		return
	var move := Vector2(float(_held("right"))-float(_held("left")),float(_held("down"))-float(_held("up")))
	_art.stick(self,_stick,_reach,move,visual_style(false),_high_contrast)
	for id: String in visible_ids():
		if id in DIRECTIONS:
			continue
		var text: String = ("More" if _page == 0 else "Back") if id == "page" else ("Undo" if _build_mode and id == "next" else LABELS[id])
		var pressed := _held(id)
		_art.key(self,id,text,button_rect(id),visual_style(pressed),pressed,_compact,_high_contrast)
