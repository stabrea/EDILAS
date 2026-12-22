extends SceneTree
## Digital controller, double text, scroll-to-confirm and modal ownership checks.
const Game = preload("res://main.gd")
const Folio = preload("res://ui/folio.gd")
var g := Game.new()
var checks := 0
var errors: Array[String] = []
var selection := ""

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		printerr("Failed ",label," ",g.stack)

func _frames(n: int = 6) -> void:
	for i: int in n:
		await process_frame

func _pad(code: JoyButton) -> void:
	for down: bool in [true,false]:
		var event := InputEventJoypadButton.new()
		event.pressed = down
		event.button_index = code
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(3)

func _choose(id: String) -> void:
	selection = id

func _motion(amount: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_X
	e.axis_value = amount
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _run() -> void:
	g.testing = true
	root.add_child(g)
	await _frames()
	var dir := g.archive._directory
	check(dir.begins_with("user://test_") and not DirAccess.dir_exists_absolute(dir),"QA path")
	await _pad(JOY_BUTTON_A)
	check(g.stack == ["root:new"],"A opens slots")
	await _pad(JOY_BUTTON_A)
	check(not g.stack.is_empty() and g.stack.back() == "root:journey","A picks slot")
	await _pad(JOY_BUTTON_A)
	if g.s == null:
		check(false,"New game")
		await _finish(dir)
		return
	check(g.s.slot==1 and g.paused(),"slot one")
	await _pad(JOY_BUTTON_B)
	check(not g.paused(),"B dismiss")
	var origin := g.s.pos
	_motion(1.0)
	await _frames(18)
	_motion(0.0)
	check(g.s.pos.distance_to(origin) > 0.3,"stick movement")
	await _pad(JOY_BUTTON_START)
	check(g.stack==["root:pause"],"Start")
	var stamp := g.s.elapsed
	await _frames(20)
	check(g.s.elapsed==stamp,"freeze in modal")
	await _pad(JOY_BUTTON_B)
	check(g.stack.is_empty(),"controller back")
	await _pad(JOY_BUTTON_BACK)
	check(g.atlas.visible,"open survey")
	await _pad(JOY_BUTTON_B)
	check(not g.atlas.visible,"close survey")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	check(g.stack==["craft:bag"],"pad inventory")
	await _pad(JOY_BUTTON_B)
	check(g.controls.gamepad and g._keys.inventory == "D-down" and g._keys.journal == "D-up", "controller names follow actual D-pad actions")
	check(g.hud._buttons[0].text == "D-down" and g.hud._buttons[5].text == "D-up", "HUD shows controller shortcuts")
	check(g.hud._buttons[1].text == "Menu" and g.hud._buttons[1].tooltip_text.contains("Start > Your life here > Gear"), "HUD identifies menu-only tools")
	await _pad(JOY_BUTTON_DPAD_UP)
	check(g.stack == ["story:journal"], "pad journal")
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_START)
	for i: int in 3:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	check(g.stack.back() == "root:systems", "controller navigates to Your life here")
	var menu_ids: Array = g.folio.rows.map(func(b: Button)->String: return b.get_meta("id"))
	for tool: String in ["gear", "craft", "build", "mark", "settlement"]:
		check(menu_ids.has(g.pages.LINKS[tool]), "menu exposes " + tool)
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_B)
	check(g.stack.is_empty(), "controller exits menu")
	var keyboard := InputEventKey.new()
	keyboard.keycode = KEY_SHIFT
	keyboard.pressed = true
	Input.parse_input_event(keyboard)
	Input.flush_buffered_events()
	await _frames()
	keyboard.pressed = false
	Input.parse_input_event(keyboard)
	Input.flush_buffered_events()
	check(not g.controls.gamepad and g._keys.inventory == "I" and g._keys.journal == "J", "keyboard prompts return after keyboard input")
	check(g.hud._buttons[0].text == "I" and g.hud._buttons[5].text == "J", "HUD returns to keyboard shortcuts")
	g._open("mark:sheet")
	for i: int in 12:
		g._open("combat:gear")
		g._open("mark:sheet")
		check(g.stack.size()==1,"no route loop")
	g._resume()
	g.controls.text_scale=2.0
	g._apply()
	var page := Folio.new()
	g.hud.get_parent().add_child(page)
	page.setup(g.icons,g.actors)
	page.selected.connect(_choose)
	var body := "I leave the needle pointing home. ".repeat(26)
	page.open_panel("story:confirm:heal",{"title":"A final choice","body":body,"rows":[g.s.row("back","Return"),g.s.row("choose:heal","Make it so")]},2.0)
	await _frames()
	check(page.scroll.get_v_scroll_bar().max_value>page.scroll.size.y,"overflow page")
	var e := InputEventKey.new()
	e.keycode = KEY_2
	e.pressed = true
	page.shortcut(e)
	await _frames()
	check(selection=="" and page.rows[1].has_focus(),"number reveals offscreen choice first")
	page.shortcut(e)
	check(selection=="choose:heal","deliberate second confirmation")
	page.close()
	page.queue_free()
	g.session.fight("marcus",true)
	g._action("quick")
	await _frames()
	check(g._arena_note.visible and g._arena_note.text.contains("saved and checked"),"visible arena receipt")
	g.s.arena.state = "death"
	g.s.arena.until = 0.32
	g._action("pause")
	await _frames()
	var ids: Array = g.folio.rows.map(func(b: Button)->String: return b.get_meta("id"))
	check("page:withdraw" not in ids,"withdraw disabled after victory")
	g._command("leave")
	check(g.s.mode=="arena","stale withdrawal cannot override win")
	await _frames(35)
	check(g.s.mode=="field" and g.s.claimed.has("duel:marcus:1"),"victory settles once")
	await _finish(dir)

func _finish(dir: String) -> void:
	await g.music.shutdown()
	g.queue_free()
	await _frames()
	OS.delay_msec(220)
	if dir.begins_with("user://test_"):
		for i: int in 2:
			var path := dir.path_join("1.%d.edilas"%i)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		if DirAccess.dir_exists_absolute(dir):
			DirAccess.remove_absolute(dir)
	print("Digital pad and modal checks ",checks," failures ",errors.size())
	quit(int(not errors.is_empty()))
