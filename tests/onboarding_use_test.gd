extends SceneTree
## The overlay receives viewport touches. Only the isolated QA archive may be used.
const Game = preload("res://main.gd")
const LABELS := {"switch":"Swap","imprint":"Mark","next":"Next"}
var game := Game.new()
var checks := 0
var failures := 0
var lessons := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL onboarding ",label)

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	# Combat polls just-pressed actions on physics ticks, Next routes immediately.
	await physics_frame
	await physics_frame
	await process_frame
	await process_frame

func tap(id: String) -> void:
	var box := game.touch.button_rect(id)
	check(game.touch.is_visible_in_tree() and box.has_area(),"visible touch control "+id)
	if not box.has_area():
		return
	for down: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 1
		event.position = box.get_center()
		event.pressed = down
		root.push_input(event,true)
		Input.flush_buffered_events()
		await settle()

func move_to(point: Vector2) -> void:
	var s := game.s
	s.facing = s.pos.direction_to(point)
	s.pos = Game.Session.Body.move_safe(s,s.pos,point-s.pos)
	check(s.pos.distance_to(point)<0.001,"walk to "+str(point))

func hints(enabled: bool) -> void:
	await tap("pause")
	game._select("page:settings")
	game._select("settings_tab:Play")
	await settle()
	var toggle: Button
	for button: Button in game.folio.rows:
		if button.get_meta("id","") == "hints":
			toggle = button
	check(is_instance_valid(toggle),"Travel hints in Play settings")
	if toggle:
		toggle.pressed.emit()
	check(game.s.flags.get("hints",true)==enabled,"Travel hints set to "+str(enabled))
	game._select("close")
	await settle()

func reload_record(enabled: bool) -> void:
	check(game.save(false),"save lessons "+game.archive.error)
	var prior := game.s
	game._load_main_record(1)
	await settle()
	check(game.s!=prior and game.s.slot==1,"restore a fresh state from disk")
	check(game.s.flags.get("hints",true)==enabled,"Travel hints setting survives reload")
	for id: String in LABELS:
		check(game.s.flags.get("learned_control_"+id,false)==lessons.has(id),"stored lesson state for "+id)

func lesson(id: String, first: bool) -> void:
	var title: String = LABELS[id]
	var flag := "learned_control_"+id
	var enabled: bool = game.s.flags.get("hints",true)
	var before := game.s.weapon
	await tap(id)
	if id=="switch":
		check(game.s.weapon!=before,"Swap changed held weapon")
	var label := game.hud._text
	var visible_tip := label.is_visible_in_tree() and label.text.begins_with(title+" ")
	check(game.s.flags.get(flag,false)==enabled,"lesson recorded only when enabled for "+title)
	check(visible_tip==first,"first use only for "+title+" (HUD: "+label.text+")")
	if first:
		lessons[id] = label.text
		print(title," first touch: ",label.text)
		check(not game.paused() and label.text.length()>title.length()+12,"non-modal explanation for "+title)
		match id:
			"switch": check(label.text.contains("weapon"),"Swap explains weapon switching")
			"imprint": check(label.text.contains("Field magic"),"Mark points to an available starting skill")
			"next": check(label.text.contains("Use"),"Next explains Use")
		# Let the HUD expire the lesson without waiting several real seconds.
		game._render(5.0)
		check(not label.visible or label.text!=lessons[id],"lesson expires for "+title)
	elif lessons.has(id):
		check(not game.hud._queue.has(lessons[id]),"no queued repeat of "+title)

func selected(id: String, prompt: String, counter: String, goal: String, waypoint: String) -> void:
	var label := game.hud._prompt
	var marks := game.field._marker_layout()
	var anchor := game.session.world.lookup(id)
	var point := game.field.interaction_point(anchor)
	print(game.s.pos," ",game.target.get("id","")," ",label.text," ",marks)
	check(game.target.get("id")==id and game.field._target==anchor,"selected object matches "+id)
	check(label.is_visible_in_tree() and label.text.begins_with("Use") and label.text.contains(prompt),"Use prompt names "+id)
	check(label.text.ends_with(counter) and label.accessibility_name==label.text,"target index and accessible name "+id)
	check(marks.has("selected") and point.is_equal_approx(marks.selected),"selection marker follows "+id)
	check(game.field._destination.get("id")==goal and marks.get("label")==waypoint,"objective label stays on "+goal)
	check(marks.has("foot") and game.field.interaction_point(game.session.world.lookup(goal)).is_equal_approx(marks.foot),"waypoint position for "+goal)
	check(marks.get("combined")==(id==goal),"selection joins only its own destination "+id)
	check(root.get_visible_rect().has_point(point) and marks.has("rect") and root.get_visible_rect().encloses(marks.rect),"target and waypoint in view "+id)

