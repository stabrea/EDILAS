extends SceneTree
## Full input-pipeline checks use a private test save directory.
const Game = preload("res://main.gd")
const Controls = preload("res://ui/controls.gd")
var g := Game.new()
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL touch game ",label)

func _initialize() -> void:
	_run.call_deferred()

func frames(n: int = 6) -> void:
	for i: int in n:
		await process_frame

func finger(id: String, down: bool, index: int = 1) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = g.touch.button_rect(id).get_center()
	root.push_input(e,true)
	Input.flush_buffered_events()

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
		var spot := binding_button.get_global_rect().get_center()
		for down: bool in [true,false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = spot
			click.pressed = down
			root.push_input(click,true)
			await frames(1)
		await frames()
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
	for view: Vector2 in [Vector2(1600,720),Vector2(1280,960)]:
		g.folio.size = view
		g.folio._resize()
		check(Rect2(Vector2.ZERO,view).encloses(g.folio.book.get_rect()),"settings panel remains in resized viewport")
	g._resume()
	g.session.begin(1,1927,0)
	g._activate()
	await frames()
	check(g.touch.visible,"gameplay touch overlay visible")
	check(g.hud._buttons[0].custom_minimum_size.x >= 108 and g.hud._buttons[0].custom_minimum_size.y >= 108,"mobile toolbar target size")
	check(g.hud._buttons[0].get_theme_font_size("font_size") >= 20,"mobile toolbar labels readable")
	for id: String in g.touch.action_ids():
		check(not g.touch.button_rect(id).intersects(g.hud._tool_scroll.get_rect()),"touch overlay does not cover toolbar")
	var safe := Rect2(75,30,1130,620)
	g.hud._layout_in(safe)
	g.touch.layout_for(safe)
	check(safe.encloses(g.hud._tool_scroll.get_rect()),"toolbar stays inside safe inset")
	for id: String in g.touch.action_ids():
		check(safe.encloses(g.touch.button_rect(id)),"touch stays inside safe inset")
		check(not g.touch.button_rect(id).intersects(g.hud._tool_scroll.get_rect()),"inset touch overlay clears toolbar")
	var narrow := Rect2(240,30,800,620)
	g.set_process(false)
	g.hud._layout_in(narrow)
	g.touch.layout_for(narrow)
	await frames()
	check(narrow.encloses(g.hud._tool_scroll.get_rect()),"narrow toolbar viewport stays in safe area")
	for id: String in g.touch.action_ids():
		check(not g.touch.button_rect(id).intersects(g.hud._tool_scroll.get_rect()),"narrow touch clears toolbar")
	check(g.hud._tool_next.visible and narrow.encloses(g.hud._tool_next.get_rect()),"narrow toolbar has accessible next arrow")
	var arrow_pos := g.hud._tool_next.get_global_rect().get_center()
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = arrow_pos
		click.pressed = down
		root.push_input(click,true)
		await frames(1)
	await frames()
	check(g.hud._tool_scroll.scroll_horizontal > 0,"next arrow scrolls narrow toolbar")
	check(g.stack.is_empty(),"next arrow does not activate gameplay action")
	g.hud._tool_scroll.ensure_control_visible(g.hud._buttons.back())
	await frames()
	var last_pos: Vector2 = g.hud._buttons.back().get_global_rect().get_center()
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = last_pos
		click.pressed = down
		root.push_input(click,true)
		await frames(1)
	check(g.stack == ["root:pause"],"last toolbar action can be activated after scrolling")
	g._resume()
	var tiny := Rect2(50,50,320,240)
	g.hud._layout_in(tiny)
	g.touch.layout_for(tiny)
	check(tiny.encloses(g.hud._tool_scroll.get_rect()) and tiny.encloses(g.hud._tool_next.get_rect()),"minimum safe area contains toolbar")
	for id: String in g.touch.action_ids():
		check(tiny.encloses(g.touch.button_rect(id)),"minimum safe area contains touch button")
		check(not g.touch.button_rect(id).intersects(g.hud._tool_scroll.get_rect()),"minimum safe area keeps touch and toolbar apart")
	g.set_process(true)
	g.hud._layout()
	g.touch._relayout()
	check(g.controls.touch and g._keys.interact == "Use" and g._keys.attack == "Strike","mobile prompts")
	g._open("story:intro")
	await frames()
	check(g.folio.footer.text.contains("Tap") and g.folio.footer.text.contains("Swipe"),"story panel has touch instructions")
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
	g._target()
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
	check(g._choice == prior_choice + 1, "overlay action activates exactly once while changing mode")
	finger("attack",true,4)
	await frames(2)
	check(Input.is_action_pressed("ed_attack"),"touch attack held")
	finger("pause",true,5)
	await frames()
	check(g.stack == ["root:pause"],"touch opens pause")
	check(not g.touch.visible and not Input.is_action_pressed("ed_attack"),"menu releases held touch actions")
	finger("pause",false,5)
	g._resume()
	await frames()
	check(g.touch.visible,"touch returns on resume")
	g._map()
	await frames()
	check(not g.touch.visible and g.atlas.visible,"map owns input")
	g._resume()
	await frames()
	check(g.touch.visible,"touch returns after map")
	g.build = "wood"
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
