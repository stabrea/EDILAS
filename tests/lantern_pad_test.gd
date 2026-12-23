extends SceneTree
## Synthetic finger events only. No sockets, network discovery or file writes.
const PanelUI = preload("res://ui/link_panel.gd")
const Bindings = preload("res://ui/controls.gd")
const Radar = preload("res://multiplayer/link_radar.gd")
const View = preload("res://pilgrimage3d/world_view.gd")

class Fixture extends RefCounted:
	var active := true
	var hosting := false
	var linked := true
	var address := ""
	var code := ""
	var status := "Lantern connected."
	var radar := {}

var panel := PanelUI.new()
var link := Fixture.new()
var settings := Bindings.new()
var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, what: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL lantern pad ",what)

func settle() -> void:
	for i in 6:
		panel.refresh()
		await process_frame

func finger(n: int, point: Vector2, down: bool, cancel:=false) -> bool:
	var e:=InputEventScreenTouch.new()
	e.index=n
	e.pressed=down
	e.canceled=cancel
	e.position=panel.pad.get_global_transform_with_canvas()*point
	return panel.shortcut(e)

func drag(n: int, point: Vector2) -> bool:
	var e:=InputEventScreenDrag.new()
	e.index=n
	e.position=panel.pad.get_global_transform_with_canvas()*point
	return panel.shortcut(e)

func idle() -> bool:
	return panel.touch_axis().is_zero_approx() and panel.touch_buttons()==0

func bounds(ratio: float) -> void:
	var pad:=panel.pad
	var region:=Rect2(Vector2.ZERO,pad.size)
	var screen:=Rect2(pad.radar.position,pad.radar.size*pad.radar.scale)
	var boxes: Array[Rect2] = [pad.steer_box,pad.cast_box,pad.mend_box,screen]
	for i in boxes.size():
		expect(region.grow(0.5).encloses(boxes[i]),"inside %s in %s"%[boxes[i],region])
		expect(minf(boxes[i].size.x,boxes[i].size.y)>=48*ratio-0.01,"at least 48 pixels")
		for j in i:expect(not boxes[i].intersects(boxes[j]),"separate targets")
	expect(screen.size.x>=164.0*ratio and screen.size.y>=100.0*ratio,"usable survey")
	expect(panel.get_rect().grow(1).encloses(panel._card.get_rect()),"guest fits safe area")

