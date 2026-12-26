extends RefCounted
## A second, local hand guides a lantern spirit. Inventory, transport, menus
## and record ownership remain with the pilgrim. Only normal combat resolves loot.
const Result = preload("res://multiplayer/lantern_result.gd")
var cast_result := Result.new()
var mend_result := Result.new()
const State = preload("res://core/state.gd")
const Controls = preload("res://ui/controls.gd")
const Space = preload("res://combat/space.gd")
const Ward = preload("res://combat/sanctuary.gd")
const FX = preload("res://combat/effects.gd")
const Ally = preload("res://pilgrimage3d/ally.gd")
const ARROWS := {KEY_LEFT:"left", KEY_RIGHT:"right", KEY_UP:"up", KEY_DOWN:"down"}
const Relief = preload("res://multiplayer/lantern_relief.gd")
const TETHER := 3.25
const RANGE := 3.2
const WINDUP := 0.28
const RECOVERY := 0.78
const MEND_DELAY := 12.0
const HELP := "P2 lantern · Arrows to move, comma to cast, period to mend. Or right stick, RT, LT. P1 keeps WASD and menus."
var enabled := false
var remote_control := false
var pos := Vector2.ZERO
var facing := Vector2.DOWN
var _avatar: Ally
var _controls: Controls
var _keys := {}
var _axis := Vector2.ZERO
var _pad := -1
var _shot := false
var _await_cast_release := false
var _mend := false
var _tap := false
var _heal := false
var _room := ""
var _owner := 0
var _target := ""
var _wind := 0.0
var _cast_at := 0.0
var _mend_at := 0.0
var _flash := 0.0
var _moving := false
var _backups: Dictionary = {}

# Temporary arrow arbitration is undone even if the scene is torn down while paused.
func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and enabled: stop()

func invite(s: State) -> bool:
	if enabled or not s or s.mode=="arena": return false
	if _owner!=s.get_instance_id():
		_owner = s.get_instance_id()
		_cast_at = s.elapsed
		_mend_at = s.elapsed
	enabled = true
	remote_control = true
	_recall(s)
	return true

func steer(axis: Vector2, strike: bool, mend: bool) -> void:
	if not remote_control or not enabled: return
	_axis = axis.limit_length(1.0) if axis.is_finite() else Vector2.ZERO
	_tap = _tap or (strike and not _shot)
	_heal = _heal or (mend and not _mend)
	if not strike:_await_cast_release=false
	_shot = strike
	_mend = mend

func toggle(s: State, controls: Controls) -> String:
	if enabled:
		stop()
		return "Lantern recalled. Solo play."
	if s == null or s.mode=="arena":
		return "Invite a second player outside duels."
	if _conflict(controls):
		return "P2 needs comma and period. Rebind those keys first."
	if _owner!=s.get_instance_id():
		_owner = s.get_instance_id()
		_cast_at = s.elapsed
		_mend_at = s.elapsed
	_controls = controls
	enabled = true
	_split_keys()
	_recall(s)
	return HELP

static func _conflict(controls: Controls) -> bool:
	for key in controls.keys.values():
		if key in ARROWS or key in [KEY_COMMA,KEY_PERIOD]:
			return true
	return false

func _split_keys() -> void:
	# Input is polled by P1. Consuming the key event alone is insufficient.
	for code: int in ARROWS:
		var action := "ed_"+str(ARROWS[code])
		if not InputMap.has_action(action): continue
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey and event.keycode==code:
				InputMap.action_erase_event(action,event)
				_backups[action] = event
				if Input.is_key_pressed(code):
					Input.action_release(action)

func refresh() -> void:
	if not enabled or remote_control: return
	if _conflict(_controls):
		stop()
	else:
		_split_keys()

func stop() -> void:
	if not enabled: return
	release()
	enabled = false
	remote_control = false
	_room = ""
	for action: String in _backups:
		if InputMap.has_action(action) and not InputMap.action_has_event(action,_backups[action]):
			InputMap.action_add_event(action,_backups[action])
	_backups.clear()
	_controls = null
	if is_instance_valid(_avatar):
		_avatar.hide()
		_avatar.queue_free()
	_avatar = null

func release() -> void:
	cast_result.record(0,Result.NONE)
	mend_result.record(0,Result.NONE)
	_keys.clear()
	_pad = -1
	_axis = Vector2.ZERO
	_shot = false
	_await_cast_release = false
	_mend = false
	_tap = false
	_heal = false
	_target = ""
	_wind = 0
	_flash = 0
	_moving = false

