extends Control
## Controls for the guest's survey. Never inject input into the pilgrim's
## action map. Only the guest controller consumes these axes and taps.
const Radar = preload("res://multiplayer/link_radar.gd")
const Art = preload("res://ui/touch_art.gd")
const GOLD := Color("#ffda8c")
const MINT := Color("#88ede3")
const DARK := Color("#071823")
const CAST := 1
const MEND := 2
const STEER := 4
const MOUSE := -2

var radar := Radar.new()
var steer_box := Rect2()
var cast_box := Rect2()
var mend_box := Rect2()
var _touches: Dictionary[int,int] = {}
var _stick := Vector2.ZERO
var _taps := 0
var _active := false
var _ratio := 1.0
var _font_scale := 1.0
var _art := Art.new()
var _icons := preload("res://icons/icons.gd").new()
var _mend_wait := 0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	accessibility_name = "Lantern. Steer on the left. Cast and mend on the right."
	size_flags_vertical = SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	radar.custom_minimum_size = Vector2.ZERO
	add_child(radar)
	resized.connect(_place)
	visibility_changed.connect(release_all)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		release_all()

func configure(ratio: float, font_scale: float) -> void:
	_ratio = maxf(ratio,1)
	_font_scale = clampf(font_scale,1,2)
	custom_minimum_size.y = 112.0*_ratio
	_place()

func _place() -> void:
	release_all()
	if size.x<1 or size.y<1: return
	# Work in screen points, then restore the host canvas transform.
	# The control lanes stay outside the map even at narrow aspect ratios.
	var area := size/_ratio
	var stacked := (area.x<375 and area.y>=249) or (area.y>=area.x*0.86 and area.y>=300)
	var d := clampf(minf(area.x*0.228,area.y*0.40),66.0,198.0)
	var band := minf(area.y*0.43,201.0) if stacked else area.y
	if stacked:
		d = minf(d,band-6)
	else:
		d = minf(d,minf((area.x-180.0)*0.5,area.y-4.0))
	d = maxf(d,48.0)
	var button := clampf(minf(d*0.75,(band-10)*0.5),48,110)
	var center := Vector2(d*0.5+4.0,area.y-band*0.5)
	var controls := Vector2(area.x-center.x,center.y)
	steer_box = Rect2((center-Vector2.ONE*d*0.5)*_ratio,Vector2.ONE*d*_ratio)
	cast_box = Rect2((controls-Vector2(button*0.5,button+3))*_ratio,Vector2.ONE*button*_ratio)
	mend_box = Rect2((controls+Vector2(-button*0.5,3))*_ratio,Vector2.ONE*button*_ratio)
	var field := Rect2(0,0,area.x,area.y-band-2.0) if stacked else Rect2(d+6,0,area.x-2*(d+6),area.y)
	radar.position = field.position*_ratio
	radar.size = field.size
	radar.scale = Vector2.ONE*_ratio
	queue_redraw()

func sync(data: Dictionary, stalled := false, locked := false) -> void:
	var enabled: bool = not stalled and not locked and not data.is_empty() and not data.get("paused",true) and data.get("armed",true)
	var wait := int(data.get("cooldown",0))
	if not enabled and _active: release_all()
	if _active!=enabled or _mend_wait!=wait:
		_active = enabled
		_mend_wait = wait
		queue_redraw()
	radar.sync(data,stalled,locked)

func release_all() -> void:
	_touches.clear()
	_stick = Vector2.ZERO
	_taps = 0
	queue_redraw()

func axis() -> Vector2:
	# Couch.step projects this screen axis into the isometric world once.
	return _stick if _active and is_visible_in_tree() else Vector2.ZERO

func buttons() -> int:
	if not _active or not is_visible_in_tree(): return 0
	var mask := _taps
	_taps = 0
	if _touches.values().has(CAST): mask |= CAST
	return mask

func _steer(point: Vector2) -> void:
	var offset := (point-steer_box.get_center())/(steer_box.size.x*0.30)
	_stick = Vector2.ZERO if offset.length()<0.25 else offset.limit_length(1.0)

func _press(id: int, point: Vector2) -> bool:
	if not _active or _touches.has(id): return false
	if steer_box.has_point(point):
		if _touches.values().has(STEER): return true
		_touches[id] = STEER
		_steer(point)
	elif cast_box.has_point(point):
		_touches[id] = CAST
		_taps |= CAST
	elif mend_box.has_point(point):
		if _mend_wait>0: return true
		_touches[id] = MEND
		_taps |= MEND
	else: return false
	queue_redraw()
	return true

func _up(id: int, cancel: bool) -> bool:
	if not _touches.has(id): return false
	var key: int = _touches[id]
	_touches.erase(id)
	if key==STEER: _stick = Vector2.ZERO
	elif cancel and not _touches.values().has(key): _taps &= ~key
	queue_redraw()
	return true

func _move(id: int, point: Vector2) -> bool:
	if not _touches.has(id): return false
	var key: int = _touches[id]
	if key==STEER:
		_steer(point)
		queue_redraw()
	elif not (cast_box if key==CAST else mend_box).grow(4*_ratio).has_point(point):
		_up(id,true)
	return true

func handle(event: InputEvent) -> bool:
	if not is_visible_in_tree(): return false
	var transform_in := get_global_transform_with_canvas().affine_inverse()
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed: return _up(event.index,event.canceled)
		return _press(event.index,transform_in*event.position)
	if event is InputEventScreenDrag:
		return _move(event.index,transform_in*event.position)
	if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION: return false
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:return _press(MOUSE,transform_in*event.position)
		return _up(MOUSE,false)
	if event is InputEventMouseMotion and _touches.has(MOUSE):
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT): return _up(MOUSE,true)
		return _move(MOUSE,transform_in*event.position)
	return false

func _draw() -> void:
	if not steer_box.has_area(): return
	var down := _touches.values()
	var alpha := 1.0 if _active else 0.50
	_art.stick(self,steer_box.get_center(),steer_box.size.x*0.361,_stick,
		{"label":Color(MINT,alpha),"fill":Color(DARK,alpha)},true)
	_action(cast_box,"Cast","lightning",GOLD,down.has(CAST),alpha)
	_action(mend_box,"Mend" if _mend_wait==0 else "%ds"%_mend_wait,"heart",MINT,down.has(MEND),alpha if _mend_wait==0 else 0.66)

func _action(box: Rect2, title: String, glyph: String, tint: Color, held: bool, alpha: float) -> void:
	var center:=box.get_center()
	var radius:=box.size.x*0.47
	var ink:=Color(tint,alpha)
	draw_circle(center,radius,Color("#265760") if held else DARK)
	draw_arc(center,radius,0,TAU,44,ink,2.1*_ratio,true)
	draw_arc(center,radius-4*_ratio,-2.33,-0.81,12,Color(tint,0.46*alpha),1.5*_ratio,true)
	var side:=roundf(radius*0.70)
	draw_texture_rect(_icons.get_icon(glyph),Rect2(center-Vector2(side*0.5,radius*0.67),Vector2.ONE*side),false,Color(Color.WHITE,alpha))
	var font:=get_theme_default_font()
	var px:=roundi(minf(radius*0.57,19*_font_scale*_ratio))
	var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_CENTER,-1,px).x
	if width>radius*1.64: px=floori(px*radius*1.64/width)
	draw_string(font,center+Vector2(-radius,radius*0.58),title,HORIZONTAL_ALIGNMENT_CENTER,radius*2,px,ink)
