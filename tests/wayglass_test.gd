extends SceneTree
## Device-only checks. Never read, write or migrate a real record.
const Glass = preload("res://ui/wayglass.gd")
const State = preload("res://core/state.gd")
const ROUTES := [
	"go:expedition:routes","go:school:campus","go:family:home","go:stable:yard",
	"go:covenant:record","go:mark:lessons","go:science:desk","go:root:guide",
	"go:social:town","go:story:journal","go:craft:bag","do:map"]
var checks := 0
var errors := 0
var chosen: Array[String] = []
var dismissals := 0
var device := Glass.new()
var capture := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and OS.get_user_data_dir().contains("EDILAS_QA_") and DisplayServer.get_name()!="headless"
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL Wayglass ", label)
		errors+=1

func settle(n: int = 4) -> void:
	for i in n: await process_frame

func shot(name: String) -> void:
	if not capture: return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://evidence/wayglass-"+name+".png")==OK,"snapshot")

func click(b: Button) -> void:
	var center := b.get_global_rect().get_center()
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = center
		e.pressed = down
		root.push_input(e,true)
		await process_frame

func inspect(frame: Rect2, ratio: float, scale_ui: float) -> void:
	var initial := State.new()
	initial.minute = 367
	initial.weather = "snow"
	initial.day = 25
	device.present(initial,scale_ui,true,false)
	device.arrange(frame,ratio)
	await settle()
	check(frame.encloses(device.frame),"safe bounds "+str([frame,device.frame]))
	check(device.frame.encloses(device.back.get_rect()),"back in reach")
	check(device.scroll.size.y>=ratio*48,"list remains usable")
	check(device.back.size.y>=ratio*48,"back button size")
	check(device.clock_text=="06:07" and device.weather_text=="Winter 4  ·  Snow","calendar")
	if scale_ui<=1.5:
		check(device._columns==4,"standard home screen and dock")
		check(device.scroll.get_rect().grow(1).encloses(device.rows.back().get_global_rect()),"full dock visible "+str([device.scroll.get_rect(),device.rows.back().get_global_rect()]))
	var before := Rect2()
	for i: int in device.rows.size():
		var b := device.rows[i]
		var rect := b.get_global_rect()
		check(b.size.x>=48*ratio and b.size.y>=48*ratio,"finger size "+str([b.size,ratio]))
		check(rect.position.x>=device.scroll.position.x and rect.end.x<=device.scroll.get_rect().end.x+1,"horizontal range "+str([device.scroll.get_rect(),rect]))
		check(not before.intersects(rect),"spacing")
		for neighbor: NodePath in [b.focus_neighbor_left,b.focus_neighbor_right,b.focus_neighbor_bottom,b.focus_neighbor_top]:
			check(b.get_node_or_null(neighbor)!=null,"controller focus")
		check(not b.accessibility_name.is_empty() and not b.accessibility_description.is_empty(),"spoken name")
		before = rect
	device.rows.back().grab_focus()
	await settle()
	check(device.scroll.get_global_rect().has_point(device.rows.back().get_global_rect().get_center()),"map reachable")
	check(not device.back.get_rect().intersects(device.scroll.get_rect()),"separate back")
	device.close()

func run() -> void:
	if not InputMap.has_action("ed_pause"): InputMap.add_action("ed_pause")
	var s := State.new()
	root.add_child(device)
	device.action.connect(func(route: String) -> void: chosen.append(route))
	device.dismissed.connect(func() -> void: dismissals+=1)
	check(not device.visible,"closed by default")
	var before := var_to_bytes([s.bag,s.flags,s.elapsed,s.day,s.minute,s.weather,s.story,s.level])
	device.present(s)
	await settle()
	check(device.visible and device.rows.size()==12,"twelve apps")
	check(device.rows[0].has_focus(),"entry focus")
	check(device.clock_text=="08:00" and device.weather_text=="Spring 1  ·  Clear","calendar starts in spring")
	await shot("clear")
	for i: int in 12:
		var b := device.rows[i]
		device.scroll.ensure_control_visible(b)
		await settle(2)
		check(device._art.get_icon(Glass.APPS[i][1])!=null,"atlas "+str(i))
		await click(b)
		check(chosen.size()==i+1 and chosen.back()==ROUTES[i],"one action "+str(i))
	check(before==var_to_bytes([s.bag,s.flags,s.elapsed,s.day,s.minute,s.weather,s.story,s.level]),"no simulation changes")
	await click(device.back)
	check(dismissals==1,"back")
	device.close()
	var key := InputEventKey.new()
	key.keycode=KEY_7
	key.pressed=true
	check(not device.shortcut(key),"closed ignores keys")
	s.weather="rain"
	s.minute=1273
	device.present(s,1.5,true)
	await settle()
	check(device.rows.back().has_focus(),"resume on last app")
	await shot("rain")
	check(device.shortcut(key) and chosen.back()=="go:science:desk","number shortcut")
	check(not device._touch and not device._pad,"number hints for keyboard")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	check(not device.shortcut(touch) and device._touch,"touch owns button focus and hides keyboard hints")
	var page := InputEventJoypadButton.new()
	page.button_index=JOY_BUTTON_LEFT_SHOULDER
	page.pressed=true
	var at := device._focus
	check(device.shortcut(page) and device._focus<at and device.rows[device._focus].has_focus(),"controller shoulder")
	check(device._pad and not device._touch,"controller hides keyboard hints")
	for i in 4:
		device.shortcut(page)
		await process_frame
	check(device.rows[0].has_focus(),"controller reaches first app")
	page.button_index = JOY_BUTTON_RIGHT_SHOULDER
	for i in 4:
		device.shortcut(page)
		await process_frame
	check(device.rows.back().has_focus(),"controller reaches last app")
	key.keycode=KEY_ESCAPE
	check(device.shortcut(key) and dismissals==2,"Escape dismisses once")
	device.close()
	for sample: Array in [[Rect2(0,0,1280,720),1.0,1.0],[Rect2(0,0,1680,720),1.5,1.5],
			[Rect2(36,28,1200,1092),1.55,2.0],[Rect2(0,0,1280,960),4.0,2.0],
			[Rect2(32,22,665,1190),2.5,2.0],[Rect2(64,20,1000,645),1.5,2.0]]:
		await inspect(sample[0],sample[1],sample[2])
	device.queue_free()
	await process_frame
	print("Wayglass ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