func input(event: InputEvent, paused: bool) -> bool:
	if not enabled or remote_control: return false
	if event is InputEventKey:
		var code: int = event.keycode
		if not (code in ARROWS or code in [KEY_COMMA,KEY_PERIOD]): return false
		if paused:
			release()
			return true
		if not event.echo:
			_keys[code] = event.pressed
			if event.pressed:
				_tap = _tap or code==KEY_COMMA
				_heal = _heal or code==KEY_PERIOD
		return true
	if event is not InputEventJoypadMotion: return false
	if event.axis not in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT]:
		return false
	if paused:
		release()
		return true
	if _pad>=0 and _pad!=event.device: return true
	if absf(event.axis_value)>0.23: _pad = event.device
	match event.axis:
		JOY_AXIS_RIGHT_X: _axis.x=event.axis_value
		JOY_AXIS_RIGHT_Y: _axis.y=event.axis_value
		JOY_AXIS_TRIGGER_RIGHT:
			_tap = _tap or (not _shot and event.axis_value>0.55)
			_shot = event.axis_value>0.55
		JOY_AXIS_TRIGGER_LEFT:
			_heal = _heal or (not _mend and event.axis_value>0.55)
			_mend = event.axis_value>0.55
	return true

func _recall(s: State) -> void:
	# Cancel movement and pending casts. A guest may still be holding a
	# button when the next packet arrives in the new room. Require a
	# release before that same button can trigger a second action.
	var held_cast := remote_control and _shot
	var held_mend := remote_control and _mend
	release()
	_shot = held_cast
	# Clearing the edge alone would still allow the hold-to-repeat path.
	_await_cast_release = held_cast
	_mend = held_mend
	_room = _location(s)
	pos = s.pos
	for side: Vector2 in [Vector2(0.76,-0.76),Vector2(-0.76,0.76),Vector2(0.76,0.76),Vector2(-0.76,-0.76)]:
		var next := Space.move_safe(s,s.pos,side,true)
		if s.pos.distance_to(next)>0.74 and Space.fits(s,next,true):
			pos = next
			return

static func _location(s: State) -> String:
	return "%s/%s/%d"%[s.mode,s.place,s.floor_no]

func _cast_block(s: State, mob: Dictionary) -> int:
	if mob.hp<=0 or not mob.active or mob.get("fleeing",false) or pos.distance_squared_to(mob.p)>RANGE*RANGE:
		return Result.EMPTY
	if Ward.protected_at(s,mob.p): return Result.SAFE
	if not Space.visible(s,pos,mob.p): return Result.COVER
	return Result.NONE

func _attack(s: State) -> void:
	if s.mode=="room" or Ward.protected_at(s,pos) or Ward.protected_at(s,s.pos):
		if _tap: cast_result.record(s.elapsed,Result.SAFE)
		return
	var best := RANGE+0.01
	var reason := Result.EMPTY
	for mob: Dictionary in s.battle.mobs:
		var denied := _cast_block(s,mob)
		if denied!=Result.NONE:
			if denied!=Result.EMPTY: reason = denied
			continue
		var distance := pos.distance_to(mob.p)
		if distance>=best: continue
		best = distance
		_target = mob.id
		facing = pos.direction_to(mob.p)
	if _target.is_empty():
		if _tap: cast_result.record(s.elapsed,reason)
		return
	cast_result.record(s.elapsed,Result.CHARGING,0.0,_target)
	_wind = WINDUP
	_cast_at = s.elapsed+WINDUP+RECOVERY

func _strike(s: State) -> void:
	var target := _target
	_target = ""
	if Ward.protected_at(s,pos) or Ward.protected_at(s,s.pos):
		cast_result.record(s.elapsed,Result.SAFE)
		return
	for mob: Dictionary in s.battle.mobs:
		if mob.id != target or _cast_block(s,mob)!=Result.NONE: continue
		var damage := 5+mini(22,int(s.level*0.55))
		mob.hp -= damage
		cast_result.record(s.elapsed,Result.HIT,damage,target)
		mob.hurt = 0.14
		FX.add(s,"bolt",pos,mob.p,FX.ICE,0.18)
		FX.add(s,"spark",mob.p,mob.p,FX.ICE,0.18)
		FX.text(s,mob.p,str(damage),FX.ICE)
		s.sound("cast")
		return
	cast_result.record(s.elapsed,Result.MISSED)