func run() -> void:
	if not InputMap.has_action("ed_pause"):InputMap.add_action("ed_pause")
	var frame := Control.new()
	root.add_child(frame)
	frame.size=Vector2(1280,720)
	frame.add_child(panel)
	var cells:=PackedByteArray()
	cells.resize(81)
	link.radar={"cells":cells,"pilot":Vector2.ZERO,"spirit":Vector2(1,1),"threats":[],"paused":false,"armed":true,"hp":74,"cooldown":0}
	settings.touch=true
	panel.present(link,1.5,settings)
	await settle()
	expect(panel.guest_controls() and panel._hint.text.contains("Drag"),"touch help on entry")
	for scale_value: float in [1.0,1.5,2.0]:
		for dims: Vector2 in [Vector2(320,240),Vector2(568,320),Vector2(320,568),Vector2(720,720),Vector2(1280,720),Vector2(1440,1080),Vector2(1920,840)]:
			frame.size=dims
			panel.present(link,scale_value,settings)
			await settle()
			bounds(1.0)
	frame.size=Vector2(1280,960)
	panel.present(link,1.0,settings)
	await settle()
	panel.pad.configure(4,1.0)
	await settle()
	bounds(4.0)
	panel.present(link,1.0,settings)
	await settle()
	var stick:=panel.pad.steer_box.get_center()
	var cast:=panel.pad.cast_box.get_center()
	var mend:=panel.pad.mend_box.get_center()
	var target:=stick+Vector2.RIGHT*panel.pad.steer_box.size.x*0.38
	var pointer:=InputEventMouseButton.new()
	pointer.button_index=MOUSE_BUTTON_LEFT
	pointer.position=panel.pad.get_global_transform_with_canvas()*cast
	pointer.pressed=true
	pointer.device=InputEvent.DEVICE_ID_EMULATION
	expect(not panel.shortcut(pointer) and idle(),"ignore emulated duplicate")
	pointer.device=0
	expect(panel.shortcut(pointer) and panel.touch_buttons()==1,"mouse casts")
	pointer.pressed=false
	expect(panel.shortcut(pointer) and idle(),"mouse release")
	pointer.pressed=true
	pointer.position=panel.pad.get_global_transform_with_canvas()*target
	expect(panel.shortcut(pointer) and panel.touch_axis().is_equal_approx(Vector2.RIGHT),"mouse steering")
	var move:=InputEventMouseMotion.new()
	move.position=pointer.position
	expect(panel.shortcut(move) and idle(),"released outside window")
	expect(not finger(4,panel.pad.radar.position+Vector2(8,8),true) and idle(),"map is never a trigger")
	expect(finger(1,cast,true) and finger(2,cast,true) and finger(2,cast,false,true) and panel.touch_buttons()==1,"second cast canceled, first remains held")
	expect(finger(1,cast,false) and idle(),"release original cast")
	expect(finger(2,target,true) and finger(1,stick,true) and panel.touch_axis().is_equal_approx(Vector2.RIGHT),"only first steering finger owns the stick")
	expect(finger(2,target,false,true) and idle(),"cancel steering")
	expect(finger(7,stick,true) and idle(),"neutral hub")
	expect(drag(7,target) and panel.touch_axis().is_equal_approx(Vector2.RIGHT),"right drag")
	expect(finger(11,cast,true) and finger(13,mend,true),"three fingers")
	expect(panel.touch_axis()==Vector2.RIGHT and panel.touch_buttons()==3,"move cast mend together")
	expect(panel.touch_buttons()==1,"cast held, heal sent once")
	expect(finger(11,cast,false) and finger(13,mend,false) and panel.touch_buttons()==0,"other fingers lift")
	expect(drag(7,cast) and panel.touch_buttons()==0,"overshoot never fires")
	expect(finger(7,cast,false) and idle(),"release beyond stick")
	expect(finger(11,cast,true) and finger(11,cast,false) and panel.touch_buttons()==1 and idle(),"tap between network frames")
	expect(finger(11,mend,true) and finger(11,mend,false,true) and idle(),"cancel tap")
	expect(finger(11,cast,true) and drag(11,mend) and idle(),"cancel when leaving cast")
	link.radar.cooldown=5
	panel.refresh()
	expect(finger(1,mend,true) and idle(),"cooldown ignores heal")
	link.radar.cooldown=0
	panel.refresh()
	for reason in ["host","armed","focus","resize","leave"]:
		finger(4,cast,true)
		finger(5,mend,true)
		finger(8,target,true)
		match reason:
			"host":
				link.radar.paused=true
				panel.refresh()
				expect(not finger(21,cast,true),"no input while host paused")
				link.radar.paused=false
				panel.refresh()
			"armed":
				link.radar.armed=false
				panel.refresh()
				expect(not finger(21,mend,true),"no input until released")
				link.radar.armed=true
				panel.refresh()
			"focus":
				panel.pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"resize":
				panel.pad._place()
			"leave":
				panel._back()
		expect(idle() and not drag(8,target),"clear "+reason)
	var scene:=View.new()
	root.add_child(scene)
	for pitch: float in [0.6,0.69,0.77,0.83]:
		scene._pitch=pitch
		for axis: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2(1,1).normalized()]:
			finger(1,stick+panel.pad.steer_box.size.x*0.36*axis,true)
			var world:=scene.direction(panel.touch_axis())
			var shown:=Radar._point(world,Vector2.ZERO,1.0).normalized()
			expect(shown.dot(axis)>0.99,"screen steering agrees with survey")
			finger(1,stick,false)
	scene.free()
	settings.keys.attack=KEY_T
	var key:=InputEventKey.new()
	key.keycode=KEY_T
	key.pressed=true
	panel.shortcut(key)
	expect(panel._hint.text.contains("T   Cast"),"active keyboard binding")
	var joy:=InputEventJoypadButton.new()
	joy.button_index=JOY_BUTTON_X
	joy.pressed=true
	panel.shortcut(joy)
	expect(panel._hint.text.contains("X to cast"),"controller help")
	finger(1,cast,true)
	expect(panel._hint.text.contains("Drag"),"touch instructions return")
	panel.close()
	expect(idle(),"close clears inputs")
	frame.queue_free()
	await process_frame
	print("Lantern touch ",checks," checks, ",errors," failures")
	quit(int(errors!=0))
