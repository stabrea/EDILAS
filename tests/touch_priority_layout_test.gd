extends SceneTree
## Full touch routing with isolated synthetic input. The one continuous
## movement stick shares no hit box with any action or flyout row.
const Touch = preload("res://ui/touch.gd")
const PointerWatcher = preload("res://tests/fixtures/pointer_watcher.gd")
var pad := Touch.new()
var failures := 0
var checks := 0
var contacts := {}
var requests:Array[String]=[]

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<=15:printerr("FAIL touch layout ",message)

func send(point:Vector2,index:int,down:bool)->void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=point
	event.pressed=down
	pad._input(event)
	Input.flush_buffered_events()

func finger(id: String, index: int, down: bool) -> void:
	if down:
		var rect:=pad.button_rect(id)
		check(rect.has_area(),"missing "+id)
		if not rect.has_area():return
		contacts[index]=rect.get_center()
	if not contacts.has(index):return
	send(contacts[index],index,down)
	if not down:contacts.erase(index)

func tap(id:String)->void:
	finger(id,9,true)
	finger(id,9,false)

func drag(id: String, index: int) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	var target:=pad.button_rect(id)
	check(target.has_area(),"no drag target "+id)
	event.position = target.get_center()
	pad._input(event)
	Input.flush_buffered_events()

func validate(safe: Rect2, side: float) -> void:
	var seen := pad.visible_ids()
	for id: String in seen:
		var box := pad.button_rect(id)
		check(safe.encloses(box) and box.size.x >= side and box.size.y >= side,"size and inset "+id)
		check(pad._at(box.get_center()) == id and pad._mouse_blocks[id].visible,"hit and mouse routing "+id)
		for other: String in seen:
			if id < other:
				check(not box.grow(7.9).intersects(pad.button_rect(other)),"clear gap "+id+" and "+other)
	for id:String in pad._mouse_blocks:
		if id not in seen:
			check(not pad.button_rect(id).has_area() and not pad._mouse_blocks[id].visible,"no invisible button "+id)