func run() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	root.size = Vector2i(1280,720)
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	await settle()
	check(game.archive._directory.begins_with("user://test_"),"private test archive")
	game.session.begin(1,1927,0)
	game._activate()
	await settle()
	check(game.s.trade({},{"dagger":1}),"second weapon for Swap")
	move_to(Vector2(0,2))
	move_to(Vector2(-4,2))
	move_to(Vector2(-4,2.15))
	await settle()
	selected("home","Farmhouse","1/3","home","Farmhouse")
	await hints(false)
	await reload_record(false)
	await tap("page")
	await lesson("switch",false)
	await lesson("imprint",false)
	await tap("page")
	await lesson("next",false)
	selected("workbench","Joiner’s bench","2/3","home","Farmhouse")
	await hints(true)
	await tap("page")
	await lesson("switch",true)
	await lesson("switch",false)
	await lesson("imprint",true)
	await lesson("imprint",false)
	await tap("page")
	await lesson("next",true)
	selected("workbench","Joiner’s bench","2/3","home","Farmhouse")
	await tap("interact")
	check(game.stack==["craft:recipes:workbench"] and game.folio.visible,"Use opens highlighted bench recipes")
	check(game.field._marker_layout().is_empty(),"no marker over a menu")
	game._select("close")
	await settle()
	await reload_record(true)
	selected("home","Farmhouse","1/3","home","Farmhouse")
	await tap("page")
	await lesson("switch",false)
	await lesson("imprint",false)
	await tap("page")
	await lesson("next",false)
	selected("workbench","Joiner’s bench","2/3","home","Farmhouse")
	await lesson("next",false)
	selected("lily","Lily","3/3","home","Farmhouse")
	await lesson("next",false)
	selected("home","Farmhouse","1/3","home","Farmhouse")
	await tap("interact")
	check(game.s.mode=="room" and game.s.place=="home","Use enters the farmhouse")
	check(not game.touch.button_rect("next").has_area(),"Next hides with a single target")
	move_to(Vector2(0,-3))
	move_to(Vector2(2.1,-3))
	await settle()
	selected("hearth","Hearth","1/2","hearth","Hearth")
	await tap("interact")
	check(game.stack==["story:ember"] and game.s.story.get("ember",false),"Use collects the Spirit Ember")
	game._select("close")
	await settle()
	move_to(Vector2(0,-3))
	move_to(Vector2(0,3))
	await settle()
	await tap("interact")
	check(game.s.mode=="field","exit via Use")
	move_to(Vector2(0,2.15))
	move_to(Vector2(0,0))
	move_to(Vector2(3,0))
	move_to(Vector2(3,-1))
	await settle()
	selected("well","Haven’s well","1/2","well","Well")
	check(game.touch._use_icon=="waystone" and game.hud._task.text.contains("well"),"well icon and active quest")
	await tap("interact")
	check(game.stack==["story:water"] and game.s.story.get("water",false),"Use collects Purified Water")
	# A different journey gets its own lessons even within the same session.
	game._select("close")
	game.session.begin(2,1927,0)
	game._activate()
	await settle()
	await tap("page")
	await tap("switch")
	check(game.hud._text.is_visible_in_tree() and game.hud._text.text==lessons.get("switch"),"new record teaches Swap")
	await tap("imprint")
	check(game.hud._text.is_visible_in_tree() and game.hud._text.text==lessons.get("imprint"),"a quick Mark tap shows its lesson")
	game._render(5.0)
	var interrupted: String = lessons.get("switch","")
	check(not game.hud._text.visible or game.hud._text.text!=interrupted,"interrupted Swap hint stays dismissed after Mark expires")
	check(not game.hud._queue.has(interrupted),"interrupted Swap hint is not queued for replay")
	await game.music.shutdown()
	game.queue_free()
	await create_timer(0.3).timeout
	print("Onboarding ",checks," checks, ",failures," failures")
	quit(int(failures>0))
