extends SceneTree
## Exercise gameplay input routing, including the first finger's emulated mouse.
## Every role is driven through the engine. No camera setters or player saves.
const Game = preload("res://main.gd")
const FRAME := 1.0/60.0
const A := Vector2(758,408)
const B := Vector2(552,408)
const C := Vector2(856,322)
var g := Game.new()
var checks := 0
var failed := 0
var orbit: Variant

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL orbit input ",label," target ",target()," stack ",g.stack)

func target() -> Vector3:
	return Vector3(orbit.target_yaw,orbit.target_tilt,orbit.target_zoom)

func advance(ticks: int) -> void:
	for i in ticks:
		g._physics_process(FRAME)
		g._process(FRAME)

func emit(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	Input.flush_buffered_events()

func finger(index: int, point: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = root.get_screen_transform()*point
	emit(e)

func drag(index: int, start: Vector2, end: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	var view := root.get_screen_transform()
	e.position = view*end
	e.relative = e.position-view*start
	e.screen_relative = e.relative
	emit(e)

func mouse(button: MouseButton, down: bool, point: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.position = root.get_screen_transform()*point
	e.global_position = e.position
	e.button_index = button
	e.button_mask = MOUSE_BUTTON_MASK_MIDDLE if down and button==MOUSE_BUTTON_MIDDLE else 0
	e.pressed = down
	emit(e)

func motion(start: Vector2, end: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	var view := root.get_screen_transform()
	e.position = view*end
	e.global_position = e.position
	e.relative = e.position-view*start
	e.screen_relative = e.relative
	e.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	emit(e)

func home() -> void:
	for down: bool in [true,false]:
		var e := InputEventKey.new()
		e.keycode = KEY_HOME
		e.pressed = down
		emit(e)

func axis(which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	emit(e)

func touch_view() -> void:
	var base_size: float = g.field._scene.camera.size
	var initial := g.s.pos
	var draw := g.touch.button_rect("draw")
	expect(draw.has_area() and not g.touch.button_rect("attack").has_area(),"no strike input in exploration")
	finger(2,draw.get_center(),true)
	finger(2,draw.get_center(),false)
	advance(2)
	expect(g.touch.button_rect("attack").has_area(),"draw reveals an actual Strike target")
	expect(g.s.battle.swing<=0 and is_equal_approx(g.s.stamina,g.s.max_stamina),"drawing alone is free")
	for point: Vector2 in [A,B,C]:
		expect(not g.touch.owns_point(point),"clear ground at "+str(point))
	finger(0,A,true)
	drag(0,A,C)
	advance(6)
	expect(absf(orbit.yaw)>.001 and absf(orbit.tilt)>.001,"open ground rotates and tilts")
	var strike := g.touch.button_rect("attack").get_center()
	drag(0,C,strike)
	advance(8)
	expect(not Input.is_action_pressed("ed_attack") and g.s.battle.swing<=0,"a look drag can cross Strike")
	finger(0,strike,false)
	finger(0,A,true)
	finger(1,B,true)
	var wide := A + Vector2(115,0)
	drag(0,A,wide)
	advance(6)
	expect(orbit.target_zoom>1.0 and g.field._scene.camera.size<base_size,"spreading fingers zooms closer")
	finger(0,wide,false)
	finger(1,B,false)
	expect(orbit.target_zoom>1.0,"a pinch does not also reset")
	finger(0,A,true)
	finger(1,B,true)
	finger(1,B,false)
	finger(0,A,false)
	expect(target().is_equal_approx(Vector3(0,0,1)),"two-finger tap restores framing")
	expect(g.s.pos==initial and g.stack.is_empty(),"camera fingers do not move or interact")
	var right := g.touch.button_rect("right").get_center()
	finger(0,right,true)
	advance(2)
	finger(1,A,true)
	drag(1,A,C)
	advance(6)
	expect(Input.is_action_pressed("ed_right") and g.s.pos.distance_to(initial)>.1,"left thumb still steers")
	expect(absf(orbit.target_yaw)>.001 and is_equal_approx(orbit.target_zoom,1.0),"steering finger excluded from pinch")
	finger(1,C,false)
	var after := target()
	drag(0,right,A)
	advance(6)
	finger(0,A,false)
	expect(target().is_equal_approx(after),"a steering drag cannot become a look drag")
	expect(g.s.battle.swing<=0 and is_equal_approx(g.s.stamina,g.s.max_stamina),"movement and orbit cost no stamina")
	expect(g.stack.is_empty(),"simultaneous thumbs do not activate a target")
	for id in ["page","sheathe"]:
		var rect:=g.touch.button_rect(id)
		expect(rect.has_area(),"visible "+id)
		finger(2,rect.get_center(),true)
		finger(2,rect.get_center(),false)
		advance(1)
	expect(g.touch.button_rect("draw").has_area() and not g.touch.button_rect("attack").has_area(),"returns to exploration")
	expect(g.s.battle.swing<=0 and is_equal_approx(g.s.stamina,g.s.max_stamina),"sheathe never starts combat")

func desktop_view() -> void:
	home()
	expect(target().is_equal_approx(Vector3(0,0,1)),"Home resets touch view")
	mouse(MOUSE_BUTTON_MIDDLE,true,A)
	motion(A,C)
	advance(6)
	mouse(MOUSE_BUTTON_MIDDLE,false,C)
	expect(absf(orbit.target_yaw)>.001 and absf(orbit.target_tilt)>.001,"middle drag orbits")
	mouse(MOUSE_BUTTON_WHEEL_UP,true,A)
	mouse(MOUSE_BUTTON_WHEEL_UP,false,A)
	advance(5)
	expect(orbit.target_zoom>1.0,"wheel up zooms in")
	expect(g.s.battle.swing<=0 and is_equal_approx(g.s.stamina,g.s.max_stamina),"mouse camera never starts combat")
	home()
	expect(target().is_equal_approx(Vector3(0,0,1)),"Home resets mouse view")

func pad_view() -> void:
	axis(JOY_AXIS_RIGHT_X,.025)
	advance(5)
	expect(is_zero_approx(orbit.target_yaw),"dead zone prevents drift")
	axis(JOY_AXIS_RIGHT_X,.83)
	axis(JOY_AXIS_RIGHT_Y,.62)
	advance(12)
	axis(JOY_AXIS_RIGHT_X,0)
	axis(JOY_AXIS_RIGHT_Y,0)
	expect(absf(orbit.target_yaw)>.001 and absf(orbit.target_tilt)>.001,"right stick turns and tilts")
	var still := target()
	advance(6)
	expect(target().is_equal_approx(still),"neutral stick stops rotation")
	axis(JOY_AXIS_TRIGGER_RIGHT,.9)
	advance(8)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	var closer: float = orbit.target_zoom
	expect(closer>1.0,"right trigger zooms in")
	axis(JOY_AXIS_TRIGGER_LEFT,.9)
	advance(4)
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	expect(orbit.target_zoom<closer,"left trigger zooms out")
	for down: bool in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_RIGHT_STICK
		e.pressed = down
		emit(e)
	expect(target().is_equal_approx(Vector3(0,0,1)),"right stick click resets")
	expect(g.s.battle.swing<=0 and is_equal_approx(g.s.stamina,g.s.max_stamina),"pad orbit is free")

func second_player() -> void:
	var initial := target()
	g.couch.toggle(g.s,g.controls)
	expect(g.couch.enabled and not g.couch.remote_control,"local partner joined")
	axis(JOY_AXIS_RIGHT_X,.82)
	axis(JOY_AXIS_TRIGGER_RIGHT,1.0)
	expect(g.couch._axis.x>.5 and g.couch._tap,"right stick and trigger still serve P2")
	advance(4)
	axis(JOY_AXIS_RIGHT_X,0)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	expect(target().is_equal_approx(initial),"second player cannot rotate P1 camera")
	g.couch.stop()

func cancellation() -> void:
	finger(0,A,true)
	g._open("root:pause")
	advance(1)
	var held := target()
	drag(0,A,C)
	advance(3)
	expect(g.stack==["root:pause"] and target().is_equal_approx(held),"menu owns input")
	g._resume()
	advance(1)
	drag(0,C,A)
	finger(0,A,false)
	expect(target().is_equal_approx(held),"old drag stays cancelled after resume")
	finger(0,A,true)
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	advance(2)
	drag(0,A,C)
	finger(0,C,false)
	expect(target().is_equal_approx(held),"focus loss cancels stale drag")

func tap_or_drag() -> void:
	# A drag can start on the projected bench. Only a tap should open it.
	g.s.pos = Vector2(-4,2.15)
	advance(5)
	var bench := Vector2(g.session.world.lookup("workbench").p)
	var aim := g.field.project(bench)-Vector2(0,28)
	expect(not g.touch.owns_point(aim),"bench clear of visible controls")
	finger(0,aim,true)
	drag(0,aim,A)
	finger(0,A,false)
	advance(6)
	expect(g.stack.is_empty() and absf(orbit.target_yaw)>.001,"drag over an object only orbits")
	aim = g.field.project(bench)-Vector2(0,28)
	finger(0,aim,true)
	finger(0,aim,false)
	advance(3)
	expect(g.stack==["craft:recipes:workbench"],"tap on rotated bench opens it")
	expect(g.s.battle.swing<=0 and is_equal_approx(g.s.stamina,g.s.max_stamina),"tapping or dragging a target never attacks")

func run() -> void:
	g.testing = true
	g.touch_platform = true
	g.field.use_3d = true
	root.size = Vector2i(1280,720)
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	await process_frame
	g.session.begin(1,1927,1)
	g._activate()
	g.s.flags.hints = false
	g._resume()
	advance(5)
	await process_frame
	orbit = g.field.orbit
	expect(g.touch.visible and g.field._scene.visible,"live field and overlay")
	touch_view()
	desktop_view()
	pad_view()
	second_player()
	cancellation()
	tap_or_drag()
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	await process_frame
	print("Camera input ",checks," checks, ",failed," failures")
	quit(int(failed>0))
