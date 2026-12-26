extends SceneTree
const Game = preload("res://main.gd")
const PointerWatcher = preload("res://tests/fixtures/pointer_watcher.gd")
var game := Game.new()
var failures := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL compact HUD ", label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	game.testing = true
	game.touch_platform = true
	root.add_child(game)
	await process_frame
	game.session.begin(1,1927,0)
	game._activate()
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.hud.show_title(true,1.5)
	check(game.hud.has_method("_layout_compact_title"),"compact title layout implemented")
	if game.hud.has_method("_layout_compact_title"):
		game.hud._layout_compact_title(Rect2(0,0,1280,960),4.0)
		await process_frame
		check(game.hud._menu.get_child_count() == 5,"all title entries including Records")
		for button: Button in game.hud._menu.get_children():
			check(button.custom_minimum_size.y >= 192,"title target at least 48px")
			check(button.get_theme_font_size("font_size") >= 44,"title text at least 11px")
		check(game.hud._menu.position.y+game.hud._menu.size.y <= 960,"title choices fit viewport %s %s" % [game.hud._menu.position,game.hud._menu.size])
	game.session.begin(1,1927,0)
	game._activate()
	await process_frame
	check(game.hud.has_method("_layout_compact"),"compact HUD layout implemented")
	if game.hud.has_method("_layout_compact"):
		var safe := Rect2(0,0,1280,960)
		game.hud._layout_compact(safe,4.0)
		check(not game.hud._tool_scroll.visible,"toolbar replaced by Pause tools route")
		check(game.hud._task.get_theme_font_size("font_size") >= 40,"objective at least 10 pixels at 4:1 scale")
		check(game.hud._task.position.x >= 400 and game.hud._task.get_rect().end.x <= 1280,"objective stays clear of health panel")
		check(game.hud._prompt.get_theme_font_size("font_size") >= 40,"interaction label remains readable")
		game.set_process(false)
		game.set_physics_process(false)
		game.hud._task.text = "Find the shrine in the deep abandoned mine"
		game.hud._text.text = "The seal opens. Find the stairs."
		game.hud._alert.text = "Exposure rising: find shelter"
		game.hud._prompt.text = "Use Martha's provisions"
		for node: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]: node.show()
		game.hud._layout_compact(safe,4.0)
		await process_frame
		game.hud._layout_compact(safe,4.0)
		for a: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]:
			for b: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]:
				if a != b: check(not a.get_rect().intersects(b.get_rect()),"populated message panels do not overlap %s %s" % [a.get_rect(),b.get_rect()])
		check(game.hud.has_signal("notice_requested"),"compact notices expose full content")
		if game.hud.has_signal("notice_requested"):
			check(game.hud._notice_buttons.size() == 3,"three notice detail controls")
			var message: String = game.hud._text.text
			var point: Vector2 = game.hud._notice_buttons[1].get_global_rect().get_center()
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = true
			root.push_input(event,true)
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = false
			root.push_input(event,true)
			await process_frame
			check(not game.stack.is_empty() and game.stack.back() == "notice:details" and game.folio.visible,"details opens paused folio through pointer")
			check(game._notice_message == message,"full toast text retained")
			game._back()
			check(game.stack.is_empty(),"back resumes previous gameplay")
		var fired := [0]
		var watcher := PointerWatcher.new()
		root.add_child(watcher)
		game.hud.notice_requested.connect(func(_text: String) -> void: fired[0] += 1)
		for label: Label in [game.hud._task,game.hud._text,game.hud._alert]:
			for node: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]: node.show()
			game.hud._layout_compact(safe,4.0)
			var original: String = label.text
			var before_pos: Vector2 = game.s.pos
			var before_blocks: Dictionary = game.s.blocks.duplicate(true)
			var previous_count: int = fired[0]
			var label_point: Vector2 = label.get_global_rect().get_center()
			var label_event := InputEventMouseButton.new()
			label_event.button_index = MOUSE_BUTTON_LEFT
			label_event.position = label_point
			label_event.pressed = true
			root.push_input(label_event,true)
			label_event = InputEventMouseButton.new()
			label_event.button_index = MOUSE_BUTTON_LEFT
			label_event.position = label_point
			label_event.pressed = false
			root.push_input(label_event,true)
			await process_frame
			check(game.stack.size() == 1 and game.stack.back() == "notice:details", "message body tap opens one detail panel")
			check(fired[0] == previous_count + 1,"message tap emits once")
			check(watcher.presses == 0,"message pointer never reaches world unhandled input")
			check(game._notice_message == original,"message body opens full text")
			check(game.s.pos == before_pos and game.s.blocks == before_blocks,"message body tap does not move or build")
			game._back()
		watcher.queue_free()
		game.hud._layout_in(safe)
		check(game.hud._task.mouse_filter == Control.MOUSE_FILTER_IGNORE,"noncompact objective does not intercept pointer")
		game.hud._layout_compact(safe,4.0)
		game.touch.layout_for(safe,true)
		for a: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]:
			for id: String in game.touch.visible_ids():
				check(not a.get_rect().intersects(game.touch.button_rect(id)),"message clears visible touch control "+str([id,a.name,a.get_rect(),game.touch.button_rect(id)]))
		for scale: float in [1.5,2.0]:
			game.hud._theme_scale = scale
			for node: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]: node.show()
			game.hud._layout_compact(safe,4.0)
			for detail: Button in game.hud._notice_buttons:
				for id: String in game.touch.visible_ids():
					check(not detail.get_rect().intersects(game.touch.button_rect(id)),"notice button clears touch control at %s" % scale +str([id,detail.name,detail.get_rect(),game.touch.button_rect(id)]))
			for a: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]:
				for b: Control in [game.hud._task,game.hud._text,game.hud._alert,game.hud._prompt]:
					if a != b: check(not a.get_rect().intersects(b.get_rect()),"large message panels do not overlap")

	await game.music.shutdown()
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("Compact HUD ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
