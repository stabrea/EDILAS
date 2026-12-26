extends SceneTree
## Full input-pipeline checks use a private test save directory.
const Game = preload("res://main.gd")
const Controls = preload("res://ui/controls.gd")
var g := Game.new()
var failures := 0
var checks := 0
var fingers := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL touch game ",label)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_run.call_deferred()

func frames(n: int = 6) -> void:
	for i: int in n:
		await process_frame

func finger(id: String, down: bool, index: int = 1) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	if down:
		var box:=g.touch.button_rect(id)
		check(g.touch.is_visible_in_tree() and box.has_area(),"touchable "+id)
		fingers[index]=box.get_center()
	e.position=fingers[index]
	if not down:fingers.erase(index)
	root.push_input(e,true)
	Input.flush_buffered_events()

func click(button: Button, touch: bool = false) -> void:
	var spot := button.get_global_rect().get_center()
	for down: bool in [true,false]:
		if touch:
			var tap := InputEventScreenTouch.new()
			tap.index = 0
			tap.position = spot
			tap.pressed = down
			root.push_input(tap,true)
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = spot
			event.global_position = spot
			event.pressed = down
			root.push_input(event,true)
		await frames(1)
	await frames(4)

func menu_tap(id: String, label: String) -> bool:
	for button: Button in g.folio.rows:
		if button.get_meta("id","") != id:
			continue
		g.folio.scroll.ensure_control_visible(button)
		await frames(2)
		var spot := button.get_global_rect().get_center()
		check(button.is_visible_in_tree() and not button.disabled and g.folio.scroll.get_global_rect().has_point(spot),"reachable menu entry "+label)
		check(button.accessibility_name == label and button.size.y >= 48,"named touch target "+label)
		await click(button,true)
		return true
	check(false,"missing menu entry "+label)
	return false

func mobile_routes() -> void:
	# Enter via Pause and tap the actual rows. No direct dispatch to a destination.
	var more:=g.folio.book.find_child("More",true,false) as Button
	check(is_instance_valid(more) and more.is_visible_in_tree(),"additional pause choices visible")
	if more:
		await click(more,true)
		check(g.folio.scroll.scroll_vertical>0 and more.text=="Main","More shows additional choices")
	if await menu_tap("go:root:wayglass","Wayglass"):
		check(g.stack == ["root:pause","root:wayglass"] and g.wayglass.visible,"Pause opens Wayglass")
		g._back()
		await frames()
	if not await menu_tap("page:systems","Your life here"):
		return
	check(g.stack == ["root:pause","root:systems"],"Pause opens Your life here")
	if g.stack != ["root:pause","root:systems"]:
		return
	var routes := {"inventory":"craft:bag","gear":"combat:gear","craft":"craft:recipes",
		"build":"craft:build","journal":"story:journal","mark":"mark:sheet","map":"map"}
	for action: String in routes:
		var target: String = routes[action]
		var label := "Surveyed map" if action == "map" else action.capitalize()
		check(g._keys[action] == "Pause > Your life here > "+label,"touch hint matches visible entry "+label)
		if not await menu_tap("do:map" if action == "map" else "go:"+target,label):
			continue
		if action == "map":
			check(g.atlas.visible and not g.folio.visible and not g.touch.visible,"map owns input after menu selection")
		else:
			check(g.stack.back() == target and g.folio.visible and g.folio._last == target,"opens "+label)
			g._back()
			await frames()
			check(g.stack.back() == "root:systems","Back returns to Your life here from "+label)