func _try_mend(s: State) -> bool:
	if s.elapsed<_mend_at:
		mend_result.record(s.elapsed,Result.RESTING)
	elif s.hp>=s.max_hp:
		mend_result.record(s.elapsed,Result.FULL)
	elif pos.distance_to(s.pos)>2.5:
		mend_result.record(s.elapsed,Result.FAR)
	elif not Space.visible(s,pos,s.pos):
		mend_result.record(s.elapsed,Result.BLOCKED)
	else:
		var amount := minf(7.0,s.max_hp-s.hp)
		s.hp += amount
		_mend_at = s.elapsed+MEND_DELAY
		mend_result.record(s.elapsed,Result.HEALED,amount)
		_flash = 0.4
		FX.text(s,s.pos,"+%d"%ceili(amount),FX.ROOT)
		FX.add(s,"bolt",pos,s.pos,FX.ROOT,0.30)
		s.sound("cast")
		return true
	return false

func steer_direction(v: Vector2, field: Node2D) -> Vector2:
	if not remote_control:
		return field.direction(v.normalized())
	# The guest sees a fixed relief. Invert its axes independently of the host.
	var depth := v.y / Relief.SLOPE
	return Vector2(v.x + depth, depth - v.x).normalized()

func step(s: State, field: Node2D, dt: float) -> void:
	if not enabled: return
	if not s or s.get_instance_id()!=_owner or not field.use_3d:
		stop()
		return
	if s.mode=="arena" or s.hp<=0:
		release()
		_room = ""
		return
	if _room!=_location(s) or pos.distance_squared_to(s.pos)>16.0 or not Space.fits(s,pos,true):
		_recall(s)
	if dt<=0 or not is_finite(dt): return
	dt = minf(dt,0.10)
	if _pad>=0 and not Input.get_connected_joypads().has(_pad):
		_pad = -1
		_axis = Vector2.ZERO
		_shot = false
		_mend = false
	var v := Vector2(int(_keys.get(KEY_RIGHT,false))-int(_keys.get(KEY_LEFT,false)),int(_keys.get(KEY_DOWN,false))-int(_keys.get(KEY_UP,false)))
	if v.is_zero_approx() and _axis.length()>0.23: v = _axis
	var start := pos
	if not v.is_zero_approx():
		facing = steer_direction(v, field)
		pos = Space.move_safe(s,pos,facing*4.6*dt*minf(v.length(),1.0),true)
	if pos.distance_to(s.pos)>TETHER:
		var pull := s.pos+(pos-s.pos).limit_length(TETHER)
		pos = Space.move_safe(s,pos,pull-pos,true)
		if pos.distance_to(s.pos)>TETHER+0.25: _recall(s)
	_moving = pos.distance_squared_to(start)>0.000001
	_flash = maxf(0,_flash-dt)
	if _wind>0:
		if _heal: mend_result.record(s.elapsed,Result.CASTING)
		_wind = maxf(0.0,_wind-dt)
		if _wind==0: _strike(s)
	elif _heal and _try_mend(s):
		if _tap: cast_result.record(s.elapsed,Result.MENDING)
	elif not _await_cast_release and (_tap or _shot or _keys.get(KEY_COMMA,false)):
		if s.elapsed>=_cast_at: _attack(s)
		elif _tap: cast_result.record(s.elapsed,Result.RECOVERING)
	_tap = false
	_heal = false

func draw(s: State,field: Node2D,quiet: bool) -> void:
	if not enabled or not s or not field.use_3d or not is_instance_valid(field._scene): return
	if s.get_instance_id()!=_owner:
		stop()
		return
	var closeup: bool = field.bedside or field.pantry_open or field.family_open or field.yard_open
	closeup = closeup or field.valve_board or field.service_board or field.angling.active or field.angling.landing>0
	closeup = closeup or not field.water_route.is_empty() or not field.kitchen_route.is_empty()
	if s.mode=="arena" or closeup or not field._build.is_empty():
		if is_instance_valid(_avatar): _avatar.hide()
		return
	if _room!=_location(s): _recall(s)
	if not is_instance_valid(_avatar):
		_avatar = Ally.new()
		field._scene._stage.add_child(_avatar)
	_avatar.show()
	_avatar.present(pos,facing,s.elapsed,_moving,quiet,_wind/WINDUP,_flash>0.0,_mend_at<=s.elapsed)
