extends SceneTree

const Shell = preload("res://ui/shell.gd")
const State = preload("res://core/state.gd")
const Icons = preload("res://icons/icons.gd")
const Vitals = preload("res://ui/vitals.gd")
const Touch = preload("res://ui/touch.gd")
const Game = preload("res://main.gd")
var failed := 0
var checks := 0
var actions: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL vitals ",label)

func _click(button: Button) -> void:
	var pt := button.get_global_rect().get_center()
	for down: bool in [true,false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		press.position = pt
		press.global_position = pt
		root.push_input(press,true)
		await process_frame

func _run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	for item: Array in [[0,100,0,0.0],[100,100,9,1.0],[75,100,7,0.5],[75,100,8,0.0],[31.25,125,2,0.5],[240,210,9,1.0],[-3,100,2,0.0]]:
		check(is_equal_approx(Vitals.fraction(item[0],item[1],item[2],10),item[3]),"fraction "+str(item))
	check(is_equal_approx(Vitals.fraction(18.75,100,1,Vitals.LOAVES),0.5),"partial food")
	check(not Vitals.daylight(359) and Vitals.daylight(360),"sunrise")
	check(Vitals.daylight(1079) and not Vitals.daylight(1080),"sunset")
	check(Vitals.lunar_phase(3,1439)==Vitals.lunar_phase(4,0),"same moon across midnight")
	check(Vitals.lunar_phase(3,1081)==Vitals.lunar_phase(31,1081),"lunar cycle")
	var hud := Shell.new()
	root.add_child(hud)
	hud.setup(Icons.new())
	hud.action.connect(func(id:String)->void: actions.append(id))
	var s := State.new()
	s.bag.berry = 3
	hud.play(1.0,{},false)
	hud.refresh(s,"Haven",Vector2.ZERO,"Go home","","",0.0)
	check(hud._quick_id.is_empty() and hud._fullness==100.0,"legacy record defaults to full")
	check(hud._meal.accessibility_name.contains("Berry"),"preview snack when already full")
	s.flags.fullness_v1 = 57
	s.hp = 73.5
	hud.refresh(s,"Haven",Vector2.ZERO,"Go home","","",0.0)
	check(hud._quick_id=="berry" and hud._meal_art!=null and hud._meal.accessibility_name.contains("Berry"),"preview chosen snack")
	check(hud._held.accessibility_name.contains("74/100") and hud._meal.accessibility_name.contains("57%"),"readable numbers")
	await process_frame
	await _click(hud._meal)
	await _click(hud._held)
	check(actions==["eat_quick","inventory"] and s.count("berry")==3,"distinct dispatch, HUD never debits")
	var touch := Touch.new()
	for factor: float in [1.0,1.5,2.0]:
		hud.play(factor,{},true)
		for safe: Rect2 in [Rect2(0,0,1280,720),Rect2(75,30,1410,620),Rect2(18,12,960,960)]:
			hud._layout_in(safe)
			touch.layout_for(safe)
			check(safe.encloses(hud._status) and safe.encloses(hud._region),"safe top panels")
			check(not hud._meal.get_rect().intersects(hud._held.get_rect()),"separate food and held targets")
			check(hud._meal.size.x>=108 and hud._meal.size.y>=108,"touch snack area")
			for id: String in touch.visible_ids():
				check(not touch.button_rect(id).intersects(hud._meal.get_rect()),"clear touch "+id)
	var small := Rect2(0,0,1280,960)
	hud._layout_compact(small,4.0)
	check(hud._meal.size==Vector2(192,192),"compact touch target")
	check(not hud._meal.get_rect().intersects(hud._prompt.get_rect()),"compact prompt clear")
	check(not hud._meal.get_rect().intersects(hud._task.get_rect()),"compact objective clear")
	await _click(hud._meal)
	check(actions.size()==3 and actions.back()=="eat_quick","compact tap")
	hud.show_title(false,1.0)
	check(not hud._meal.visible and not hud._held.visible,"no title interception")
	touch.free()
	hud.queue_free()
	await process_frame
	var game := Game.new()
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	await process_frame
	game.session.begin(1,582,1)
	game._activate()
	game.set_physics_process(false)
	game.set_process(false)
	game.s.hp = 48.5
	game.s.flags.fullness_v1 = 39.0
	game._render(0.0)
	await process_frame
	check(game.hud._quick_id=="berry" and game.s.count("berry")==3,"first in-game snack")
	await _click(game.hud._meal)
	check(game.s.hp==52.5 and game.s.flags.fullness_v1==49.0 and game.s.count("berry")==2,"one tap nourishes and heals")
	await _click(game.hud._meal)
	check(game.s.count("berry")==2,"double tap cannot spend a second snack")
	var restored := game.archive.read_slot(1)
	check(restored and restored.hp==52.5 and restored.count("berry")==2 and restored.flags.fullness_v1==49.0,"snack saved once")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Vitals ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
