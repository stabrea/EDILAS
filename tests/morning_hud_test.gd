extends SceneTree
## In-memory HUD and survey. No journey archive or live record access.
const Shell = preload("res://ui/shell.gd")
const Session = preload("res://core/session.gd")
const Icons = preload("res://icons/icons.gd")
const Touch = preload("res://ui/touch.gd")
const GOAL := "Greet a neighbor  ·  South road   ·   25m"
var hud := Shell.new()
var session := Session.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL morning HUD ",message)

func refresh(warning: String = "", dt: float = 0.01, goal: String = GOAL) -> void:
	hud.refresh(session.s,"Haven",Vector2(120,0),goal,"Use  Garrett",warning,dt)

func expect_field(label: String, warning: String = "") -> void:
	refresh(warning)
	check(hud._held.visible and hud.hearth.pack.visible and hud.hearth.pause.visible and
		not hud._ribbon.visible and not hud._prompt.visible and hud._task.visible,label)
	check(hud._alert.visible==(not warning.is_empty()),label+" alert priority")

func _run() -> void:
	root.add_child(hud)
	hud.setup(Icons.new())
	session.begin(1,1927,1,null,false)
	var s := session.s
	s.minute = 445
	hud.play(1.5,{},true)
	expect_field("same mobile layout without morning flag")
	s.flags.haven_day = s.day
	var saved := var_to_bytes([s.flags,s.battle,s.bag])
	refresh()
	await process_frame
	refresh()
	check(hud._held.visible and not hud._meal.visible and not hud._ribbon.visible,"calm morning hides quick snack and clock overlay")
	check(hud.hearth._clock_line.contains("07:25") and hud._task.text.contains("25m") and hud._task.accessibility_name==GOAL and hud._prompt.text.contains("Garrett") and not hud._prompt.visible,"peek time, distance and full target remain accessible")
	check(hud._status.size.y<=110 and hud._status.size.x<450,"one compact portrait and vitals "+str(hud._status))
	check(saved==var_to_bytes([s.flags,s.battle,s.bag]),"display leaves journey untouched")
	var pad := Touch.new()
	for scale_ui: float in [1.0,1.5,2.0]:
		hud.play(scale_ui,{},true)
		hud.teach("The hammer rings in Garrett's forge.")
		refresh()
		for safe: Rect2 in [Rect2(0,0,1280,720),Rect2(65,22,1400,660),Rect2(0,0,960,960)]:
			pad.layout_for(safe)
			hud._layout_in(safe)
			var map := hud.relief.frame(hud._region,safe.end,true)
			check(safe.encloses(hud._status) and safe.encloses(hud._task.get_rect()) and not hud._status.intersects(hud._task.get_rect()),"objective fits "+str([safe,hud._status,hud._task.get_rect()]))
			check(map.has_area() and safe.encloses(map) and not map.intersects(hud._status) and not map.intersects(hud._text.get_rect()),"survey stays clear "+str([map,hud._status,hud._text.get_rect()]))
			check(not hud._text.get_rect().intersects(hud._status) and hud._task.get_line_count()==hud._task.get_visible_line_count(),"teaching text and goal readable "+str([hud._task.get_rect(),hud._text.get_rect()]))
			for id: String in pad.visible_ids():
				check(not pad.button_rect(id).intersects(hud._task.get_rect()) and not pad.button_rect(id).intersects(map),"map and objective clear "+id)
	pad.free()
	hud.play(1.5,{},true)
	refresh("",6)
	hud.size = Vector2(1280,720)
	hud._layout()
	hud.relief.sync(s,session.world,"home",hud._region,true,true,true,hud._text)
	var lens := hud.relief.get_global_rect()
	check(hud.relief.visible,"map remains available")
	var finger := InputEventScreenTouch.new()
	finger.index = 2
	finger.position = lens.get_center()
	finger.pressed = true
	root.push_input(finger,true)
	hud.relief._process(0.4)
	check(hud.relief._enlarged and hud.relief.size.x>lens.size.x,"hold enlarges")
	finger.pressed = false
	root.push_input(finger,true)
	check(not hud.relief._enlarged and hud.relief.get_global_rect()==lens,"release returns")
	for down: bool in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = hud._held.get_global_rect().get_center()
		mouse.pressed = down
		root.push_input(mouse,true)
		await process_frame
	expect_field("press portrait for vitals")
	check(hud._meal.visible and hud.hearth._peek,"time, stats and snack on demand")
	refresh("",5.1)
	check(not hud._meal.visible and not hud.hearth._peek,"temporary reveal ends")
	hud._layout_compact(Rect2(0,0,1280,960),4)
	check(hud._notice_buttons[0].visible and not hud._notice_buttons[0].get_rect().intersects(hud._status) and not hud._prompt.visible,"compact notice detail and prompt clear")
	s.battle.aggro = true
	expect_field("combat")
	check(hud.hearth._fed,"combat reveals fullness")
	s.battle.aggro = false
	s.hp = s.max_hp*0.5
	expect_field("low health")
	check(hud._meal.visible,"low HP restores snack")
	s.hp = s.max_hp
	s.flags.fullness_v1 = 21
	expect_field("hunger")
	check(hud._meal.visible and hud.hearth._fed,"hunger reveals snack and fullness")
	s.flags.fullness_v1 = 100
	expect_field("alert","Seek shelter")
	s.mode = "room"
	refresh("",0,"")
	check(hud._held.visible and not hud._task.visible and not hud._notice_buttons[0].visible and hud.hearth._clock_line.contains("07:25"),"no phantom goal, still has time")
	s.mode = "dungeon"
	expect_field("dungeon")
	s.mode = "field"
	s.day+=1
	expect_field("tomorrow")
	s.day = 0
	s.flags.haven_day = 0
	expect_field("zero day cannot activate")
	s.day = 2
	s.flags.haven_day = 2
	hud.play(1.0,{},false)
	refresh()
	check(hud._ribbon.visible and hud._tool_scroll.visible and not hud.hearth.pack.visible and not hud.hearth.pause.visible,"desktop keeps actions without duplicate touch controls")
	hud.show_title(false,1.0)
	check(not hud._ribbon.visible and not hud._held.visible,"title clear")
	hud.queue_free()
	await process_frame
	print("Morning HUD ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