func pointer(point: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.device = InputEvent.DEVICE_ID_EMULATION
		event.pressed = down
		root.push_input(event,true)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func exercise(safe:Rect2,left:bool,percent:int)->void:
	var compact:=safe.size.y==960
	var side:=192. if compact else 108.
	pad.layout_for(safe,compact)
	pad.set_hearth(left,percent,100)
	pad.set_combat(false)
	pad.set_target_count(0)
	validate(safe,side)
	var original:=pad._rects.duplicate()
	check(pad.visible_ids().size()==5 and "draw" in original,"stick and draw weapon in empty field")
	check(pad._has_point(pad._stick) and pad._has_point(pad._stick+Vector2(55,55)),"pointer blocked across inner stick")
	check(not pad._has_point(safe.get_center()),"playfield pointer remains available")
	for axis:Vector2 in [Vector2.RIGHT,Vector2.UP,Vector2(1,1).normalized()]:
		send(pad._stick+axis*pad._reach*.259,6,true)
		check(pad.travel_axis(Vector2.ZERO).is_zero_approx(),"neutral hub preserves dead zone")
		send(pad._stick,6,false)
		send(pad._stick+axis*pad._reach*.261,6,true)
		check(pad.travel_axis(Vector2.ZERO).normalized().dot(axis)>.999,"stick resumes outside dead zone")
		send(pad._stick,6,false)
	pad.set_target_count(1)
	check("interact" in pad.visible_ids() and "next" not in pad.visible_ids(),"one candidate needs no selector")
	var one:=pad._rects.duplicate()
	pad.set_target_count(2)
	validate(safe,side)
	for id:String in one:check(one[id]==pad.button_rect(id),"stable exploration position for "+id)
	finger("right",1,true)
	var before:=requests.size()
	finger("next",2,true)
	check(requests.size()==before+1 and requests.back()=="nearby","multiple candidates open picker once")
	pad.set_target_count(1)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("ed_next") and Input.is_action_pressed("ed_right"),"losing Next preserves movement")
	tap("draw")
	drag("attack",2)
	check(not Input.is_action_pressed("ed_attack"),"removed button cannot become a strike")
	finger("next",2,false)
	validate(safe,side)
	check(pad.button_rect("attack")==one.interact,"primary position unchanged")
	var combat:=pad._rects.duplicate()
	# Guard is unavailable to paired blades. A loadout change must retire
	# the existing hold without interrupting movement or shifting Roll.
	finger("guard",8,true)
	check(Input.is_action_pressed("ed_guard"),"guard held before equipping crescents")
	pad.show_context("dual","")
	Input.flush_buffered_events()
	check("guard" not in pad.visible_ids() and pad.button_rect("guard")==Rect2() and not pad._mouse_blocks.guard.visible,"paired blades have no Guard hit surface")
	check(not Input.is_action_pressed("ed_guard") and Input.is_action_pressed("ed_right"),"weapon change releases guard only")
	for key:String in ["attack","heavy","dodge","page"]:
		check(pad.button_rect(key)==combat[key],"dual keeps "+key)
	drag("dodge",8)
	check(not Input.is_action_pressed("ed_dodge"),"cancelled guard cannot become a roll")
	pad.show_context("sword","")
	check(combat==pad._rects and not Input.is_action_pressed("ed_guard"),"guard returns unpressed")
	finger("guard",8,false)
	finger("heavy",3,true)
	check(Input.is_action_pressed("ed_heavy"),"heavy is a direct combat action")
	tap("page")
	validate(safe,side)
	check(not Input.is_action_pressed("ed_heavy") and Input.is_action_pressed("ed_right"),"flyout releases hidden action")
	finger("heavy",3,false)
	check("close" in pad.visible_ids() and pad._label("close")=="Close skills","More offers Close")
	pad.set_target_count(2)
	validate(safe,side)
	tap("close")
	check(pad._rects==combat,"closing skills restores every combat position")
	for id:String in ["switch","imprint"]:
		tap("page")
		finger(id,3,true)
		check(Input.is_action_pressed("ed_"+id),"More exposes "+id)
		finger(id,3,false)
		check(not Input.is_action_pressed("ed_"+id) and pad._rects==combat,"action releases and closes "+id)
	finger("right",1,false)
	finger("guard",4,true)
	for id: String in ["attack","dodge","up","page","heavy","guard"]:
		drag(id,4)
		check((id=="page" or not Input.is_action_pressed("ed_"+id)) and not pad.hearth_skills,"drag cannot press "+id)
	finger("guard",4,false)
	tap("page")
	tap("sheathe")
	finger("interact",4,true)
	drag("draw",4)
	check(not pad.hearth_combat and not Input.is_action_pressed("ed_interact"),"drag off Use cancels without drawing")
	finger("interact",4,false)
	pad.set_build_mode(true)
	validate(safe,side)
	check(pad._label("next") == "Undo" and "imprint" in pad.visible_ids(),"build Undo and rotate are direct")
	pad.set_build_mode(false)
	pad.set_arena_mode(true)
	validate(safe,side)
	for id: String in ["guard","attack","dodge","heavy","switch","imprint","pause"]:
		check(id in pad.visible_ids(),"arena one-touch "+id)
	pad.set_arena_mode(false)
	pad.set_target_count(0)
	pad.set_active(false)
	pad.set_active(true)
	check(pad._rects==original,"returning to the field restores exploration")

func run() -> void:
	for id: String in pad.action_ids():
		if not InputMap.has_action("ed_"+id):
			InputMap.add_action("ed_"+id)
	root.size=Vector2i(1280,720)
	root.add_child(pad)
	pad.hearth_request.connect(func(id:String)->void: requests.append(id))
	pad.set_active(true)
	var watcher := PointerWatcher.new()
	root.add_child(watcher)
	pad.layout_for(Rect2(0,0,1280,720))
	pointer(pad._stick)
	pointer(pad._stick+Vector2(58,58))
	pointer(pad.button_rect("draw").get_center())
	tap("draw")
	pointer(pad.button_rect("attack").get_center())
	check(watcher.presses==0,"stick center, diagonal and action block emulated pointer")
	pointer(Vector2(640,360))
	check(watcher.presses==1,"free terrain still receives pointer")
	watcher.queue_free()
	for safe:Rect2 in [Rect2(0,0,1280,720),Rect2(70,16,1420,680),Rect2(0,0,1280,960)]:
		for left:bool in [true,false]:
			for percent:int in [95,100,120]:exercise(safe,left,percent)
	pad.queue_free()
	await process_frame
	print("Touch priority layout ",checks," checks, ",failures," failures")
	quit(int(failures != 0))
