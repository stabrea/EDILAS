extends RefCounted
## Input gestures own only the fingers that started in the uncovered world.
## The camera is local to the current journey, never part of a save or packet.
const DEAD_ZONE := 0.18
const TAP_WINDOW := 350
const TAP_RANGE := 12.0
const NEAR := 5.8
const FAR := 0.86

var center_revision := 0
var yaw := 0.0
var tilt := 0.0
var zoom := 1.0
var target_yaw := 0.0
var target_tilt := 0.0
var target_zoom := 1.0
var _fingers: Dictionary[int,Vector2] = {}
var _start: Dictionary[int,Vector2] = {}
var _moved := false
var _paired := false
var _began := 0
var _middle := false
var _last := Vector2.ZERO
var _pad := -1
var _stick := Vector2.ZERO
var _in := 0.0
var _out := 0.0

func reset_view(immediate: bool = false) -> void:
	center_revision+=1
	target_yaw = 0.0
	target_tilt = 0.0
	target_zoom = 1.0
	if immediate:
		yaw = 0.0
		tilt = 0.0
		zoom = 1.0
		cancel()

func cancel_pad() -> void:
	_pad = -1
	_stick = Vector2.ZERO
	_in = 0.0
	_out = 0.0

func cancel() -> void:
	_middle = false
	_fingers.clear()
	_start.clear()
	cancel_pad()

func on_connection(device: int, connected: bool) -> void:
	if not connected and device == _pad:
		cancel_pad()

func drag(delta: Vector2, bounds: Vector2) -> void:
	if not delta.is_finite() or bounds.x<=0 or bounds.y<=0:return
	target_yaw = wrapf(target_yaw-delta.x*TAU/bounds.x,-PI,PI)
	target_tilt = clampf(target_tilt+delta.y*1.72/bounds.y,-0.58,0.58)

func magnify(factor: float) -> void:
	if is_finite(factor) and factor>0.0:
		target_zoom = clampf(target_zoom*factor,FAR,NEAR)

func advance(dt: float, reduced: bool) -> void:
	if dt<=0.0:return
	dt = minf(0.10,dt)
	if _stick.length()>DEAD_ZONE:
		var motion := _stick.normalized()*clampf((_stick.length()-DEAD_ZONE)/(1.0-DEAD_ZONE),0.0,1.0)
		target_yaw = wrapf(target_yaw+2.64*motion.x*dt,-PI,PI)
		target_tilt = clampf(target_tilt+1.27*motion.y*dt,-0.58,0.58)
	if absf(_in-_out)>DEAD_ZONE:
		magnify(exp((_in-_out)*1.33*dt))
	var alpha := 1.0 if reduced else 1.0-exp(-19.0*dt)
	yaw=lerp_angle(yaw,target_yaw,alpha)
	tilt=lerpf(tilt,target_tilt,alpha)
	zoom=lerpf(zoom,target_zoom,alpha)
	if absf(angle_difference(yaw,target_yaw))<0.0005:yaw=target_yaw
	if absf(tilt-target_tilt)<0.0005:tilt=target_tilt
	if absf(zoom-target_zoom)<0.0005:zoom=target_zoom

func controller(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_RIGHT_STICK:
		cancel_pad()
		reset_view()
		return true
	if event is not InputEventJoypadMotion:return false
	if event.axis not in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT]:return false
	var v := clampf(event.axis_value,-1.0,1.0)
	if not is_finite(v):return false
	if event.device!=_pad:
		if absf(v)<=DEAD_ZONE:return false
		cancel_pad()
		_pad=event.device
	match event.axis:
		JOY_AXIS_RIGHT_X:_stick.x=v
		JOY_AXIS_RIGHT_Y:_stick.y=v
		JOY_AXIS_TRIGGER_RIGHT:_in=maxf(0,v)
		JOY_AXIS_TRIGGER_LEFT:_out=maxf(0,v)
	return true

func begin(index: int, point: Vector2) -> void:
	if _fingers.is_empty():
		_moved=false
		_paired=false
		_began=Time.get_ticks_msec()
	else:
		_paired=true
		if _fingers.size()>=2:_moved=true
	_start[index]=point
	_fingers[index]=point

func owns(index: int) -> bool:
	return _fingers.has(index)

func slide(index: int, point: Vector2, bounds: Vector2) -> void:
	if not owns(index) or not point.is_finite():return
	var old:Vector2 = _fingers[index]
	if not _moved and point.distance_to(_start[index])<TAP_RANGE:return
	_moved=true
	_fingers[index]=point
	if _fingers.size()==1 and not _paired:
		drag(point-old,bounds)
	elif _fingers.size()==2:
		for other: int in _fingers:
			if other==index:continue
			var center := _fingers[other]
			magnify(maxf(35.0,center.distance_to(point))/maxf(35.0,center.distance_to(old)))

func end(index: int, point: Vector2, cancelled: bool) -> bool:
	if not owns(index):return false
	_moved = _moved or cancelled or point.distance_to(_start[index])>=TAP_RANGE
	_fingers.erase(index)
	_start.erase(index)
	if _moved or not _fingers.is_empty() or Time.get_ticks_msec()-_began>TAP_WINDOW:return false
	if _paired:
		reset_view()
		return false
	return true

func pointer(event: InputEvent, bounds: Vector2, start: bool) -> bool:
	if event.device==InputEvent.DEVICE_ID_EMULATION:return false
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_MIDDLE:
			if start and event.pressed and not event.canceled:
				_middle=true
				_last=event.position
				if event.double_click:reset_view()
				return true
			if _middle and (event.canceled or not event.pressed):
				_middle=false
				return true
		if start and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var amount := absf(event.factor) if event.factor!=0 else 1.0
			magnify(pow(1.21,amount if event.button_index==MOUSE_BUTTON_WHEEL_UP else -amount))
			return true
	elif not start and _middle and event is InputEventMouseMotion:
		drag(event.position-_last,bounds)
		_last=event.position
		return true
	elif start and event is InputEventMagnifyGesture:
		magnify(event.factor)
		return true
	elif start and event is InputEventPanGesture:
		drag(-event.delta*7.0,bounds)
		return true
	return false
