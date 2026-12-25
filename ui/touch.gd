extends Control
## Landscape touch controls emit the same actions as keyboard and gamepad.
## No saved gameplay state depends on this overlay.
signal interaction_started
const ACTIONS: Array[String] = ["up","left","down","right","switch","imprint","next","guard","attack","heavy","interact","dodge","pause"]
const LABELS := {"up":"▲","left":"◀","down":"▼","right":"▶","switch":"Swap","imprint":"Mark","next":"Next","guard":"Guard","attack":"Strike","heavy":"Heavy","interact":"Use","dodge":"Roll","pause":"Pause"}
const DIRECTIONS := ["up","left","down","right"]
const FIELD := ["guard","attack","dodge","interact","pause","page"]
const EXTRA := ["switch","imprint","heavy"]
const ARENA := ["guard","attack","dodge","pause","switch","imprint","heavy"]
const BUILD := ["interact","next","imprint","pause"]
# Keep the right thumb's combat positions fixed. Heavy shares the optional
# Next slot on the second page, never a primary action's position.
const PLACES := {
	"up":Vector2i(1,0),"left":Vector2i(0,1),"down":Vector2i(1,2),"right":Vector2i(2,1),
	"switch":Vector2i(0,0),"imprint":Vector2i(1,0),"pause":Vector2i(2,0),
	"heavy":Vector2i(0,1),"next":Vector2i(0,1),"interact":Vector2i(1,1),"guard":Vector2i(2,1),
	"page":Vector2i(0,2),"attack":Vector2i(1,2),"dodge":Vector2i(2,2)
}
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
var _more := false
var _multiple_targets := false
var _arena_mode := false

func _ready() -> void:
	if not InputMap.has_action("ed_touch_undo"):
		InputMap.add_action("ed_touch_undo")
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The stick hub and diagonal sectors fall between the arrow buttons.
	# Block the matching pointer there too, while leaving terrain clickable.
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	if _build_mode:
		return DIRECTIONS + BUILD
	if _arena_mode:
		return DIRECTIONS + ARENA
	if _more:
		return DIRECTIONS + FIELD + EXTRA
	return DIRECTIONS + FIELD + (["next"] if _multiple_targets else [])

func _label(id: String) -> String:
	if id == "page":
		return "Back" if _more else "More"
	if id == "next" and _build_mode:
		return "Undo"
	return LABELS[id]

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
	if compact != _compact or bounds != _last_bounds:
		_clear_fingers()
		_more = false
	_last_bounds = bounds
	_compact = compact
	var gap := 8.0 if compact else minf(12.0,bounds.size.x*0.015)
	var margin := 16.0 if compact else 18.0
	var bottom := 32.0 if compact else margin
	var max_side := 192.0 if compact else 108.0
	var side := maxf(1.0,minf(max_side,minf((bounds.size.x-2.0*margin-5.0*gap)/6.0,(bounds.size.y-bottom-2.0*gap)/3.0)))
	var step := side + gap
	var grid := side * 3.0 + gap * 2.0
	var y := bounds.end.y - bottom - grid
	var left := Vector2(bounds.position.x+margin,y)
	var right := Vector2(bounds.end.x-margin-grid,y)
	_rects.clear()
	var shown := visible_ids()
	for id: String in ACTIONS + ["page"]:
		if _mouse_blocks.has(id):
			_mouse_blocks[id].visible = id in shown
		if id not in shown:
			continue
		var origin := left if id in DIRECTIONS else right
		_rects[id] = Rect2(origin + Vector2(PLACES[id])*step,Vector2(side,side))
		if _mouse_blocks.has(id):
			_mouse_blocks[id].position = _rects[id].position
			_mouse_blocks[id].size = _rects[id].size
			_mouse_blocks[id].accessibility_name = _label(id)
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

func _cancel_action(finger: int) -> void:
	# Keep ownership until lift. A slide across a different button cannot
	# become a press, including when the layout changes under a finger.
	var id: String = _touches[finger]
	_touches[finger] = ""
	_release(id)

func _refresh_actions() -> void:
	var shown := visible_ids()
	for finger: int in _touches.keys():
		if not _movement.has(finger) and _touches[finger] not in shown:
			_cancel_action(finger)
	layout_for(_last_bounds,_compact)

func _next_page() -> void:
	_more = not _more
	_refresh_actions()

func set_target_count(count: int) -> void:
	var multiple := count >= 2
	if multiple == _multiple_targets:
		return
	_multiple_targets = multiple
	if not _build_mode and not _arena_mode and not _more:
		_refresh_actions()

func set_arena_mode(value: bool) -> void:
	if _arena_mode == value:
		return
	_arena_mode = value
	_more = false
	_refresh_actions()

func set_build_mode(value: bool) -> void:
	if _build_mode == value:
		return
	# Release Next or Undo using its old binding, before remapping.
	for finger: int in _touches.keys():
		if _touches[finger] == "next":
			_cancel_action(finger)
	_build_mode = value
	_more = false
	reveal_controls()
	_refresh_actions()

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
		if _more:
			_next_page()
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

func _has_point(point: Vector2) -> bool:
	return _reach > 0.0 and point.distance_to(_stick) < 1.34*_reach

func owns_point(point: Vector2) -> bool:
	return _enabled and (_has_point(point) or _at(point) != "")

func _at(p: Vector2) -> String:
	for id: String in _rects:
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
			if id in DIRECTIONS or (id=="" and _has_point(e.position)):
				interaction_started.emit()
				_movement[e.index] = true
				_steer(e.index,e.position)
				get_viewport().set_input_as_handled()
				return
			if id != "":
				interaction_started.emit()
			if id == "page":
				_touches[e.index] = ""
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
			var id: String = _touches[e.index]
			if id != "" and not button_rect(id).has_point(e.position):
				_cancel_action(e.index)
				queue_redraw()
			get_viewport().set_input_as_handled()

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
	var fill := Color("#10262f16") if faded else Color("#10262f44")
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
		var text := _label(id)
		var pressed := _held(id)
		_art.key(self,id,text,button_rect(id),visual_style(pressed),pressed,_compact,_high_contrast)
