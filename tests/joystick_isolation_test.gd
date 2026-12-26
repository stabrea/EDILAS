extends SceneTree
## No user records. Real engine dispatch (including synthetic pointer events).
var g: Variant
var failed:=0
class Listener extends Node:
	var events:Array[String]=[]
	func _input(ev:InputEvent)->void:
		if ev is InputEventMouseButton and ev.pressed:
			events.append("button %d device %d"%[ev.button_index,ev.device])

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()
func touch(down:bool,pt:Vector2,index:=0)->void:
	var t:=InputEventScreenTouch.new()
	t.pressed=down
	t.index=index
	t.position=root.get_screen_transform()*pt
	Input.parse_input_event(t)
	Input.flush_buffered_events()
	Input.flush_buffered_events()

func tap(id:String)->void:
	var rect:Rect2=g.touch.button_rect(id)
	if not rect.has_area():
		failed+=1
		printerr("FAIL missing control ",id)
		return
	var point:=rect.get_center()
	touch(true,point,7)
	touch(false,point,7)
	if Input.is_action_pressed("ed_attack") or Input.is_action_pressed("ed_heavy"):
		failed+=1
		printerr("FAIL action started from ",id)

func click(down:bool,pt:Vector2,device:int)->void:
	var c:=InputEventMouseButton.new()
	c.button_index=MOUSE_BUTTON_LEFT
	c.position=root.get_screen_transform()*pt
	c.global_position=c.position
	c.device=device
	c.pressed=down
	c.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(c)
	Input.flush_buffered_events()
func run()->void:
	g=load("res://main.gd").new()
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	root.size = Vector2i(1280,720)
	var watcher:=Listener.new()
	root.add_child(watcher)
	await process_frame
	g.field.use_3d=true
	g.set_physics_process(false)
	g.set_process(false)
	print("engine touch emulation ",Input.is_emulating_mouse_from_touch()," version ",ProjectSettings.get_setting_with_override("application/config/version"))
	for which:String in ["center","right","diagonal","drag","explicit-emulation","mouse","draw-walking","touch-attack","two-finger"]:
		g.session.begin(1,1927,1)
		g._activate()
		g.s.flags.hints=false
		g._resume()
		for i in 5:g._process(1./60);g._physics_process(1./60);await process_frame
		if not g.touch.button_rect("draw").has_area():
			printerr("FAIL new journey must start in exploration")
			failed+=1
		if which in ["touch-attack","two-finger"]:
			tap("draw")
			if not g.touch.button_rect("attack").has_area():failed+=1
		var a:Vector2=g.touch._stick
		var b:Vector2=g.touch.button_rect("right").get_center()
		var strike:Vector2=g.touch.button_rect("attack").get_center()
		var start:Vector2=g.s.pos
		var pt:Vector2=b if which in ["right","explicit-emulation","two-finger","draw-walking"] else a.lerp(b,.66)+Vector2(0,-.65*g.touch._reach) if which=="diagonal" else a
		if which=="touch-attack":pt=strike
		watcher.events.clear()
		if which=="mouse":click(true,Vector2(621,472),0)
		else:touch(true,pt)
		if which=="explicit-emulation":click(true,pt,-1)
		if which=="two-finger":touch(true,strike,2)
		Input.flush_buffered_events()
		var strikes:=0
		var mouse_frames:=0
		var ed_frames:=0
		var low:=100.
		for i in 120:
			if which=="draw-walking" and i==20:
				tap("draw")
				if not g.touch.button_rect("attack").has_area() or not Input.is_action_pressed("ed_right"):failed+=1
			if which=="draw-walking" and i==62:
				tap("page")
				tap("sheathe")
				if g.touch.button_rect("attack").has_area() or not Input.is_action_pressed("ed_right"):failed+=1
			if which=="drag" and i==12:
				var d:=InputEventScreenDrag.new()
				d.index=0
				d.position=root.get_screen_transform()*(b+Vector2(140,-26))
				d.relative=d.position-root.get_screen_transform()*pt
				pt=b+Vector2(140,-26)
				Input.parse_input_event(d)
				Input.flush_buffered_events()
			var last:float=g.s.battle.swing
			g._physics_process(1./60.)
			if g.s.battle.swing>last+.001:strikes+=1
			low=minf(low,g.s.stamina)
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):mouse_frames+=1
			if Input.is_action_pressed("ed_attack"):ed_frames+=1
			if i%12==0:await process_frame
		print("TRIAL ",which," starts=",strikes," minSP=",low," moved=",snappedf(start.distance_to(g.s.pos),.01)," held_mouse=",mouse_frames," held_attack=",ed_frames," mouse_events=",watcher.events," controls=",g.controls.touch)
		if which in ["touch-attack","two-finger","mouse"]:
			if strikes<1 or low>=100:failed+=1
		elif strikes>0 or low<99.9 or ed_frames>0:failed+=1
		if which in ["right","diagonal","drag","two-finger","draw-walking"] and start.distance_to(g.s.pos)<1.0:failed+=1
		if which=="mouse":click(false,Vector2(621,472),0)
		else:touch(false,pt)
		if which=="explicit-emulation":click(false,pt,-1)
		if which=="two-finger":touch(false,strike,2)
		if Input.is_action_pressed("ed_attack") or Input.is_action_pressed("ed_right"):failed+=1
		await process_frame
	# Releasing a real mouse button over the pad and losing focus must
	# both end a held desktop attack. Synthetic clicks must not latch it.
	for device: int in [-1,0]:
		click(true,Vector2(620,473),device)
		if g.controls._primary != (device==0):failed+=1
		click(false,g.touch._stick,device)
		if g.controls._primary:failed+=1
	click(true,Vector2(620,473),0)
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if g.controls._primary:failed+=1
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	click(false,Vector2(620,473),0)
	print("UNEXPECTED ",failed)
	await g.music.shutdown()
	await process_frame
	watcher.queue_free()
	g.queue_free()
	await process_frame
	await process_frame
	await process_frame
	print("Joystick isolation complete. Failures ",failed)
	quit(int(failed>0))