func desktop_toolbar() -> void:
	g.touch_platform = false
	g.controls.touch = false
	g._apply()
	await frames()
	g.set_process(false)
	var narrow := Rect2(380,30,520,620)
	g.hud._layout_in(narrow)
	await frames()
	check(not g.touch.visible and g.hud._tool_scroll.visible,"desktop retains toolbar")
	check(narrow.encloses(g.hud._tool_scroll.get_rect()),"narrow desktop toolbar stays in safe area")
	check(g.hud._tool_next.visible and narrow.encloses(g.hud._tool_next.get_rect()),"narrow toolbar has accessible next arrow")
	await click(g.hud._tool_next)
	check(g.hud._tool_scroll.scroll_horizontal > 0,"next arrow scrolls narrow toolbar")
	check(g.stack.is_empty(),"next arrow does not activate gameplay action")
	g.hud._tool_scroll.ensure_control_visible(g.hud._buttons.back())
	await frames()
	await click(g.hud._buttons.back())
	check(g.stack == ["root:pause"],"last toolbar action can be activated after scrolling")
	g._resume()
	var tiny := Rect2(50,50,320,240)
	g.hud._layout_in(tiny)
	check(tiny.encloses(g.hud._tool_scroll.get_rect()) and tiny.encloses(g.hud._tool_next.get_rect()),"minimum safe area contains desktop toolbar")
	g.touch_platform = true
	g.controls.touch = true
	g._apply()
	g.set_process(true)
	await frames()

func _run() -> void:
	var prefs := Controls.new()
	prefs.path = "user://touch_preferences_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	prefs.load_config(false)
	check(is_equal_approx(prefs.text_scale,1.0),"desktop default unchanged")
	prefs.load_config(true)
	check(is_equal_approx(prefs.text_scale,1.5),"new mobile default")
	var config := ConfigFile.new()
	config.set_value("audio","music",0.3)
	check(config.save(prefs.path) == OK,"isolated preference fixture")
	prefs.load_config(true)
	check(is_equal_approx(prefs.text_scale,1.5),"missing saved scale uses mobile default")
	config.set_value("view","scale",1.0)
	check(config.save(prefs.path) == OK,"write explicit preference")
	prefs.load_config(true)
	check(is_equal_approx(prefs.text_scale,1.0),"existing smaller preference honored")
	config.set_value("view","scale",2.0)
	check(config.save(prefs.path) == OK,"write larger preference")
	prefs.load_config(true)
	check(is_equal_approx(prefs.text_scale,2.0),"existing larger preference honored")
	DirAccess.remove_absolute(prefs.path)
	g.testing = true
	g.touch_platform = true
	root.add_child(g)
	await frames()
	check(not g.touch.visible,"title touch overlay hidden")
	check(is_equal_approx(g.controls.text_scale,1.5),"mobile uses a larger fresh-install default")
	var key_page: Dictionary = g.pages.make(null,"keys")
	check(key_page.body.begins_with("Touch") and not key_page.body.contains("Mouse click"),"settings prioritizes touch instructions")
	check(key_page.rows.size() > 0 and key_page.rows[0].id == "page:keys_keyboard","keyboard bindings remain explicitly available")
	g._open("root:keys")
	await frames()
	var binding_button: Button = null
	for entry: Button in g.folio.rows:
		if entry.get_meta("id","") == "page:keys_keyboard": binding_button = entry
	check(binding_button != null,"touch can find keyboard bindings")
	if binding_button:
		await click(binding_button,true)
		check(not g.stack.is_empty() and g.stack.back() == "root:keys_keyboard","touch opens optional keyboard bindings")
	g._resume()
	g._open("root:settings")
	await frames()
	var settings_ids: Array = g.folio.rows.map(func(b: Button) -> String: return b.get_meta("id"))
	check(settings_ids.has("font") and not settings_ids.has("page:keys") and g.folio.book.find_child("Controls",true,false) != null,"mobile settings use a dedicated Controls tab")
	g._root("font")
	await frames()
	check(is_equal_approx(g.controls.text_scale,2.0),"mobile font setting cycles")
	var saved := ConfigFile.new()
	check(saved.load(g.controls.path) == OK and is_equal_approx(float(saved.get_value("view","scale",0.0)),2.0),"mobile font setting persists")
	g.controls.text_scale = 1.5
	g._settings()
	g._show()
	await frames()
	var original_size := g.folio.size
	for view: Vector2 in [Vector2(1600,720),Vector2(1280,960)]:
		g.folio.size = view
		g.folio._resize()
		check(Rect2(Vector2.ZERO,view).encloses(g.folio.book.get_rect()),"settings panel remains in resized viewport")
	g.folio.size = original_size
	g._resume()
	g.session.begin(1,1927,0)
	g._activate()
	await frames()
	check(g.touch.visible,"gameplay touch overlay visible")
	for safe: Rect2 in [Rect2(75,30,1130,620),Rect2(240,30,800,620),Rect2(50,50,320,240)]:
		g.hud._layout_in(safe)
		g.touch.layout_for(safe)
		check(not g.hud._tool_scroll.visible and not g.hud._tool_next.visible and not g.hud._tool_prev.visible,"mobile toolbar and arrows hidden")
		for id: String in g.touch.visible_ids():
			check(safe.encloses(g.touch.button_rect(id)),"touch stays inside safe inset "+id)
		for b:Button in [g.hud.hearth.pause,g.hud.hearth.pack]:
			check(b.is_visible_in_tree() and b.get_global_rect().has_area() and safe.encloses(b.get_global_rect()),"visible HUD action in safe bounds")
			check(b.accessibility_name in ["Pause","Pack"],"HUD action named "+b.accessibility_name)
		check(not g.touch.button_rect("pause").has_area(),"no duplicate pause button on movement pad")
	g.touch._relayout()
	await desktop_toolbar()
	check(g.controls.touch and g._keys.interact == "Use" and g._keys.attack == "Strike","mobile prompts")
	g._open("story:intro")
	await frames()
	check(g.folio.book.has_method("pages_left") and g.folio.book.pages_left()>0,"story appears in short pages")
	var proceed:=g.folio.book.find_child("Continue",true,false) as Button
	check(is_instance_valid(proceed) and proceed.is_visible_in_tree() and proceed.accessibility_name=="Continue","touch instructions visible on action")
	if proceed:
		var remaining:int=g.folio.book.pages_left()
		await click(proceed,true)
		check(g.folio.book.pages_left()==remaining-1 and g.stack==["story:intro"],"one tap advances one beat")
	check(not g.folio.footer.is_visible_in_tree() and g.folio.footer.text.contains("Tap") and g.folio.footer.text.contains("Swipe"),"story keeps touch hints off the scene")
	check(is_equal_approx(g.folio.font_scale,1.5),"story text uses mobile scale")
	var keyboard := InputEventKey.new()
	keyboard.keycode = KEY_SHIFT
	keyboard.pressed = true
	g._input(keyboard)
	check(g.folio.footer.text.contains("Up / Down"),"keyboard instructions restored")
	var tapped := InputEventScreenTouch.new()
	tapped.pressed = true
	g._input(tapped)
	check(g.folio.footer.text.contains("Tap"),"touch instructions restored")
	g.folio.message("Important receipt")
	g._input(keyboard)
	check(g.folio.footer.text == "Important receipt","input change preserves receipt")
	g._input(tapped)
	g._resume()
	await frames()
	var start: Vector2 = g.s.pos
	var input_key := InputEventKey.new()
	input_key.keycode = KEY_SHIFT
	input_key.pressed = true
	root.push_input(input_key,true)
	await frames(2)
	check(not g.controls.touch and g._keys.interact != "Use","viewport keyboard selects keyboard labels")
	finger("right",true)
	await frames(2)
	check(g.controls.touch and g._keys.interact == "Use" and g._keys.next == "Next","overlay touch restores active touch labels")
	await frames(22)
	finger("right",false)
	await frames()
	check(g.s.pos.distance_to(start) > 0.1,"touch moves player")
	g.s.pos = Vector2.ZERO
	g._target()
	check(g.targets.size() == 1 and not g.touch.button_rect("next").has_area(),"Next is hidden for a single nearby target")
	# The bench and fire are three tiles apart. Their midpoint is in reach of both.
	var bench := Vector2(g.session.world.lookup("workbench").p)
	var fire := Vector2(g.session.world.lookup("campfire").p)
	g.s.pos = bench.lerp(fire,0.5)
	g._target()
	await frames(2)
	check(g.targets.size() >= 2 and g.touch.button_rect("next").has_area(),"Next appears with multiple nearby targets")
	var previous_target: Dictionary = g.target
	var before_context:=g.touch.hearth_label
	var prior_choice: int = g._choice
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	pad.pressed = true
	root.push_input(pad,true)
	await frames(2)
	check(g.controls.gamepad and not g.controls.touch, "viewport controller selects controller labels")
	finger("next",true,9)
	await frames(2)
	finger("next",false,9)
	await frames(2)
	check(g.controls.touch and g._keys.interact == "Use", "overlay action restores touch prompts")
	var panel:=g.nearby
	check(panel.is_visible_in_tree() and panel.index==prior_choice and panel.items[panel.index].anchor==previous_target,"Next opens on the exact current target")
	if panel.visible:
		var step:=panel.find_child("NextTarget",true,false) as Button
		check(step.accessibility_name=="Next target","explicit target cycling action")
		await click(step,true)
		check(panel.index==prior_choice+1 and panel.items[panel.index].anchor!=previous_target,"Next target advances once")
		check(panel.confirm.accessibility_name==panel.items[panel.index].action and panel.confirm.text==panel.confirm.accessibility_name,"confirmation names selected action")
		await click(panel.find_child("Cancel",true,false) as Button,true)
		check(g._choice==prior_choice and g.target==previous_target and not g.paused(),"cancel does not change the target")
		check(g.touch.hearth_label==before_context and g.touch._mouse_blocks.interact.accessibility_name==before_context,"visible action and accessible label restored")
	check(g.hud._prompt.accessibility_name == g.hud._prompt.text and g.hud._prompt.text.contains("1/"),"accessible prompt names the retained candidate")
	# A changed position while a chooser is open must never use an unrelated item.
	finger("next",true,9)
	finger("next",false,9)
	await frames()
	check(panel.is_visible_in_tree(),"open chooser for stale selection")
	if panel.visible:
		g.s.pos=Vector2.ZERO
		await click(panel.confirm,true)
		check(not g.paused() and not panel.visible and g.target!=previous_target,"stale selection dismissed without interaction")
	finger("draw",true,3)
	await frames(2)
	finger("draw",false,3)
	await frames(2)
	check(g.touch.hearth_combat and not Input.is_action_pressed("ed_attack"),"drawing only prepares combat")
	finger("attack",true,4)
	await frames(2)
	check(Input.is_action_pressed("ed_attack"),"touch attack held")
	await click(g.hud.hearth.pause,true)
	check(g.stack == ["root:pause"],"touch opens pause")
	check(not g.touch.visible and not Input.is_action_pressed("ed_attack"),"menu releases held touch actions")
	finger("attack",false,4)
	await mobile_routes()
	g._resume()
	await frames()
	check(g.touch.visible,"touch returns after map")
	g.build = "wood"
	await frames(2)
	finger("right",true,8)
	await frames(2)
	check(Input.is_action_pressed("ed_right"),"build touch held")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check(not Input.is_action_pressed("ed_right") and not g.touch.visible,"focus loss releases build touch")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames(2)
	check(g.touch.visible,"touch returns after focus")
	var dir: String = g.archive._directory
	var config_path: String = g.controls.path
	await g.music.shutdown()
	g.queue_free()
	await frames()
	OS.delay_msec(220)
	if config_path.begins_with("user://test_") and FileAccess.file_exists(config_path):
		DirAccess.remove_absolute(config_path)
	if DirAccess.dir_exists_absolute(dir):
		for file: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)
	print("touch game: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
